"""Run 27 lane W: a quick look sheet: every PNG given, on a mid-dark backdrop, scaled x<k> nearest, in a row-wrapped grid.
  python tools/r27/w_sheet.py <out.png> <k> <png> ...
"""
import sys
from PIL import Image
out, k, paths = sys.argv[1], int(sys.argv[2]), sys.argv[3:]
ims = [Image.open(p).convert("RGBA") for p in paths]
W = 1600
x = y = 0; rowh = 0; places = []
for im in ims:
    w, h = im.size[0] * k, im.size[1] * k
    if x + w > W and x > 0:
        x = 0; y += rowh + 8; rowh = 0
    places.append((x, y)); x += w + 8; rowh = max(rowh, h)
sh = Image.new("RGBA", (W, y + rowh), (40, 36, 52, 255))
for im, (px, py) in zip(ims, places):
    sh.alpha_composite(im.resize((im.size[0] * k, im.size[1] * k), Image.NEAREST), (px, py))
sh.save(out)
