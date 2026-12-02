#!/usr/bin/env python3
"""parry_fix: Run 07 A session 3. The parry take started from the base idle and its forearm came out as a thick bright-tan band across the chest (bigger and browner than any other clip).

    python -I tools/pixellab/parry_fix.py            # repaints assets/approved/hero_pl/parry_ferrum.png in place (idempotent)

Rule: every tan pixel (b08d57, the bright one) of a drawing that is NOT the face / neck (top 10 rows of the figure), NOT a boot (bottom 7 rows), NOT the hand (within 4 px of the sword grip socket of
that drawing) and NOT in a blob smaller than 4 px (a buckle, a rivet) becomes the sleeve colour (4a4e5c). The satchel (6b4230) is not touched: its pixel count equals the idle key's. Run after assemble.py parry_ferrum + sword_socket.py, before r7_timing.py.
"""
from __future__ import annotations
import json
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent.parent
TAN = [(0xb0, 0x8d, 0x57)]  # only the bright tan; the darker 9c6a42 pixels stay (they leave a thin strap line like the idle key)
SLEEVE, SHADE = (0x4a, 0x4e, 0x5c), (0x23, 0x20, 0x2b)


def main() -> int:
    info = json.loads((ROOT / "data/anim/hero_pl/parry_ferrum.json").read_text(encoding="utf-8"))
    cw, ch = info["cell"]
    p = ROOT / "assets/approved/hero_pl/parry_ferrum.png"
    im = np.array(Image.open(p).convert("RGBA"))
    socks = {s["frame"]: s for s in info["sword"]}
    total = 0
    for i in range(im.shape[1] // cw):
        c = im[:, i * cw:(i + 1) * cw].copy()
        opaque = c[:, :, 3] > 127
        rows = np.where(opaque.any(axis=1))[0]
        top, bot = rows.min(), rows.max()
        tan = np.zeros(opaque.shape, bool)
        for col in TAN:
            tan |= (c[:, :, :3] == np.array(col)).all(axis=2) & opaque
        seen = np.zeros(tan.shape, bool)
        sx, sy = socks[i]["x"], socks[i]["y"]
        changed = []
        for y in range(ch):
            for x in range(cw):
                if not tan[y, x] or seen[y, x]:
                    continue
                comp, stack = [], [(y, x)]
                seen[y, x] = True
                while stack:
                    cy, cx = stack.pop()
                    comp.append((cy, cx))
                    for dy in (-1, 0, 1):
                        for dx in (-1, 0, 1):
                            ny, nx = cy + dy, cx + dx
                            if 0 <= ny < ch and 0 <= nx < cw and tan[ny, nx] and not seen[ny, nx]:
                                seen[ny, nx] = True
                                stack.append((ny, nx))
                if len(comp) < 4:
                    continue
                for cy, cx in comp:
                    if cy < top + 10 or cy > bot - 7 or (cx - sx) ** 2 + (cy - sy) ** 2 <= 16:
                        continue
                    changed.append((cy, cx))
        for cy, cx in changed:
            c[cy, cx, :3] = SLEEVE
        im[:, i * cw:(i + 1) * cw] = c
        total += len(changed)
        print(f"parry_ferrum d{i}: {len(changed)} tan pixels -> sleeve")
    Image.fromarray(im, "RGBA").save(p)
    print("total", total)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
