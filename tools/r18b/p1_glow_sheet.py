#!/usr/bin/env python3
"""Run 18 lane B: every distinct drawing of the given Desire clips at Sx with the GLOW layer painted gold (what a parry tell shows; the halo arc
is always on it), the halo/head/hand_r sockets marked. python -I tools/r18b/p1_glow_sheet.py out.png [--scale 2] clip ..."""
import json
import sys
from pathlib import Path
from PIL import Image, ImageDraw
ROOT = Path(__file__).resolve().parents[2]
args = sys.argv[1:]
out = args.pop(0)
S = 2
if args and args[0] == "--scale":
    args.pop(0)
    S = int(args.pop(0))
d = json.loads((ROOT / "assets/bosses/desire_r15/desire.json").read_text())
sh = Image.open(ROOT / "assets/bosses/desire_r15/desire.png").convert("RGBA")
gl = Image.open(ROOT / "assets/bosses/desire_r15/desire_glow.png").convert("RGBA")
idx = []
for c in args:
    for f in d["animations"][c]["tick_to_frame"]:
        if (f, c) not in idx and f not in [i for i, _ in idx if _ == c]:
            idx.append((f, c))
PER = 8
img = Image.new("RGBA", (PER * 160 * S, ((len(idx) + PER - 1) // PER) * (128 * S + 12)), (26, 21, 38, 255))
dr = ImageDraw.Draw(img)
for k, (i, c) in enumerate(idx):
    f = d["frames"][i]["frame"]
    box = (f["x"], f["y"], f["x"] + f["w"], f["y"] + f["h"])
    cell, g = sh.crop(box), gl.crop(box)
    cp, gp = cell.load(), g.load()
    for y in range(cell.height):
        for x in range(cell.width):
            if gp[x, y][3]:
                cp[x, y] = (255, 201, 52, 255)
    x0, y0 = (k % PER) * 160 * S, (k // PER) * (128 * S + 12)
    img.alpha_composite(cell.resize((cell.width * S, cell.height * S), Image.NEAREST), (x0, y0))
    name = d["frames"][i]["filename"]
    s = d["sockets"].get(name, {})
    for key, col in (("hand_r", (0, 255, 0, 255)), ("halo", (0, 200, 255, 255))):
        if key in s:
            hx, hy = s[key]
            dr.rectangle([x0 + hx * S - 2, y0 + hy * S - 2, x0 + hx * S + 2, y0 + hy * S + 2], outline=col)
    dr.text((x0 + 2, y0 + 128 * S), f"{i} {name[4:]} {c}", fill=(255, 200, 50, 255))
img.save(out)
print(out, img.size, len(idx))
