#!/usr/bin/env python3
"""Run 58 lane Y: every band join of the ridge at 1x, a 320 px wide strip each (the lead 13:34), from look_room stills taken with the
join centred on screen.  python tools/r58y/join_strips.py <dir> <tag> <names_comma> <out_png>"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw

d, tag, names, outp = Path(sys.argv[1]), sys.argv[2], sys.argv[3].split(","), Path(sys.argv[4])
strips = []
for i, n in enumerate(names):
    im = Image.open(d / f"{tag}_{i}.png").convert("RGB").crop((160, 0, 480, 360))
    lab = Image.new("RGB", (320, 374), (10, 8, 14))
    lab.paste(im, (0, 14))
    ImageDraw.Draw(lab).text((4, 1), n, fill=(230, 225, 235))
    strips.append(lab)
out = Image.new("RGB", (len(strips) * 324, 374), (10, 8, 14))
for i, s in enumerate(strips):
    out.paste(s, (i * 324, 0))
out.save(outp)
print(outp)
