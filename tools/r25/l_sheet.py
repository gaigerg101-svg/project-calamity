"""Run 25 lane L: a still sheet from tools/r25/l_stills.gd's output: one row per shot, one column per variant (labelled), at 1x or 2x.
    python tools/r25/l_sheet.py <dir> <out.png> [--cols=r24,A,B,C] [--rooms=chapel_440,...] [--scale=1] [--crop=x,y,w,h]"""
import sys
from pathlib import Path
from PIL import Image, ImageDraw

d = Path(sys.argv[1]); out = Path(sys.argv[2])
opts = dict(a[2:].split("=", 1) for a in sys.argv[3:] if a.startswith("--"))
cols = opts.get("cols", "r24,A,B,C").split(",")
shots = sorted({p.stem.rsplit("_", 1)[0] for p in d.glob("*.png")})
if "rooms" in opts:
    shots = opts["rooms"].split(",")
scale = int(opts.get("scale", "1"))
crop = tuple(int(v) for v in opts["crop"].split(",")) if "crop" in opts else (0, 0, 640, 360)
w, h = crop[2] * scale, crop[3] * scale
sheet = Image.new("RGB", (w * len(cols), (h + 12) * len(shots)), (0, 0, 0))
dr = ImageDraw.Draw(sheet)
for r, s in enumerate(shots):
    for c, v in enumerate(cols):
        p = d / f"{s}_{v}.png"
        if not p.exists():
            continue
        im = Image.open(p).convert("RGB").crop((crop[0], crop[1], crop[0] + crop[2], crop[1] + crop[3]))
        im = im.resize((w, h), Image.NEAREST)
        sheet.paste(im, (c * w, r * (h + 12) + 12))
        dr.text((c * w + 4, r * (h + 12)), f"{s} {v}", fill=(255, 255, 255))
sheet.save(out)
print("sheet", out, sheet.size)
