#!/usr/bin/env python3
"""Run 18 lane B: Desire atlas cells by index (or by clip: all distinct frames of its tick_to_frame) at Sx on the night colour, names under.
  python -I tools/r18b/desire_frames.py out.png [--scale 2] [--per 8] [--atlas path.json] idx|clip ...   (a range: 499-505)"""
import json
import sys
from pathlib import Path
from PIL import Image, ImageDraw
ROOT = Path(__file__).resolve().parents[2]
args = sys.argv[1:]
out = args.pop(0)
S, PER = 2, 8
atlas = ROOT / "assets/bosses/desire_r15/desire.json"
while args and args[0].startswith("--"):
    k = args.pop(0)
    v = args.pop(0)
    if k == "--scale":
        S = int(v)
    elif k == "--per":
        PER = int(v)
    elif k == "--atlas":
        atlas = Path(v)
d = json.loads(atlas.read_text())
sheet = Image.open(atlas.with_suffix(".png")).convert("RGBA")
cw, ch = d["cell"]
frames = d["frames"]
idx = []
for a in args:
    if a in d["animations"]:
        seen = []
        for f in d["animations"][a]["tick_to_frame"]:
            if f not in seen:
                seen.append(f)
        idx += [(f, a) for f in seen]
    elif "-" in a:
        lo, hi = a.split("-")
        idx += [(i, "") for i in range(int(lo), int(hi) + 1)]
    else:
        idx.append((int(a), ""))
rows = (len(idx) + PER - 1) // PER
img = Image.new("RGBA", (PER * cw * S, rows * (ch * S + 12)), (26, 21, 38, 255))
dr = ImageDraw.Draw(img)
ax, ay = d["anchor"]
for k, (i, clip) in enumerate(idx):
    f = frames[i]["frame"]
    c = sheet.crop((f["x"], f["y"], f["x"] + f["w"], f["y"] + f["h"])).resize((cw * S, ch * S), Image.NEAREST)
    x, y = (k % PER) * cw * S, (k // PER) * (ch * S + 12)
    img.alpha_composite(c, (x, y))
    dr.line([(x + ax * S - 3, y + ay * S), (x + ax * S + 3, y + ay * S)], fill=(80, 200, 80, 255))
    dr.text((x + 2, y + ch * S), f"{i} {frames[i]['filename']} {clip}", fill=(255, 200, 50, 255))
img.save(out)
print(out, img.size, len(idx))
