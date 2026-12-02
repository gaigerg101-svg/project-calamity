"""Run 42 E: a gridded zoom of a sprite to read coordinates. usage: python tools/r42e/grid.py <png> <out> [scale=10]"""
import sys
from PIL import Image, ImageDraw
src, out = sys.argv[1], sys.argv[2]
sc = int(sys.argv[3]) if len(sys.argv) > 3 else 10
im = Image.open(src).convert("RGBA")
w, h = im.size
big = Image.new("RGBA", (w * sc + 20, h * sc + 20), (60, 56, 80, 255))
big.alpha_composite(im.resize((w * sc, h * sc), Image.NEAREST), (20, 20))
d = ImageDraw.Draw(big)
for x in range(0, w, 4):
    d.line([(20 + x * sc, 14 if x % 8 else 6), (20 + x * sc, 20 + h * sc)], fill=(255, 255, 255, 60 if x % 8 else 130))
    if x % 8 == 0:
        d.text((22 + x * sc, 2), str(x), fill=(255, 255, 255, 255))
for y in range(0, h, 4):
    d.line([(14 if y % 8 else 6, 20 + y * sc), (20 + w * sc, 20 + y * sc)], fill=(255, 255, 255, 60 if y % 8 else 130))
    if y % 8 == 0:
        d.text((0, 22 + y * sc), str(y), fill=(255, 255, 255, 255))
big.save(out)
print(out, big.size)
