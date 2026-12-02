#!/usr/bin/env python3
"""Run 18 lane B: a hero strip's cells at 8x with a 4 px grid and the socket marks (eye red, head yellow). python -I tools/r18b/cells_marked.py <clip> [out]"""
import json
import sys
from pathlib import Path
from PIL import Image, ImageDraw
ROOT = Path(__file__).resolve().parents[2]
clip = sys.argv[1]
out = sys.argv[2] if len(sys.argv) > 2 else str(ROOT / "proofs" / "r18" / "b" / f"cells_{clip}.png")
S = 8
im = Image.open(ROOT / "assets" / "approved" / "hero_pl" / f"{clip}.png").convert("RGBA")
meta = json.loads((ROOT / "data" / "anim" / "hero_pl" / f"{clip}.json").read_text())
cw, ch = meta["cell"]
sk = json.loads((ROOT / "data" / "anim" / "hero_pl" / "sockets" / f"{clip}_sockets.json").read_text())
dr = sk["strips"][clip]["drawings"]
n = im.width // cw
sheet = Image.new("RGBA", (n * cw * S, ch * S + 16), (26, 21, 38, 255))
d = ImageDraw.Draw(sheet)
for i in range(n):
    c = im.crop((i * cw, 0, i * cw + cw, ch)).resize((cw * S, ch * S), Image.NEAREST)
    sheet.alpha_composite(c, (i * cw * S, 0))
    for g in range(0, cw, 4):
        d.line([(i * cw * S + g * S, 0), (i * cw * S + g * S, ch * S)], fill=(60, 60, 80, 255) if g % 16 else (110, 110, 140, 255))
        d.line([(i * cw * S, g * S), (i * cw * S + cw * S, g * S)], fill=(60, 60, 80, 255) if g % 16 else (110, 110, 140, 255))
    s = dr[i] if i < len(dr) else {}
    for key, col in (("head", (255, 220, 0, 255)), ("eye", (255, 0, 0, 255))):
        if key in s:
            x, y = s[key]
            d.rectangle([i * cw * S + x * S, y * S, i * cw * S + x * S + S - 1, y * S + S - 1], outline=col, width=2)
    d.text((i * cw * S + 4, ch * S + 2), f"{i} eye={s.get('eye')}", fill=(255, 200, 50, 255))
sheet.save(out)
print(out)
