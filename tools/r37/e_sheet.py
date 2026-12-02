#!/usr/bin/env python3
"""Run 37 lane E: a contact sheet of stills. e_sheet.py <out.png> <cols> <scale> <crop x0,y0,x1,y1|-> <file>... ; label = the file's tail."""
import os, sys
from PIL import Image, ImageDraw
out, cols, scale, crop = sys.argv[1], int(sys.argv[2]), float(sys.argv[3]), sys.argv[4]
files = sys.argv[5:]
ims = []
for f in files:
    im = Image.open(f).convert("RGB")
    if crop != "-":
        x0, y0, x1, y1 = [int(v) for v in crop.split(",")]
        im = im.crop((x0, y0, x1, y1))
    if scale != 1:
        im = im.resize((int(im.width * scale), int(im.height * scale)), Image.NEAREST)
    ims.append((os.path.basename(f), im))
w = max(i.width for _, i in ims); h = max(i.height for _, i in ims)
rows = (len(ims) + cols - 1) // cols
S = Image.new("RGB", (cols * (w + 4) + 4, rows * (h + 14) + 4), (40, 40, 60))
d = ImageDraw.Draw(S)
for k, (n, im) in enumerate(ims):
    x = 4 + (k % cols) * (w + 4); y = 4 + (k // cols) * (h + 14)
    d.text((x, y), n.replace(".png", ""), fill=(255, 255, 255))
    S.paste(im, (x, y + 12))
S.save(out); print("wrote", out, S.size)
