#!/usr/bin/env python3
"""Run 45 lane M: the shot vocabulary (seed / spray / lob; bolt = the Run 38 ice_shard, wave = the Run 38 floor_wave). pixelfx candidates -> game-export sheets -> a contact sheet to look at -> the pick page -> the baked game sheet.

  python tools/r45m/shots.py render ice_shard        # node game-export for every candidate of the look -> proofs/r45/m/looks/<look>/<cell>/
  python tools/r45m/shots.py sheet ice_shard         # contact sheet at 3x (frames across, one row per candidate) -> proofs/r45/m/looks/<look>/sheet_x3.png
  python tools/r45m/shots.py page ice_shard          # proofs/fx_pick/r45_m_<look>.html (+ png): the 3 candidates beside the enemy on a real background
  python tools/r45m/shots.py bake ice_shard B        # the picked cell -> assets/enemies/fx/shots/<look>.png + .json (alpha 0/255, cropped to a small cell)

A candidate = (pixelfx effect id, its options, the angle rows, an optional crop window about the pivot). Never picked by name: the lead and I look at the sheet.
"""
from __future__ import annotations

import json
import os
import subprocess
import sys

import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
PIXELFX = os.path.join(ROOT, "tools", "pixelfx")
PAL = os.path.join(ROOT, "tools", "r45m", "shot_palette.json")
OUT = os.path.join(ROOT, "proofs", "r45", "m", "looks")
BG_SNOW = "C:/Users/gaige/calamity-demo-3/docs/goal38/shots/game/snow_s5_60.png"
BG_FOREST = "C:/Users/gaige/calamity-demo-3/proofs/r36/b/bloom/002_bloom_012.png"

GOLD = ["#12081a", "#8a5a1e", "#e08a14", "#ffc934", "#fff08a", "#fff4ea"]
FEATHER = ["#12081a", "#2e2742", "#4a4156", "#6b6580", "#9c8a9a", "#e0314a", "#ff5a5a", "#ffd8c0"]
BARK = ["#12081a", "#3b221f", "#6b4230", "#9c6a42", "#d9cbb0", "#e0314a", "#ff5a5a", "#ffd8c0"]
DIRT = ["#12081a", "#3b221f", "#6b4230", "#9c6a42", "#c9a070", "#d9cbb0", "#e0314a", "#ffd8c0"]
ANG8 = [0, 45, 90, 135, 180, 225, 270, 315]

# look -> {"bg", "cands": {cell: {"fx", "opts", "angles", "snap", "crop": [w, h] around the pivot or None, "fps"}}}
LOOKS: dict[str, dict] = {
    "gold_seed": {  # the Gold Bloom's seed (the parry lesson): slow, gold, the only gold thing on screen; a living tail; aimed (it flies straight at him)
        "bg": BG_FOREST,
        "cands": {
            "A": {"fx": "projectiles/plasma-shot", "opts": {"palette": GOLD, "size": 4, "speed": 40}, "angles": [-30, -15, 0, 15, 30], "snap": "gold", "crop": [44, 26], "dx": -14},
            "B": {"fx": "arcane/arcane-orb", "opts": {"palette": GOLD}, "angles": [0], "snap": "gold", "crop": [40, 40]},
            "C": {"fx": "critters/wisp", "opts": {"palette": GOLD}, "angles": [0], "snap": "gold", "crop": [40, 40]},
        },
    },
    "feather_spray": {  # the Rot Crow's volley: dark quills fanned out, each spinning; crimson on the edge only (danger)
        "bg": BG_FOREST,
        "cands": {
            "A": {"fx": "holy/feather-burst", "opts": {"palette": FEATHER}, "angles": [0], "snap": "feather", "crop": [48, 48]},
            "B": {"fx": "ice/ice-lance", "opts": {"palette": FEATHER, "length": 12}, "angles": ANG8, "snap": "feather", "crop": [26, 26], "spin": True},
            "C": {"fx": "projectiles/arrow", "opts": {"palette": FEATHER}, "angles": ANG8, "snap": "feather", "crop": [30, 30], "spin": True},
        },
    },
    "root_lob": {  # the Burrow Maw's spit: a tumbling knot of root with thorn tips, thrown in an arc
        "bg": BG_FOREST,
        "cands": {
            "A": {"fx": "projectiles/energy-disc", "opts": {"palette": BARK, "size": 7, "teeth": 6, "speed": 30}, "angles": [0], "snap": "bark", "crop": [34, 34]},
            "B": {"fx": "projectiles/plasma-shot", "opts": {"palette": BARK, "size": 5, "speed": 30}, "angles": [-40, -20, 0, 20, 40], "snap": "bark", "crop": [44, 30], "dx": -14},
            "C": {"fx": "projectiles/flare", "opts": {"palette": BARK}, "angles": [0], "snap": "bark", "crop": [34, 34]},
        },
    },
}


LOOKS["dirt_burst"] = {  # the Mawroot's root spikes / any ground eruption: BROWN dirt smoke and clods (GG 22 Nov: "make it brown, smokey, a dirt colour")
    "bg": BG_FOREST,
    "cands": {
        "A": {"fx": "nature/earth-spike", "opts": {"palette": DIRT}, "angles": [0], "snap": "dirt", "crop": None},
        "B": {"fx": "impacts/ground-slam", "opts": {"palette": DIRT, "stone": "#6b4230", "reach": 60}, "angles": [0], "snap": "dirt", "crop": None},
        "C": {"fx": "nature/quake", "opts": {"palette": DIRT}, "angles": [0], "snap": "dirt", "crop": None},
    },
}


FLARE = ["#12081a", "#5a1e2e", "#c02a5a", "#e0314a", "#ff5a5a", "#ffc8d0", "#fff4ea"]
BG_WASTE = "C:/Users/gaige/calamity-demo-3/proofs/r36/b/bloom/002_bloom_012.png"

LOOKS["kite_flare"] = {  # the Flare Kite's falling flare (Wasteland): a crimson comet falling straight down, a flickering head, a tail of embers (never a 4 x 8 block)
    "bg": BG_WASTE,
    "cands": {
        "A": {"fx": "fire/fireball", "opts": {"palette": FLARE}, "angles": [90, 270], "snap": "flare", "crop": [36, 64]},
        "B": {"fx": "projectiles/plasma-shot", "opts": {"palette": FLARE, "size": 4, "speed": 50}, "angles": [90, 270], "snap": "flare", "crop": [30, 64]},
        "C": {"fx": "calamity/arcane-bolt", "opts": {"palette": FLARE}, "angles": [90, 270], "snap": "flare", "crop": [30, 60]},
    },
}

LOOKS["flare_patch"] = {  # the burning patch it leaves (28 px wide, 90 ticks): a row of crimson flames licking up, embers rising
    "bg": BG_WASTE,
    "cands": {
        "A": {"fx": "fire/campfire", "opts": {"palette": FLARE}, "angles": [0], "snap": "flare", "crop": [60, 50]},
        "B": {"fx": "calamity/path-ember", "opts": {"palette": FLARE}, "angles": [0], "snap": "flare", "crop": [64, 50]},
        "C": {"fx": "fire/torch", "opts": {"palette": FLARE}, "angles": [0], "snap": "flare", "crop": [40, 56]},
    },
}


LOOKS["lurker_thorns"] = {  # the Sap Lurker's eruption: hooked thorns punch up out of the pool along its width, bark brown with a crimson sap edge, in bursts of dirt
    "bg": BG_FOREST,
    "cands": {
        "A": {"fx": "nature/thorns", "opts": {"palette": BARK}, "angles": [0], "snap": "bark", "crop": None},
        "B": {"fx": "nature/vine-whip", "opts": {"palette": BARK}, "angles": [0], "snap": "bark", "crop": None},
        "C": {"fx": "nature/earth-spike", "opts": {"palette": BARK}, "angles": [0], "snap": "bark", "crop": None},
    },
}


ICE = ["#12081a", "#1e2844", "#3a5a88", "#7aa0c8", "#b8d8ee", "#d8ecf8", "#eef8fc"]
LOOKS["snow_burst"] = {  # the Rime Stump's root spikes and slam on SNOW: frost-blue ice spikes and a pale snow puff (brown dirt is the Forest's)
    "bg": BG_SNOW,
    "cands": {
        "A": {"fx": "nature/earth-spike", "opts": {"palette": ICE}, "angles": [0], "snap": "ice_pure", "crop": None},
        "B": {"fx": "impacts/ground-slam", "opts": {"palette": ICE, "stone": "#3a5a88", "reach": 60}, "angles": [0], "snap": "ice_pure", "crop": None},
    },
}


BAKE: dict[str, dict] = {
    "snow_smoke": {"from": "snow_burst", "cell": "B", "mode": "frames", "idx": list(range(4, 72, 2)), "fps": 15, "crop": [150, 100], "dy": -30, "behaviour": "ground", "dest": "assets/fx/r45m"},
    "ice_spike": {"from": "snow_burst", "cell": "A", "mode": "frames", "idx": list(range(2, 70, 2)), "fps": 15, "crop": [110, 100], "dy": -30, "behaviour": "ground", "dest": "assets/fx/r45m"},
    "gold_seed": {"cell": "A", "mode": "aim", "frames": 6, "fps": 15, "crop": [44, 26], "dx": -14, "mirror": True, "behaviour": "straight"},
    "feather_spray": {"cell": "B", "mode": "spin", "steps": 8, "frame_step": 3, "fps": 20, "crop": [26, 26], "behaviour": "straight", "rim": "#e0314a"},
    "root_lob": {"cell": "A", "mode": "frames", "idx": list(range(0, 15)), "fps": 20, "crop": [34, 34], "behaviour": "arc"},
    "kite_flare": {"cell": "C", "mode": "frames", "idx": list(range(12)), "fps": 20, "crop": [30, 60], "behaviour": "fall", "dest": "assets/fx/r45m"},
    "dirt_smoke": {"from": "dirt_burst", "cell": "B", "mode": "frames", "idx": list(range(4, 72, 2)), "fps": 15, "crop": [150, 100], "dy": -30, "behaviour": "ground", "dest": "assets/fx/r45m"},
    "root_spike": {"from": "dirt_burst", "cell": "A", "mode": "frames", "idx": list(range(2, 70, 2)), "fps": 15, "crop": [110, 100], "dy": -30, "behaviour": "ground", "dest": "assets/fx/r45m"},
}


def cfg(look: str) -> dict:
    return LOOKS[look]


def run_export(look: str, cell: str, c: dict) -> str:
    out = os.path.join(OUT, look, cell)
    os.makedirs(out, exist_ok=True)
    cmd = ["node", "tools/game-export.mjs", c["fx"], "--name", cell, "--out", out, "--opts", json.dumps(c["opts"]), "--snap", c["snap"], "--palette", PAL, "--pad", "1"]
    if c.get("angles"):
        cmd += ["--angles", ",".join(str(a) for a in c["angles"])]
    if c.get("fps"):
        cmd += ["--fps", str(c["fps"])]
    r = subprocess.run(cmd, cwd=PIXELFX, capture_output=True, text=True)
    print(r.stdout.strip() or r.stderr.strip()[:400])
    return out


def load_cell(look: str, cell: str) -> tuple[list[list[Image.Image]], dict]:
    """frames[angle_row][frame] (RGBA, full cells) and the meta."""
    d = os.path.join(OUT, look, cell)
    j = json.load(open(os.path.join(d, cell + ".json")))
    im = Image.open(os.path.join(d, cell + ".png")).convert("RGBA")
    px = j["meta"]["pixelfx"]
    fw, fh = px["frameSize"]
    n = px["frames"]
    rows = len(px["angles"])
    out = [[im.crop((i * fw, r * fh, i * fw + fw, r * fh + fh)) for i in range(n)] for r in range(rows)]
    return out, px


def head_crop(frames: list[list[Image.Image]], px: dict, crop: list[int] | None) -> list[list[Image.Image]]:
    if not crop:
        return frames
    pv = px["pivot"]
    w, h = crop
    dx, dy = int(px.get("_dx", 0)), int(px.get("_dy", 0))
    box = (pv[0] - w // 2 + dx, pv[1] - h // 2 + dy, pv[0] - w // 2 + dx + w, pv[1] - h // 2 + dy + h)
    return [[f.crop(box) for f in row] for row in frames]


def sheet(look: str) -> None:
    c = cfg(look)
    bg = Image.open(c["bg"]).convert("RGBA").crop((330, 232, 330 + 192, 232 + 112))
    cells = list(c["cands"].keys())
    S = 3
    pick_frames = 8
    rows = []
    for cell in cells:
        fr, px = load_cell(look, cell)
        px["_dx"] = c["cands"][cell].get("dx", 0)
        px["_dy"] = c["cands"][cell].get("dy", 0)
        fr = head_crop(fr, px, c["cands"][cell].get("crop"))
        w, h = fr[0][0].size
        n = len(fr[0])
        idx = [int(i * n / pick_frames) for i in range(pick_frames)] if n > pick_frames else list(range(n))
        strip = Image.new("RGBA", (len(idx) * (w + 4), h + 4), bg.getpixel((20, 20)))
        for k, i in enumerate(idx):
            row = fr[k % len(fr)] if len(fr) > 1 else fr[0]
            strip.alpha_composite(row[i], (k * (w + 4) + 2, 2))
        rows.append((cell, strip.resize((strip.width * S, strip.height * S), Image.NEAREST)))
    W = max(r[1].width for r in rows) + 40
    H = sum(r[1].height + 6 for r in rows)
    sh = Image.new("RGBA", (W, H), bg.getpixel((20, 20)))
    d = ImageDraw.Draw(sh)
    y = 0
    for cell, st in rows:
        d.text((4, y + 4), cell, fill=(255, 255, 255, 255))
        sh.alpha_composite(st, (24, y))
        y += st.height + 6
    p = os.path.join(OUT, look, "sheet_x3.png")
    sh.save(p)
    print(p)


def rim_recolor(a: np.ndarray, hexc: str) -> np.ndarray:
    """Danger on the silhouette only: opaque pixels on the outline that sit on a line (>= 2 opaque 4-neighbours, so lone dust stays pale) go crimson; the facets inside stay ice."""
    c = [int(hexc[i:i + 2], 16) for i in (1, 3, 5)]
    m = a[..., 3] > 0
    p = np.pad(m, 1)
    n4 = p[:-2, 1:-1].astype(int) + p[2:, 1:-1] + p[1:-1, :-2] + p[1:-1, 2:]
    edge = m & (n4 < 4) & (n4 >= 2)
    out = a.copy()
    out[edge, 0], out[edge, 1], out[edge, 2] = c
    return out


def bake(look: str) -> None:
    b = BAKE[look]
    cell = b["cell"]
    c = cfg(b.get("from", look))["cands"][cell]
    fr, px = load_cell(b.get("from", look), cell)
    px["_dx"] = b.get("dx", 0)
    px["_dy"] = b.get("dy", 0)
    fr = head_crop(fr, px, b["crop"])
    rows: list[list[Image.Image]] = []
    n = len(fr[0])
    if b["mode"] == "frames":
        rows = [[fr[0][i] for i in b["idx"]]]
        if b.get("mirror"):
            rows += [[f.transpose(Image.FLIP_LEFT_RIGHT) for f in rows[0]]]
    elif b["mode"] == "spin":
        rows = [[fr[i % len(fr)][(i * b["frame_step"]) % n] for i in range(b["steps"])]]
    else:
        idx = [int(i * n / b["frames"]) for i in range(b["frames"])]
        rows = [[r[i] for i in idx] for r in fr]
        if b.get("mirror"):
            rows += [[f.transpose(Image.FLIP_LEFT_RIGHT) for f in r] for r in rows[: len(fr)]]
    # one union box over every frame, the pivot kept inside; alpha snapped to 0 / 255
    w, h = rows[0][0].size
    ys, xs = [], []
    for r in rows:
        for f in r:
            a = np.array(f)[..., 3]
            yy, xx = np.nonzero(a >= 128)
            if len(xx):
                ys += [yy.min(), yy.max()]
                xs += [xx.min(), xx.max()]
    x0, x1, y0, y1 = int(min(xs)), int(max(xs)) + 1, int(min(ys)), int(max(ys)) + 1
    cw, ch = x1 - x0, y1 - y0
    cols = max(len(r) for r in rows)
    out = Image.new("RGBA", (cols * cw, len(rows) * ch), (0, 0, 0, 0))
    for ri, r in enumerate(rows):
        for ci, f in enumerate(r):
            a = np.array(f.crop((x0, y0, x1, y1)))
            a[a[..., 3] < 128] = 0
            a[a[..., 3] >= 128, 3] = 255
            if b.get("rim"):
                a = rim_recolor(a, b["rim"])
            out.paste(Image.fromarray(a), (ci * cw, ri * ch))
    dst = os.path.join(ROOT, *str(b.get("dest", "assets/enemies/fx/shots")).split("/"))
    os.makedirs(dst, exist_ok=True)
    out.save(os.path.join(dst, look + ".png"))
    w0, h0 = b["crop"]
    pcx = w0 // 2 - int(b.get("dx", 0))  # the pivot inside the crop
    pcy = h0 // 2 - int(b.get("dy", 0))
    pivot_x, pivot_y = pcx - x0, pcy - y0
    pivot_mx = (w0 - 1 - pcx) - x0
    meta = {"cell": [cw, ch], "pivot": [pivot_x, pivot_y], "pivot_m": [pivot_mx, pivot_y], "frames": cols, "rows": len(rows), "fps": b["fps"], "mode": b["mode"], "erupt": b.get("erupt", 0),
            "angles": c.get("angles", [0]) if b["mode"] == "aim" else [], "mirrored": bool(b.get("mirror")), "behaviour": b["behaviour"],
            "source": f"pixelfx {c['fx']} (cell {cell}, picked by eye: proofs/fx_pick/r45_m_{look}.html)", "opts": c["opts"]}
    json.dump(meta, open(os.path.join(dst, look + ".json"), "w"), indent=1)
    print(look, out.size, meta["cell"], meta["pivot"], meta["pivot_m"])


# ---- the pick pages: 3 candidates (+ the lead's re-do) beside the enemy on a real background, moving, 1x and 3x
ENEMY = {  # look -> (sheet png, cell, idle col/row, anchor, hand offset from the feet (facing left toward the hero), the shot's plan, background)
    "gold_seed": ("assets/enemies/forest/gold_bloom/gold_bloom.png", 64, (0, 0), (32, 61), (-3, -42), "arc", BG_FOREST),
    "feather_spray": ("assets/enemies/forest/rot_crow/rot_crow.png", 64, (0, 0), (32, 61), (-10, -30), "straight", BG_FOREST),
    "root_lob": ("assets/enemies/forest/burrow_maw/burrow_maw.png", 47, (0, 0), (23, 46), (-10, -30), "arc", BG_FOREST),
}


def b64(path: str) -> str:
    import base64
    return "data:image/png;base64," + base64.b64encode(open(path, "rb").read()).decode()


def page(look: str) -> None:
    c = cfg(look)
    en_png, cell, (ec, er), anc, hand, plan, bgp = ENEMY[look]
    bg = Image.open(bgp).convert("RGBA").crop((330, 232, 330 + 192, 232 + 112)) if bgp == BG_SNOW else Image.open(bgp).convert("RGBA").crop((20, 232, 212, 344))
    tmp = os.path.join(OUT, look, "_bg.png")
    bg.save(tmp)
    cands = []
    for cell_id, spec in c["cands"].items():
        d = os.path.join(OUT, look, cell_id)
        j = json.load(open(os.path.join(d, cell_id + ".json")))
        px = j["meta"]["pixelfx"]
        cands.append({"id": cell_id, "fx": spec["fx"], "opts": json.dumps(spec["opts"])[:90], "img": b64(os.path.join(d, cell_id + ".png")), "fw": px["frameSize"][0], "fh": px["frameSize"][1], "n": px["frames"],
                      "rows": len(px["angles"]), "fps": px["fps"], "pivot": px["pivot"], "crop": spec.get("crop"), "dx": spec.get("dx", 0), "dy": spec.get("dy", 0)})
    picked = BAKE.get(look, {}).get("cell", "")
    html = """<!doctype html><meta charset=utf-8><title>r45 M pick: %(look)s</title>
<style>body{background:#10142a;color:#cfe;font:14px monospace;margin:16px}.row{display:flex;gap:16px;flex-wrap:wrap}canvas{image-rendering:pixelated;border:1px solid #345;background:#000}
.c{margin:8px 0}b{color:#ffd06a}.pick{color:#7f7}</style>
<h2>Run 45 lane M: %(look)s (the enemy beside each candidate; 3x on the left, 1x on the right; the pick is marked)</h2>
<p>Pick: <span class=pick>%(picked)s</span> (data/fx_picks.json key r45m_%(look)s). Plan: %(plan)s.</p><div id=out></div>
<script>
const C=%(cands)s, PLAN="%(plan)s", HAND=%(hand)s, ANC=%(anc)s, CELL=%(cell)d, EC=%(ec)d, ER=%(er)d, PICK="%(picked)s";
const load=s=>new Promise(r=>{const i=new Image();i.onload=()=>r(i);i.src=s});
(async()=>{const bg=await load("%(bg)s"),en=await load("%(en)s");
 for(const c of C){const im=await load(c.img);const wrap=document.createElement("div");wrap.className="c";
  wrap.innerHTML="<b>"+c.id+(c.id==PICK?" <span class=pick>(picked)</span>":"")+"</b> "+c.fx+" "+c.opts;document.getElementById("out").appendChild(wrap);
  const row=document.createElement("div");row.className="row";wrap.appendChild(row);
  for(const sc of [3,1]){const cv=document.createElement("canvas");cv.width=192;cv.height=112;cv.style.width=192*sc+"px";cv.style.height=112*sc+"px";row.appendChild(cv);c.cv=c.cv||[];c.cv.push(cv)}
  c.im=im}
 let t=0;setInterval(()=>{t++;for(const c of C){for(const cv of c.cv){const g=cv.getContext("2d");g.imageSmoothingEnabled=false;g.clearRect(0,0,192,112);g.drawImage(bg,0,0);
   const ex=150,ey=100;g.drawImage(en,EC*CELL,ER*CELL,CELL,CELL,ex-ANC[0],ey-ANC[1],CELL,CELL);
   const hx=ex+HAND[0],hy=ey+HAND[1];const k=t%%90;let x=hx,y=hy;
   if(PLAN=="straight"){x=hx-(k/90)*120;y=hy+(k/90)*30}else if(PLAN=="arc"){x=hx-(k/90)*110;y=hy+(-38*Math.sin(Math.PI*k/90)*0+ (k/90)*40)-22*Math.sin(Math.PI*k/90)}else if(PLAN=="wave"){x=hx-(k/90)*120;y=ey}
   const fr=Math.floor(t*c.fps/60/ (PLAN=="wave"?1:1))%%c.n;const row=PLAN=="straight"?Math.floor(t/3)%%c.rows:0;
   g.save();g.translate(Math.round(x),Math.round(y));
   if(PLAN=="beam"||PLAN=="straight"||PLAN=="arc"||PLAN=="wave"){g.scale(-1,1)}
   g.drawImage(c.im,fr*c.fw,row*c.fh,c.fw,c.fh,-c.pivot[0],-c.pivot[1],c.fw,c.fh);g.restore();
   g.fillStyle="#8c8";g.fillRect(40,100,6,12)}}},33)})();
</script>""" % {"look": look, "picked": picked, "plan": plan, "cands": json.dumps(cands), "hand": list(hand), "anc": list(anc), "cell": cell, "ec": ec, "er": er, "bg": b64(tmp), "en": b64(os.path.join(ROOT, en_png))}
    outp = os.path.join(ROOT, "proofs", "fx_pick", f"r45_m_{look}.html")
    os.makedirs(os.path.dirname(outp), exist_ok=True)
    open(outp, "w", encoding="utf-8").write(html)
    print(outp, len(html) // 1024, "KB")


def main() -> None:
    if len(sys.argv) < 3:
        print(__doc__)
        return
    cmd, look = sys.argv[1], sys.argv[2]
    if cmd == "render":
        for cell, c in cfg(look)["cands"].items():
            run_export(look, cell, c)
    elif cmd == "sheet":
        sheet(look)
    elif cmd == "bake":
        bake(look)
    elif cmd == "page":
        page(look)


if __name__ == "__main__":
    main()
