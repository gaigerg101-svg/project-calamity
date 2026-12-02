"""Run 29 W: a contact sheet of a strip dir (f_NNN.png): every --step-th frame, --scale (0.5 = half size), --cols columns, labelled."""
import glob, os, sys
from PIL import Image, ImageDraw
d = sys.argv[1]
a = dict(x[2:].split("=", 1) for x in sys.argv[2:] if x.startswith("--"))
step, scale, cols = int(a.get("step", 4)), float(a.get("scale", 0.5)), int(a.get("cols", 4))
first, last = int(a.get("first", 0)), int(a.get("last", 99999))
fs = sorted(glob.glob(os.path.join(d, "f_*.png")))[first:last + 1:step]
w, h = int(640 * scale), int(360 * scale)
rows = (len(fs) + cols - 1) // cols
sheet = Image.new("RGB", (cols * (w + 4), rows * (h + 4)), (255, 0, 255))
for i, f in enumerate(fs):
    im = Image.open(f).convert("RGB").resize((w, h), Image.NEAREST)
    ImageDraw.Draw(im).text((3, 2), os.path.basename(f)[2:5], fill=(255, 255, 0))
    sheet.paste(im, ((i % cols) * (w + 4), (i // cols) * (h + 4)))
out = a.get("out", os.path.join(d, "sheet.png"))
sheet.save(out)
print("W SHEET", out, len(fs))
