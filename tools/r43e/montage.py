"""Run 43 E: tile cropped 1x stills into one sheet. usage: python tools/r43e/montage.py <out.png> <x0,y0,x1,y1> <cols> <img> [<img> ...]"""
import sys
from PIL import Image, ImageDraw
out, box, cols = sys.argv[1], [int(v) for v in sys.argv[2].split(",")], int(sys.argv[3])
files = sys.argv[4:]
w, h = box[2] - box[0], box[3] - box[1]
rows = (len(files) + cols - 1) // cols
sh = Image.new("RGB", (cols * (w + 4) + 4, rows * (h + 14) + 4), (20, 20, 28))
d = ImageDraw.Draw(sh)
for i, f in enumerate(files):
    im = Image.open(f).convert("RGB").crop(box)
    x, y = 4 + (i % cols) * (w + 4), 4 + (i // cols) * (h + 14) + 10
    sh.paste(im, (x, y))
    d.text((x + 2, y - 10), f.replace("\\", "/").split("/")[-1][:48], fill=(255, 255, 255))
sh.save(out)
print(out, sh.size)
