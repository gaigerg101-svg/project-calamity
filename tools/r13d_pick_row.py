#!/usr/bin/env python3
"""Run 13 lane D: the glow pick row: the same frame in each candidate at 3x, labelled, into proofs/r13/d/glow_pick.png and proofs/fx_pick/rows/r13d_glow.png."""
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
D = ROOT / "proofs/r13/d"
CELLS = [("c0", "A built-in glow, tight levels"), ("c1", "B true glow, smooth"), ("c2", "C true glow, flat bands"), ("c3", "D true glow, ordered dither")]
X, Y, W, H, S = 170, 200, 240, 140, 3
sheet = Image.new("RGB", (W * S * 2 + 12, (H * S + 22) * 2), (40, 40, 44))
draw = ImageDraw.Draw(sheet)
for i, (tag, label) in enumerate(CELLS):
    im = Image.open(D / f"{tag}_row_on.png").convert("RGB").crop((X, Y, X + W, Y + H)).resize((W * S, H * S), Image.NEAREST)
    ox, oy = (i % 2) * (W * S + 12), (i // 2) * (H * S + 22)
    draw.text((ox + 4, oy + 4), label, fill=(240, 240, 240))
    sheet.paste(im, (ox, oy + 20))
sheet.save(D / "glow_pick.png")
sheet.save(ROOT / "proofs/fx_pick/rows/r13d_glow.png")
