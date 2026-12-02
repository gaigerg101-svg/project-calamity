#!/usr/bin/env python3
"""Run 18 lane B: full-frame captures (<dir>/<prefix>_NNNN.png) on a sheet at a scale (1 = native), every `step`-th file, names under.
  python -I tools/r18b/frame_sheet.py <dir> <prefix> <out_stem> [--scale 0.5] [--step 4] [--per 5] [--chunk 25] [--crop x,y,w,h]"""
import re
import sys
from pathlib import Path
from PIL import Image, ImageDraw
a = sys.argv[1:]
d, prefix, out = Path(a.pop(0)), a.pop(0), a.pop(0)
S, STEP, PER, CHUNK, CROP = 0.5, 4, 5, 25, None
while a:
    k, v = a.pop(0), a.pop(0)
    if k == "--scale":
        S = float(v)
    elif k == "--step":
        STEP = int(v)
    elif k == "--per":
        PER = int(v)
    elif k == "--chunk":
        CHUNK = int(v)
    elif k == "--crop":
        CROP = tuple(int(x) for x in v.split(","))
fs = sorted(d.glob(f"{prefix}_*.png"), key=lambda f: int(re.findall(r"(\d+)", f.stem)[-1]))[::STEP]
for part in range(0, len(fs), CHUNK):
    ch = fs[part:part + CHUNK]
    im0 = Image.open(ch[0])
    if CROP:
        im0 = im0.crop((CROP[0], CROP[1], CROP[0] + CROP[2], CROP[1] + CROP[3]))
    W, H = int(im0.width * S), int(im0.height * S)
    img = Image.new("RGB", (PER * W, ((len(ch) + PER - 1) // PER) * (H + 12)), (0, 0, 0))
    dr = ImageDraw.Draw(img)
    for k, f in enumerate(ch):
        im = Image.open(f).convert("RGB")
        if CROP:
            im = im.crop((CROP[0], CROP[1], CROP[0] + CROP[2], CROP[1] + CROP[3]))
        im = im.resize((W, H), Image.NEAREST)
        x, y = (k % PER) * W, (k // PER) * (H + 12)
        img.paste(im, (x, y))
        dr.text((x + 2, y + H), f.stem, fill=(255, 200, 50))
    p = f"{out}_{part // CHUNK}.png"
    img.save(p)
    print(p, img.size)
