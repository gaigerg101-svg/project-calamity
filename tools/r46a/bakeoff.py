"""Run 46 lane A: the pounce bake-off. Each take -> cleaned strip + clip JSON (first-meeting and learned tempo), the lead's fluidity meter
at both tempos, a 3x contact sheet, a 1x strip beside the hero, and one HTML player that plays every take at its real tick timing.

  python tools/r46a/bakeoff.py c1 c2 c3 a1      (takes live in assets/bosses/rimefang_r46/src/takes/pounce_<take>/f<i>.png)
"""
from __future__ import annotations

import base64
import io
import json
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import clean as C  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
TAKES = ROOT / "assets/bosses/rimefang_r46/src/takes"
OUT = ROOT / "proofs/r46/a/bake"

# F's table (22 Nov 22:40): pounce = crouch tell 32 (learned 18), flight 16, land + recover 28.
TEMPO = {"first": (32, 16, 28), "learned": (18, 16, 28)}

# Which source frames make each segment (tell, flight, recover), by eye on the raw sheets + the rig's own timeline.
# pixminimax: index 0 is the input (the approved body) and the last frame is pinned to it: both dropped.
SEGMENTS: dict[str, tuple[list[int], list[int], list[int]]] = {
    "c1": (list(range(1, 13)), list(range(13, 19)), list(range(19, 29))),
    "c2": (list(range(1, 11)), list(range(11, 16)), list(range(16, 22))),
    "c3": (list(range(6, 19)), list(range(19, 24)), list(range(24, 37))),
    "a1": (list(range(0, 9)), list(range(9, 15)), list(range(15, 30))),  # A f0..f14 then B f0..f14 (stored as f15..f29)
}
PLANTED = {"c1": None, "c2": None, "c3": None, "a1": None}  # None: every tell/recover frame is on the floor, flight frames are not


def spread(n: int, ticks: int) -> tuple[list[int], list[int]]:
    """n drawings over `ticks`: (indices kept, holds). Fewer ticks than drawings -> drop drawings evenly (holds of 1)."""
    if n <= ticks:
        base = [ticks // n] * n
        for i in range(ticks - sum(base)):
            base[(i * n) // max(1, ticks - sum(base) + i)] += 0  # placeholder, replaced below
        # distribute the remainder evenly from the front
        base = [ticks // n] * n
        rem = ticks - sum(base)
        for i in range(rem):
            base[int((i + 0.5) * n / rem)] += 1
        return list(range(n)), base
    keep = sorted({int(round(i * (n - 1) / (ticks - 1))) for i in range(ticks)})
    return keep, [1] * len(keep)


def build_take(take: str) -> dict:
    src = TAKES / f"pounce_{take}"
    files = {int(p.stem[1:]): p for p in src.glob("f*.png")}
    seg = SEGMENTS[take]
    cleaned: dict[int, np.ndarray] = {}
    for s_i, idxs in enumerate(seg):
        for i in idxs:
            f = C.clean(Image.open(files[i]))
            if s_i != 1:
                f = C.to_ground(f)
            cleaned[i] = f
    res: dict = {}
    for tempo, (tt, ft, rt) in TEMPO.items():
        frames: list[np.ndarray] = []
        holds: list[int] = []
        events: dict[str, int] = {}
        for s_i, (idxs, ticks) in enumerate(zip(seg, (tt, ft, rt))):
            keep, hs = spread(len(idxs), ticks)
            if s_i == 1:
                events["tell_end"] = len(frames)
                events["strike_on"] = len(frames)
            if s_i == 2:
                events["strike_off"] = len(frames)
            for k, h in zip(keep, hs):
                frames.append(cleaned[idxs[k]])
                holds.append(h)
        events["recover_end"] = len(frames) - 1
        name = f"pounce_{take}_{tempo}"
        C.pack(frames, OUT / f"{name}.png")
        meta = {"cell": [256, 176], "frames": len(frames), "holds": holds, "events": events, "origin": "feet", "ground_y": C.GROUND_ROW,
                "anchor_x": 128, "source": f"{take} ({'pixminimax' if take.startswith('c') else 'skeleton v3'})"}
        (OUT / f"{name}.json").write_text(json.dumps(meta))
        res[tempo] = {"frames": len(frames), "ticks": sum(holds), "meter": "(run tools/r46/fluid_meter.py on %s.json)" % name}
        if tempo == "first":
            C.sheet3x(frames, OUT / f"{name}_sheet3x.png", cols=8, labels=[f"{i} h{h}" for i, h in enumerate(holds)])
            strip_beside_hero(frames, holds, OUT / f"{name}_strip1x.png")
    return res


def strip_beside_hero(frames: list[np.ndarray], holds: list[int], out: Path, every: int = 4) -> None:
    """1x: the clip played at its ticks (idle 30 -> pounce -> idle 30), one still every `every` ticks, the hero's idle beside it, on the arena's mid layer."""
    hero = Image.open(ROOT / "assets/approved/hero_pl/idle.png").convert("RGBA").crop((0, 0, 64, 64))
    bgsrc = ROOT / "art/arenas/snow/boss/arena_mid.png"
    bg = Image.open(bgsrc).convert("RGBA").crop((300, 520, 640, 720)) if bgsrc.exists() else Image.new("RGBA", (340, 200), (38, 46, 74, 255))
    body = Image.open(C.BODY).convert("RGBA")
    seq: list[Image.Image] = [body] * 30
    for f, h in zip(frames, holds):
        seq += [Image.fromarray(f)] * h
    seq += [body] * 30
    shots = seq[::every]
    cols = 10
    W, H = bg.width, bg.height
    rows = (len(shots) + cols - 1) // cols
    sheet = Image.new("RGBA", (cols * W, rows * H), (0, 0, 0, 255))
    for i, im in enumerate(shots):
        cell = bg.copy()
        cell.alpha_composite(hero, (8, H - 64 - 8))
        cell.alpha_composite(im, (W - 256 - 4, H - 176 - 8 ))
        sheet.paste(cell, ((i % cols) * W, (i // cols) * H))
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet.convert("RGB").save(out)


def player(takes: list[str]) -> None:
    """One HTML page: every take side by side at 1x and 2x, played at 60 Hz with its holds (first-meeting tempo), looping with 30 idle ticks."""
    items = []
    for t in takes:
        for tempo in ("first", "learned"):
            p = OUT / f"pounce_{t}_{tempo}.png"
            j = OUT / f"pounce_{t}_{tempo}.json"
            if not p.exists():
                continue
            b64 = base64.b64encode(p.read_bytes()).decode()
            items.append({"name": f"{t} {tempo}", "png": b64, "meta": json.loads(j.read_text())})
    body = base64.b64encode((C.BODY).read_bytes()).decode()
    html = """<!doctype html><meta charset=utf-8><title>Pounce bake-off</title>
<style>body{background:#1a1f33;color:#dde;font:13px monospace;margin:12px}canvas{image-rendering:pixelated;background:#262e4a;margin:4px}
.t{display:inline-block;vertical-align:top;margin:6px}</style><h3>Pounce bake-off: each take at its data ticks (60 Hz), idle 30 ticks between</h3>
<label>scale <select id=sc><option>1<option selected>2<option>3</select></label> <button id=pp>pause</button>
<div id=root></div><script>
const items=%s; const bodySrc='data:image/png;base64,%s';
const root=document.getElementById('root'); let paused=false; document.getElementById('pp').onclick=()=>{paused=!paused};
const body=new Image(); body.src=bodySrc; const views=[];
for(const it of items){const d=document.createElement('div');d.className='t';const c=document.createElement('canvas');c.width=256;c.height=176;
const l=document.createElement('div');l.textContent=it.name+' ('+it.meta.frames+' drawings, '+it.meta.holds.reduce((a,b)=>a+b,0)+' ticks)';
d.appendChild(l);d.appendChild(c);root.appendChild(d);const im=new Image();im.src='data:image/png;base64,'+it.png;
const seq=[];for(let i=0;i<30;i++)seq.push(-1);it.meta.holds.forEach((h,i)=>{for(let k=0;k<h;k++)seq.push(i)});for(let i=0;i<30;i++)seq.push(-1);
views.push({c,im,seq,cw:it.meta.cell[0],ch:it.meta.cell[1]});}
let tick=0;function draw(){const s=+document.getElementById('sc').value;for(const v of views){v.c.style.width=(256*s)+'px';v.c.style.height=(176*s)+'px';
const g=v.c.getContext('2d');g.imageSmoothingEnabled=false;g.clearRect(0,0,256,176);const f=v.seq[tick%%v.seq.length];
if(f<0)g.drawImage(body,0,0);else g.drawImage(v.im,f*v.cw,0,v.cw,v.ch,0,0,v.cw,v.ch);}}
let last=performance.now(),acc=0;function loop(now){acc+=now-last;last=now;while(acc>=1000/60){acc-=1000/60;if(!paused)tick++;}draw();requestAnimationFrame(loop)}requestAnimationFrame(loop);
</script>""" % (json.dumps(items), body)
    (OUT / "player.html").write_text(html, encoding="utf-8")


if __name__ == "__main__":
    takes = sys.argv[1:] or ["c1", "c2", "c3"]
    allres = {}
    for t in takes:
        if not (TAKES / f"pounce_{t}").exists():
            print(t, "missing")
            continue
        allres[t] = build_take(t)
        for tempo, r in allres[t].items():
            print(f"== {t} {tempo}: {r['frames']} drawings, {r['ticks']} ticks")
            print(r["meter"])
    player(takes)
    (OUT / "results.json").write_text(json.dumps(allres, indent=1))
