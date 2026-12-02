"""Run 58 lane B: a per-tick pair strip at 1x: the ON film's cells (top of each pair) above the OFF film's (bottom), every --step ticks, labelled.
python tools/r58b/pair_strip.py <on dir> <off dir> <out png> --crop=x,y,w,h [--from=0] [--to=999] [--step=4] [--wrap=8]"""
import sys
from pathlib import Path
from PIL import Image, ImageDraw

a = {k[2:].split("=")[0]: k.split("=", 1)[1] for k in sys.argv[4:] if k.startswith("--")}
on, off, out = Path(sys.argv[1]), Path(sys.argv[2]), Path(sys.argv[3])
x, y, w, h = (int(v) for v in a.get("crop", "0,0,640,360").split(","))
f0, f1, st, wrap = int(a.get("from", 0)), int(a.get("to", 9999)), int(a.get("step", 4)), int(a.get("wrap", 8))
n = min(len(list(on.glob("*.png"))), len(list(off.glob("*.png"))))
ticks = [t for t in range(f0, min(n, f1 + 1), st)]
rows = (len(ticks) + wrap - 1) // wrap
g = Image.new("RGB", (wrap * (w + 2), rows * (2 * h + 14)), (24, 20, 30))
d = ImageDraw.Draw(g)
for k, t in enumerate(ticks):
    cx, cy = (k % wrap) * (w + 2), (k // wrap) * (2 * h + 14)
    d.text((cx + 2, cy), f"{t} ON / OFF", fill=(230, 230, 120))
    g.paste(Image.open(on / f"{t:04d}.png").convert("RGB").crop((x, y, x + w, y + h)), (cx, cy + 12))
    g.paste(Image.open(off / f"{t:04d}.png").convert("RGB").crop((x, y, x + w, y + h)), (cx, cy + 12 + h))
out.parent.mkdir(parents=True, exist_ok=True)
g.save(out)
print(out, g.size, len(ticks), "pairs")
