#!/usr/bin/env python3
"""Run 17 lane B: a quick look sheet of raw drawings at 3x on the night colour (names under each). python -I tools/r17b/view.py out.png a.png b.png ..."""
import sys
from pathlib import Path
from PIL import Image, ImageDraw
out, files = sys.argv[1], sys.argv[2:]
S, PER = 3, 6
ims = [Image.open(f).convert("RGBA") for f in files]
cw = max(i.width for i in ims) * S + 8
ch = max(i.height for i in ims) * S + 20
rows = (len(ims) + PER - 1) // PER
sheet = Image.new("RGBA", (cw * min(PER, len(ims)), ch * rows), (26, 21, 38, 255))
d = ImageDraw.Draw(sheet)
for k, (im, f) in enumerate(zip(ims, files)):
    x, y = (k % PER) * cw, (k // PER) * ch
    sheet.alpha_composite(im.resize((im.width * S, im.height * S), Image.NEAREST), (x + 4, y + 4))
    d.text((x + 4, y + ch - 14), Path(f).stem, fill=(255, 201, 52, 255))
sheet.save(out)
