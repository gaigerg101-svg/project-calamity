"""Run 38 lane E: a contact sheet of a stage dir (tools/r38/e_stage.gd). python tools/r38/e_sheet.py <dir> <x0,y0,x1,y1> <scale> <cols> [first:last:step]"""
import glob
import sys
from PIL import Image

d, box, scale, cols = sys.argv[1], [int(v) for v in sys.argv[2].split(",")], int(sys.argv[3]), int(sys.argv[4])
fs = sorted(f for f in glob.glob(d + "/0*.png"))
if len(sys.argv) > 5:
    a, b, c = (int(v) for v in sys.argv[5].split(":"))
    fs = fs[a:b:c]
w, h = box[2] - box[0], box[3] - box[1]
rows = (len(fs) + cols - 1) // cols
sh = Image.new("RGB", (cols * w * scale, rows * h * scale))
for i, f in enumerate(fs):
    im = Image.open(f).convert("RGB").crop(tuple(box)).resize((w * scale, h * scale), Image.NEAREST)
    sh.paste(im, ((i % cols) * w * scale, (i // cols) * h * scale))
out = d + "/_crop_sheet.png"
sh.save(out)
print(out, sh.size, len(fs))
