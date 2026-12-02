#!/usr/bin/env python3
"""gridview: one drawing at 6x with a coordinate grid (every 10 px labelled), for picking hand-fix rectangles (recipe "erase").

    python -I tools/pixellab/gridview.py <png> <out.png> [x0,y0,x1,y1]
"""
from __future__ import annotations

import sys

from PIL import Image, ImageDraw

src, out = sys.argv[1], sys.argv[2]
im = Image.open(src).convert("RGBA")
box = tuple(int(v) for v in sys.argv[3].split(",")) if len(sys.argv) > 3 else (0, 0, im.width - 1, im.height - 1)
k = 6
crop = im.crop((box[0], box[1], box[2] + 1, box[3] + 1))
bg = Image.new("RGBA", crop.size, (56, 54, 70, 255))
bg.alpha_composite(crop)
big = bg.resize((crop.width * k, crop.height * k), Image.NEAREST).convert("RGB")
d = ImageDraw.Draw(big)
for x in range(box[0] - box[0] % 10 + 10, box[2] + 1, 10):
    px = (x - box[0]) * k
    d.line([(px, 0), (px, big.height)], fill=(90, 90, 120))
    d.text((px + 2, 2), str(x), fill=(255, 235, 120))
for y in range(box[1] - box[1] % 10 + 10, box[3] + 1, 10):
    py = (y - box[1]) * k
    d.line([(0, py), (big.width, py)], fill=(90, 90, 120))
    d.text((2, py + 2), str(y), fill=(255, 235, 120))
big.save(out)
