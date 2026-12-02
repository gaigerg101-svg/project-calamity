"""Run 39 U: a 3x contact sheet of a recorded clip's frames (default 6 per row) -> <clips dir>/<id>_sheet3x.png.   python tools/r39u/sheet.py <clips dir> <id> [cols] [prefix: f|full]"""
import sys, os, glob
from PIL import Image, ImageDraw
d, cid = sys.argv[1], sys.argv[2]
cols = int(sys.argv[3]) if len(sys.argv) > 3 else 6
pre = sys.argv[4] if len(sys.argv) > 4 else "f"
fs = sorted(glob.glob(os.path.join(d, cid, pre + "[0-9][0-9][0-9].png")))
ims = [Image.open(f).convert("RGB") for f in fs]
w, h = ims[0].size
S = 3 if pre == "f" else 1
rows = (len(ims) + cols - 1) // cols
sheet = Image.new("RGB", (cols * (w * S + 4), rows * (h * S + 4)), (12, 12, 16))
dr = ImageDraw.Draw(sheet)
for i, im in enumerate(ims):
    x, y = (i % cols) * (w * S + 4), (i // cols) * (h * S + 4)
    sheet.paste(im.resize((w * S, h * S), Image.NEAREST), (x, y))
    dr.text((x + 3, y + 2), str(i), fill=(255, 255, 255))
out = os.path.join(d, cid + ("_sheet3x.png" if pre == "f" else "_full.png"))
sheet.save(out)
print(out, sheet.size)
