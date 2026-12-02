"""Run 52 lane E: a labelled sheet of chosen per-tick shots (crop, scale): python tools/r52e/pick_ticks.py <shots dir> <crop x,y,w,h> <scale> <ticks a,b,c> <out.png> [cols]"""
import sys
from pathlib import Path
from PIL import Image, ImageDraw

d, crop, scale, ticks, out = Path(sys.argv[1]), [int(v) for v in sys.argv[2].split(",")], int(sys.argv[3]), [int(v) for v in sys.argv[4].split(",")], Path(sys.argv[5])
cols = int(sys.argv[6]) if len(sys.argv) > 6 else 5
cw, ch = crop[2] * scale, crop[3] * scale
rows = (len(ticks) + cols - 1) // cols
sheet = Image.new("RGBA", (cols * (cw + 2), rows * (ch + 14)), (30, 30, 40, 255))
dr = ImageDraw.Draw(sheet)
for i, t in enumerate(ticks):
    im = Image.open(d / f"tick_{t:04d}.png").convert("RGBA").crop((crop[0], crop[1], crop[0] + crop[2], crop[1] + crop[3]))
    im = im.resize((cw, ch), Image.NEAREST)
    x, y = (i % cols) * (cw + 2), (i // cols) * (ch + 14)
    sheet.alpha_composite(im, (x, y + 12))
    dr.text((x + 2, y), f"t{t}", fill=(255, 230, 90, 255))
out.parent.mkdir(parents=True, exist_ok=True)
sheet.save(out)
print(out, sheet.size)
