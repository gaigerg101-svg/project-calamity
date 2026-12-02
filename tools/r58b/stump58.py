"""Run 58 lane B (item 1d): the Iron Procession's broken turret STUMP, drawn as its own object (PixelLab create_image_pro 48 x 48, batch 04, the pick
in tools/r57d/src/r58b/stump_pick.png), placed on the ring where Run 57's flat 39 x 6 ring stood (its widest row = the mount ring, on the old ring's
bottom row, centred on it) and baked by Run 57's own overlays57.bake_rows (one row per hull tilt step, RotSprite, alpha 0/255) into
assets/bosses/wasteland/r57/turret_base.png col 1. python tools/r58b/stump58.py"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/r57d"))
import overlays57 as O  # noqa: E402

old = np.array(Image.open(O.B / "09a_turret_broken" / f"cand_{O.TURRET_SEED}.png").convert("RGBA"))
ys, xs = np.where(old[..., 3] > 0)
cx, bottom = (xs.min() + xs.max() + 1) / 2.0, ys.max()  # the old flat ring: centre x, bottom row
pick = np.array(Image.open(ROOT / "tools/r57d/src/r58b/stump_pick.png").convert("RGBA"))
op = pick[..., 3] > 0
widths = op.sum(1)
lower = np.arange(pick.shape[0]) >= pick.shape[0] // 2
ring_row = int(np.argmax(np.where(lower, widths, -1)))  # the widest row in the lower half: the drawn mount ring
rxs = np.where(op[ring_row])[0]
pcx = (rxs.min() + rxs.max() + 1) / 2.0
canvas = np.zeros_like(old)
dx, dy = int(round(cx - pcx)), int(bottom - ring_row)
for y, x in zip(*np.where(op)):
    if 0 <= y + dy < canvas.shape[0] and 0 <= x + dx < canvas.shape[1]:
        canvas[y + dy, x + dx] = pick[y, x]
Image.fromarray(canvas).save(ROOT / "tools/r57d/src/r58b/stump_canvas.png")
ring_c = O.to_canvas(O.ANCH["ring"])
SW = 64
sheet = O.bake_rows(canvas, ring_c, (SW, SW), [None, canvas])
Image.fromarray(sheet).save(O.ASSETS / "turret_base.png")
print("stump placed: shift", dx, dy, "ring row", ring_row, "sheet", sheet.shape)
