"""Run 58 lane B: a per-tick strip from a film folder of NNNN.png (640 x 360, sRGB as saved by tools/r58b/film_b.gd), at 1x, each cell labelled with its
tick. python tools/r58b/strip_b.py <film dir> <out png> --crop=x,y,w,h [--from=0] [--to=999] [--step=1] [--wrap=12] [--scale=1]"""
import sys
from pathlib import Path
from PIL import Image, ImageDraw

args = {a[2:].split("=")[0]: a.split("=", 1)[1] for a in sys.argv[3:] if a.startswith("--")}
src, out = Path(sys.argv[1]), Path(sys.argv[2])
x, y, w, h = (int(v) for v in args.get("crop", "0,0,640,360").split(","))
f0, f1, st = int(args.get("from", 0)), int(args.get("to", 9999)), int(args.get("step", 1))
wrap, sc = int(args.get("wrap", 12)), int(args.get("scale", 1))
files = sorted(src.glob("*.png"))
cells = [(i, f) for i, f in enumerate(files) if f0 <= i <= f1 and (i - f0) % st == 0]
rows = (len(cells) + wrap - 1) // wrap
g = Image.new("RGB", (wrap * (w + 2), rows * (h + 12)), (24, 20, 30))
d = ImageDraw.Draw(g)
for k, (i, f) in enumerate(cells):
    cx, cy = (k % wrap) * (w + 2), (k // wrap) * (h + 12)
    g.paste(Image.open(f).convert("RGB").crop((x, y, x + w, y + h)), (cx, cy + 12))
    d.text((cx + 2, cy), str(i), fill=(230, 230, 120))
if sc != 1:
    g = g.resize((g.width * sc, g.height * sc), Image.NEAREST)
out.parent.mkdir(parents=True, exist_ok=True)
g.save(out)
print(out, g.size, len(cells), "cells")
