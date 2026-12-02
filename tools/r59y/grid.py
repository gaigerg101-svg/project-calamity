#!/usr/bin/env python3
"""Run 59 Y: candidates on ONE grid beside the context they were drawn in (1x and 3x), on a pale-wall tone.
  python tools/r59y/grid.py <out_stem> <context.png> <cand1.png> [<cand2.png> ...]
"""
import sys
from PIL import Image, ImageDraw
out, ctx, cands = sys.argv[1], sys.argv[2], sys.argv[3:]
c = Image.open(ctx).convert("RGBA")
W, H = c.size
tiles = []
for p in [None] + cands:
    bg = Image.new("RGBA", (W, H + 10), (171, 160, 150, 255))
    bg.alpha_composite(c, (0, 10))
    if p:
        bg.alpha_composite(Image.open(p).convert("RGBA"), (0, 10))
    ImageDraw.Draw(bg).text((1, -1), "context" if p is None else p.split("/")[-1].split("\\")[-1][:-4], fill=(0, 0, 0))
    tiles.append(bg)
sheet = Image.new("RGBA", ((W + 4) * len(tiles), H + 10), (0, 0, 0, 255))
for i, t in enumerate(tiles):
    sheet.paste(t, ((W + 4) * i, 0))
sheet.save(out + "_1x.png")
sheet.resize((sheet.size[0] * 3, sheet.size[1] * 3), Image.NEAREST).save(out + "_3x.png")
print(out, sheet.size)
