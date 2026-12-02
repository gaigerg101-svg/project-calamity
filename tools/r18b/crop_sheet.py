#!/usr/bin/env python3
"""Run 18 lane B: a contact sheet of capture crops (files <prefix>_<tick>.png in a dir) at Sx, names under. python -I tools/r18b/crop_sheet.py dir out.png [--scale 3] [--per 6] [--step 1] prefix ..."""
import re
import sys
from pathlib import Path
from PIL import Image, ImageDraw
args = sys.argv[1:]
d, out = Path(args.pop(0)), args.pop(0)
S, PER, STEP = 3, 6, 1
while args and args[0].startswith("--"):
    k, v = args.pop(0), int(args.pop(0))
    S, PER, STEP = (v, PER, STEP) if k == "--scale" else (S, v, STEP) if k == "--per" else (S, PER, v)
files = []
for p in args:
    fs = sorted(d.glob(f"{p}_*.png"), key=lambda f: int(re.findall(r"_(\d+)\.png$", f.name)[0]))
    files += [f for f in fs if re.fullmatch(rf"{re.escape(p)}_\d+\.png", f.name)][::STEP]
im0 = Image.open(files[0])
w, h = im0.size
rows = (len(files) + PER - 1) // PER
sheet = Image.new("RGB", (PER * w * S, rows * (h * S + 14)), (0, 0, 0))
dr = ImageDraw.Draw(sheet)
for k, f in enumerate(files):
    x, y = (k % PER) * w * S, (k // PER) * (h * S + 14)
    sheet.paste(Image.open(f).convert("RGB").resize((w * S, h * S), Image.NEAREST), (x, y))
    dr.text((x + 3, y + h * S + 1), f.stem, fill=(255, 200, 50))
sheet.save(out)
print(out, sheet.size, len(files))
