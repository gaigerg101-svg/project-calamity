#!/usr/bin/env python3
"""stills_sheet: a 3x contact sheet of an enemy's stills (tools/enemies/enemy_stills.gd), cropped around it, labelled.
    python -I tools/enemies/stills_sheet.py <id> [--w 120 --h 80 --cols 8]
"""
import json, sys
from pathlib import Path
from PIL import Image, ImageDraw
ROOT = Path(__file__).resolve().parents[2]
eid = sys.argv[1]
W = int(sys.argv[sys.argv.index("--w") + 1]) if "--w" in sys.argv else 120
H = int(sys.argv[sys.argv.index("--h") + 1]) if "--h" in sys.argv else 80
COLS = int(sys.argv[sys.argv.index("--cols") + 1]) if "--cols" in sys.argv else 8
d = ROOT / "proofs/r11b/stills"
log = json.loads((d / f"{eid}_log.json").read_text(encoding="utf-8"))
ticks = sorted(int(k) for k in log)
tiles = []
for t in ticks:
    p = d / f"{eid}_{t:03d}.png"
    if not p.exists():
        continue
    im = Image.open(p).convert("RGB")
    # the 2D viewport is HDR / linear: convert to sRGB as tools/r10c_laser_still.gd does
    lut = [round(255 * ((v / 255) * 12.92 if (v / 255) <= 0.0031308 else 1.055 * (v / 255) ** (1 / 2.4) - 0.055)) for v in range(256)]
    im = im.point(lut * 3)
    r = log[str(t)]
    k = im.width // 640
    cx, cy = r["x"] * k, r["y"] * k
    tile = im.crop((int(cx - W / 2 * k), int(cy - (H - 12) * k), int(cx + W / 2 * k), int(cy + 12 * k))).resize((W * 3, H * 3), Image.NEAREST)
    dr = ImageDraw.Draw(tile)
    dr.text((3, 3), f"t{t} {r['state']} {r['clip']}:{r['frame']} {r['tell']}", fill=(255, 255, 255))
    tiles.append(tile)
rows = (len(tiles) + COLS - 1) // COLS
sheet = Image.new("RGB", (COLS * W * 3, rows * H * 3), (0, 0, 0))
for i, t in enumerate(tiles):
    sheet.paste(t, ((i % COLS) * W * 3, (i // COLS) * H * 3))
out = ROOT / f"proofs/r11b/{eid}_ingame_x3.png"
sheet.save(out)
print(out, len(tiles), "tiles")
