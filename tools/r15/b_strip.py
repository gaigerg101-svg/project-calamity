#!/usr/bin/env python3
"""Run 15 lane B: a 12 fps sheet (every 5th frame) of an every-tick strip, 1x, labelled with the tick, stamped.
  python tools/r15/b_strip.py <frames dir> <out.png> <stamp> [--every 5] [--cols 4]"""
import sys
from pathlib import Path
from PIL import Image, ImageDraw

a = sys.argv[1:]
d, out, stamp = Path(a[0]), Path(a[1]), a[2]
every = int(a[a.index("--every") + 1]) if "--every" in a else 5
cols = int(a[a.index("--cols") + 1]) if "--cols" in a else 4
fs = sorted(d.glob("f*.png"))[::every]
W, H = Image.open(fs[0]).size
rows = (len(fs) + cols - 1) // cols
sheet = Image.new("RGB", (W * cols, (H + 12) * rows + 14), (20, 20, 20))
dr = ImageDraw.Draw(sheet)
dr.text((2, 1), f"{stamp}  {d.name}  every {every}th tick (12 fps), 1x", fill=(255, 220, 0))
for i, f in enumerate(fs):
    x, y = (i % cols) * W, (i // cols) * (H + 12) + 14
    sheet.paste(Image.open(f), (x, y + 12))
    dr.text((x + 2, y), f"t{i * every}", fill=(255, 255, 0))
out.parent.mkdir(parents=True, exist_ok=True)
sheet.save(out)
print(out, sheet.size, len(fs))
