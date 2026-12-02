#!/usr/bin/env python3
"""Run 13 lane D: a look sheet. python tools/r13d_sheet.py <out.png> <scale> <x,y,w,h> <file> [<file> ...]: each file (under proofs/r13/d) cropped, scaled by a whole number (nearest), stacked."""
import sys
from pathlib import Path
from PIL import Image

D = Path(__file__).resolve().parent.parent / "proofs/r13/d"
out, scale = sys.argv[1], int(sys.argv[2])
x, y, w, h = (int(v) for v in sys.argv[3].split(","))
files = sys.argv[4:]
sheet = Image.new("RGB", (w * scale, (h * scale + 4) * len(files)), (60, 60, 60))
for i, f in enumerate(files):
    im = Image.open(D / f).convert("RGB").crop((x, y, x + w, y + h)).resize((w * scale, h * scale), Image.NEAREST)
    sheet.paste(im, (0, i * (h * scale + 4)))
sheet.save(D / out)
