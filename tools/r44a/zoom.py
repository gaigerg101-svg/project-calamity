"""Run 44 A: one row of the same crop from several 1x stills, scaled (nearest): python tools/r44a/zoom.py <out.png> <x0,y0,x1,y1> <scale> <png> [<png> ...]"""
import sys
from PIL import Image
out, box, sc = sys.argv[1], [int(v) for v in sys.argv[2].split(",")], int(sys.argv[3])
fs = sys.argv[4:]
w, h = (box[2] - box[0]) * sc, (box[3] - box[1]) * sc
S = Image.new("RGB", (len(fs) * (w + 4), h), "#000000")
for i, f in enumerate(fs):
    S.paste(Image.open(f).convert("RGB").crop(box).resize((w, h), Image.NEAREST), (i * (w + 4), 0))
S.save(out)
print(out, S.size)
