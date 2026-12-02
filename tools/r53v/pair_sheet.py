#!/usr/bin/env python3
"""Run 53 lane V: side-by-side sheets of band-probe stills. python tools/r53v/pair_sheet.py <dir> <out.png> <name> [<name> ...]
Each <name> is a still stem without the tag, e.g. 200_320_full; the row is off_<name> | on_<name> at 1x, labelled."""
import sys
from pathlib import Path
from PIL import Image, ImageDraw

d = Path(sys.argv[1]); out = sys.argv[2]; names = sys.argv[3:]
tags = ["off", "on"]
W = Image.new("RGB", (640 * len(tags), 360 * len(names)), (0, 0, 0))
dr = ImageDraw.Draw(W)
for r, n in enumerate(names):
    for c, t in enumerate(tags):
        p = d / f"{t}_{n}.png"
        if p.exists():
            W.paste(Image.open(p).convert("RGB"), (c * 640, r * 360))
        dr.text((c * 640 + 4, r * 360 + 348), f"{t}_{n}", fill=(255, 255, 0))
W.save(out)
print(out, W.size)
