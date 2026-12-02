"""Run 27 lane S: a contact sheet of a frame folder (NNNN.png) at 3x (or --scale), --cols per row. python tools/r27/s_sheet.py <dir> [--scale=3] [--cols=6] [--crop=x,y,w,h] [--step=1]"""
import sys, os
from PIL import Image
d = sys.argv[1]
scale, cols, crop, step = 3, 6, None, 1
for a in sys.argv[2:]:
    if a.startswith("--scale="): scale = int(a[8:])
    if a.startswith("--cols="): cols = int(a[7:])
    if a.startswith("--crop="): crop = tuple(int(v) for v in a[7:].split(","))
    if a.startswith("--step="): step = int(a[7:])
fs = sorted(f for f in os.listdir(d) if f[:4].isdigit() and f.endswith(".png"))[::step]
ims = []
for f in fs:
    im = Image.open(os.path.join(d, f)).convert("RGB")
    if crop: im = im.crop((crop[0], crop[1], crop[0] + crop[2], crop[1] + crop[3]))
    ims.append(im)
w, h = ims[0].size
rows = (len(ims) + cols - 1) // cols
out = Image.new("RGB", (cols * w * scale + (cols - 1) * 4, rows * h * scale + (rows - 1) * 4), (255, 0, 255))
for i, im in enumerate(ims):
    out.paste(im.resize((w * scale, h * scale), Image.NEAREST), ((i % cols) * (w * scale + 4), (i // cols) * (h * scale + 4)))
p = os.path.join(d, "sheet.png") if not crop else os.path.join(d, "sheet_crop.png")
out.save(p)
print(p, out.size, len(ims))
