#!/usr/bin/env python3
"""compare_sheet: an approved strip (row 1) over chosen frames of takes (row 2), 3x, to decide whether a take beats the clip in the game.

    python -I tools/pixellab/compare_sheet.py out.png <approved clip> take:idx,idx,... [take:idx,...]
"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent.parent
out, clip = sys.argv[1], sys.argv[2]
k = 3
strip = Image.open(ROOT / "assets/approved/hero_pl" / f"{clip}.png").convert("RGBA")
cw = 64 if strip.height == 64 else (128 if strip.height == 96 else strip.height)
rows = [(clip, [strip.crop((i * cw, 0, (i + 1) * cw, strip.height)) for i in range(strip.width // cw)])]
for spec in sys.argv[3:]:
    name, idx = spec.split(":")
    fr = [Image.open(ROOT / "assets/wip/hero_pixellab/takes" / name / "raw" / f"f{int(i):02d}.png").convert("RGBA") for i in idx.split(",")]
    rows.append((f"{name} {idx}", fr))
W = max(sum(f.width for f in fr) for _, fr in rows) * k
H = sum(max(f.height for f in fr) * k + 12 for _, fr in rows)
sh = Image.new("RGBA", (W, H), (70, 66, 90, 255))
d = ImageDraw.Draw(sh)
y = 0
for lab, fr in rows:
    d.text((2, y), lab, fill=(255, 235, 120))
    x = 0
    for f in fr:
        sh.alpha_composite(f.resize((f.width * k, f.height * k), Image.NEAREST), (x, y + 10))
        x += f.width * k
    y += max(f.height for f in fr) * k + 12
sh.convert("RGB").save(out)
print(out, sh.size)
