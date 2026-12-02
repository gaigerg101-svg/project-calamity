"""Run 52 lane E: python tools/r52e/show.py <out.png> <scale> <bg frame dir> <i,j,k...> : baked frames cropped to their common bbox, side by side, at <scale>x."""
import sys
from pathlib import Path
from PIL import Image
out, sc, d, idx = Path(sys.argv[1]), int(sys.argv[2]), Path(sys.argv[3]), sys.argv[4].split(",")
fr = [Image.open(d / (f"rig_{int(i):02d}.png" if i.isdigit() else i + ".png")).convert("RGBA") for i in idx]
bb = [f.getchannel("A").getbbox() for f in fr]
x0, y0 = min(b[0] for b in bb) - 2, min(b[1] for b in bb) - 2
x1, y1 = max(b[2] for b in bb) + 2, max(b[3] for b in bb) + 2
w, h = (x1 - x0) * sc, (y1 - y0) * sc
sheet = Image.new("RGBA", (len(fr) * (w + 4), h), (40, 38, 56, 255))
for k, f in enumerate(fr):
    sheet.alpha_composite(f.crop((x0, y0, x1, y1)).resize((w, h), Image.NEAREST), (k * (w + 4), 0))
sheet.save(out)
print(out, sheet.size)
