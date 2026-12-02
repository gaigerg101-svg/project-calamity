#!/usr/bin/env python3
"""Run 10 C1: the bow laser pick sheet (rule 5). Reads proofs/r10/c/laser_<a|b|c>.png (tools/r10c_laser_still.tscn, in-game captures at
640x360) and writes proofs/r10/c/laser_pick.png: each candidate cropped round the hero and the first two dummies, at 3x (nearest), labelled."""
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
D = ROOT / "proofs" / "r10" / "c"
NAMES = {"a": "A  LANCE  (arcane-beam body: white core, teal bands, pulses)",
         "b": "B  HELIX  (arcane-beam strands: thin core, two strands crossing)",
         "c": "C  RAIL   (tractor-beam rings: hard core, ribs racing out)"}
crops = []
for k in "abc":
    im = Image.open(D / f"laser_{k}.png").convert("RGB").crop((40, 230, 440, 330))
    crops.append((k, im.resize((im.width * 3, im.height * 3), Image.NEAREST)))
w, h = crops[0][1].size
sheet = Image.new("RGB", (w, (h + 24) * 3), (12, 10, 18))
dr = ImageDraw.Draw(sheet)
for i, (k, im) in enumerate(crops):
    y = i * (h + 24)
    dr.text((8, y + 6), NAMES[k] + "  (game pixels x3)", fill=(248, 242, 224))
    sheet.paste(im, (0, y + 24))
sheet.save(D / "laser_pick.png")
print("wrote", D / "laser_pick.png", sheet.size)
