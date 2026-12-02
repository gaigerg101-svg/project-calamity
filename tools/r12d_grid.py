"""Run 12 lane D: put several 3x crops in one labelled grid.  python tools/r12d_grid.py <out.png> <cols> <img>..."""
import sys
from PIL import Image, ImageDraw
out, cols, paths = sys.argv[1], int(sys.argv[2]), sys.argv[3:]
ims = [Image.open(p).convert("RGB") for p in paths]
w, h = ims[0].size
rows = (len(ims) + cols - 1) // cols
g = Image.new("RGB", (cols * (w + 4), rows * (h + 16)), (0, 0, 0))
d = ImageDraw.Draw(g)
for i, (p, im) in enumerate(zip(paths, ims)):
    x, y = (i % cols) * (w + 4), (i // cols) * (h + 16)
    g.paste(im, (x, y + 14))
    d.text((x + 2, y + 1), p.split("/")[-1], fill=(255, 220, 120))
g.save(out)
print(out, g.size)
