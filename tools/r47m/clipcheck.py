"""Run 47 lane M: assemble each clip of a phase from its segment folders (joins merged as F's builder does), run the fluidity meter at the first-meeting
tempo and at a 'learned' tempo (the hold range halved), the boil number against the r15 clip's own, write the played strip + the moving 1x page.
  python tools/r47m/clipcheck.py [--phase=fall] [clip ...] [--nometer=1] [--page=1]
Output: proofs/r47/m/<phase>/clip_<clip>.png (strip), clip_<clip>_x3.png (3x sheet with hold ticks), play/index.html (r15 beside new, real ticks)."""
from __future__ import annotations
import json, subprocess, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/r47"))
sys.path.insert(0, str(Path(__file__).parent))
import atlas  # noqa: E402
import boil_local  # noqa: E402

CELL = (160, 128)
o = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--"))
PHASE = o.get("phase", "fall")
SRC = ROOT / "assets/bosses/desire_r47/src" / PHASE
OUTD = ROOT / "proofs/r47/m" / PHASE


def seg_entries(sd: Path) -> list[tuple[np.ndarray, tuple, int, int]]:
    m = json.loads((sd / "seg.json").read_text(encoding="utf-8"))
    fr = np.array(Image.open(sd / "frames.png").convert("RGBA")) if (sd / "frames.png").exists() else None  # n = 0: r15 drawings only
    out = []
    for i, e in enumerate(m["sequence"]):
        if "ref" in e:
            out.append((np.array(atlas.cell(e["ref"])), ("ref", e["ref"]), m["holds"][i], i))
        else:
            k = e["new"]
            out.append((fr[:, k * CELL[0]:(k + 1) * CELL[0]], ("new", m["id"], k), m["holds"][i], i))
    return out


def assemble(clip: str) -> tuple[list[np.ndarray], list[int], list[tuple], list[bool]]:
    cj = json.loads((SRC / f"{clip}.clip.json").read_text(encoding="utf-8"))
    cells: list[np.ndarray] = []
    holds: list[int] = []
    keys: list[tuple] = []
    inhold: list[bool] = []
    for sid in cj["segments"]:
        sm = json.loads((SRC / sid / "seg.json").read_text(encoding="utf-8"))
        hr = sm.get("hold_range")
        for c, key, h, pos in seg_entries(SRC / sid):
            ih = bool(hr and hr[0] <= pos < hr[1])
            if keys and keys[-1] == key:
                holds[-1] += h
                inhold[-1] = inhold[-1] or ih
            else:
                cells.append(c); holds.append(h); keys.append(key); inhold.append(ih)
    return cells, holds, keys, inhold


def r15_clip(clip: str) -> tuple[list[np.ndarray], list[int]]:
    t = atlas.META["animations"][clip]["tick_to_frame"]
    runs = atlas.clip_runs(clip)
    return [np.array(atlas.cell(d)) for d, _, _ in runs], [n for _, _, n in runs]


def strip(cells: list[np.ndarray], path: Path) -> None:
    h, w = cells[0].shape[:2]
    st = np.zeros((h, w * len(cells), 4), np.uint8)
    for i, c in enumerate(cells):
        st[:, i * w:(i + 1) * w] = c
    path.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(st).save(path)


def sheet3(cells, holds, path, cols=8, sc=3):
    h, w = cells[0].shape[:2]
    rows = (len(cells) + cols - 1) // cols
    sh = Image.new("RGBA", (cols * w * sc, rows * (h * sc + 14)), (38, 46, 74, 255))
    d = ImageDraw.Draw(sh)
    for i, c in enumerate(cells):
        x, y = (i % cols) * w * sc, (i // cols) * (h * sc + 14)
        sh.alpha_composite(Image.fromarray(c).resize((w * sc, h * sc), Image.NEAREST), (x, y + 14))
        d.text((x + 3, y + 1), f"#{i} x{holds[i]}", fill=(255, 255, 255, 255))
    sh.convert("RGB").save(path)


def meter(png: Path, holds: list[int], kind: str, name: str) -> str:
    args = [sys.executable, str(ROOT / "tools/r46/fluid_meter.py"), str(png), f"--cell={CELL[0]}x{CELL[1]}", "--holds=" + ",".join(map(str, holds)), f"--kind={kind}", f"--name={name}", "--norot=1"]
    r = subprocess.run(args, capture_output=True, text=True, timeout=400)
    lines = [ln for ln in r.stdout.splitlines() if ln.startswith("| ") and not ln.startswith("| clip") and not ln.startswith("|---")]
    return lines[-1] if lines else ("ERR " + (r.stdout + r.stderr)[-300:])


def main() -> None:
    clips = [a for a in sys.argv[1:] if not a.startswith("--")] or sorted(p.name[:-len(".clip.json")] for p in SRC.glob("*.clip.json") if json.loads(p.read_text()).get("segments"))
    page = []
    rows = []
    for clip in clips:
        cells, holds, keys, inhold = assemble(clip)
        cj = json.loads((SRC / f"{clip}.clip.json").read_text(encoding="utf-8"))
        kind = cj.get("kind", "motion")
        png = OUTD / f"clip_{clip}.png"
        strip(cells, png)
        sheet3(cells, holds, OUTD / f"clip_{clip}_x3.png")
        # learned tempo: the hold range keeps half its ticks (spread evenly over its drawings), at least 1 tick each
        h2 = [max(1, (h + 1) // 2) if ih else h for h, ih in zip(holds, inhold)]
        old_cells, old_holds = r15_clip(clip)
        ob = boil_local.clip_number(old_cells)
        nb = boil_local.clip_number(cells)
        line1 = line2 = ""
        if o.get("nometer") != "1":
            line1 = meter(png, holds, kind, clip)
            line2 = meter(png, h2, kind, clip + "@learned") if any(inhold) else "(no hold range)"
        # the r15 clip beside it
        optng = OUTD / f"old_{clip}.png"
        strip(old_cells, optng)
        old_line = meter(optng, old_holds, kind, clip + "@r15") if o.get("nometer") != "1" else ""
        rows.append((clip, kind, sum(holds), len(cells), max(holds), nb, ob, line1, line2, old_line))
        page.append({"clip": clip, "kind": kind, "new": {"png": f"../clip_{clip}.png", "holds": holds}, "old": {"png": f"../old_{clip}.png", "holds": old_holds}, "boil": [round(nb, 2), round(ob, 2)]})
        print(clip, "ticks", sum(holds), "drawings", len(cells), "max hold", max(holds), f"boil new {nb:.2f} r15 {ob:.2f}")
        for tag, ln in (("new", line1), ("new@learned", line2), ("r15", old_line)):
            if ln:
                print("   ", tag, ln.replace("|", " ").strip()[:200])
    if o.get("page", "1") == "1":
        d = OUTD / "play"
        d.mkdir(parents=True, exist_ok=True)
        (d / "clips.json").write_text(json.dumps(page))
        (d / "index.html").write_text(HTML.replace("__DATA__", json.dumps(page)), encoding="utf-8")
        print("page", d / "index.html")


HTML = """<!doctype html><meta charset=utf-8><title>Desire clips: r15 beside Run 47 (real ticks, 1x)</title>
<style>body{background:#1c2238;color:#ddd;font:14px monospace;margin:12px}canvas{image-rendering:pixelated;background:#262e4a;margin:4px}
button{margin:2px;padding:2px 6px}.n{color:#9fd}.row{display:flex;gap:8px;align-items:flex-start}</style>
<div id=bar></div><div>scale <button onclick="S=1">1x</button><button onclick="S=2">2x</button><button onclick="S=3">3x</button> speed
<button onclick="SP=1">1x</button><button onclick="SP=0.25">1/4</button> <span id=info></span></div>
<div class=row><div><div>r15 (Run 37)</div><canvas id=a width=160 height=128></canvas></div><div><div class=n>Run 47</div><canvas id=b width=160 height=128></canvas></div></div>
<script>
const D=__DATA__;let S=3,SP=1,cur=0,imgs={};
function load(u){return new Promise(r=>{if(imgs[u])return r(imgs[u]);const i=new Image();i.onload=()=>{imgs[u]=i;r(i)};i.src=u})}
D.forEach((d,i)=>{const b=document.createElement('button');b.textContent=d.clip;b.onclick=()=>{cur=i;start()};bar.appendChild(b)});
function tm(h){const m=[];h.forEach((n,i)=>{for(let k=0;k<n;k++)m.push(i)});return m}
let t0=0,A,B,ma,mb,L;
async function start(){const d=D[cur];A=await load(d.old.png.replace('../',''));B=await load(d.new.png.replace('../',''));ma=tm(d.old.holds);mb=tm(d.new.holds);L=Math.max(ma.length,mb.length)+30;t0=performance.now();
info.textContent=d.clip+' '+d.kind+' ticks old '+ma.length+' new '+mb.length+' boil new/old '+d.boil.join('/')}
function draw(c,img,idx){const x=c.getContext('2d');x.clearRect(0,0,160,128);if(img&&idx!=null)x.drawImage(img,idx*160,0,160,128,0,0,160,128);c.style.width=160*S+'px';c.style.height=128*S+'px'}
function loop(now){if(A){const t=Math.floor((now-t0)/16.667*SP)%L;draw(a,A,t<ma.length?ma[t]:ma[ma.length-1]);draw(b,B,t<mb.length?mb[t]:mb[mb.length-1])}requestAnimationFrame(loop)}
start();requestAnimationFrame(loop);
</script>"""

if __name__ == "__main__":
    main()
