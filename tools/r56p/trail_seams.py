#!/usr/bin/env python3
"""Run 56 lane P, audit rows 6 + 8 (the 'panel seams'): in the Snow trail's play pictures each bark column's footprint runs down through the cliff's
banded fill between two dark vertical lines 1-3 px wide (e.g. trail_r38_5 at local x 61-63 and 288-290, rows ~600-760: value 25 between strata
of 34-70 that are the SAME on both sides). This erases every such line: a vertical run (>= MIN_RUN rows) of 1-3 px whose pixels are darker by
>= DELTA than the pixels just left and right of it, where those two sides match (|L| < SIDE), gets the left side's pixel row by row (the strata
are horizontal, so the fill continues). Nothing else changes.
  python tools/r56p/trail_seams.py  -> art/arenas/snow/trail/r56p/trail_r38_N.png for each picture it changed (prints them)"""
import glob
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
SRC = os.path.join(ROOT, "art", "arenas", "snow", "trail", "play")
OUT = os.path.join(ROOT, "art", "arenas", "snow", "trail", "r56p")
MIN_RUN, DELTA, SIDE = 30, 10.0, 15.0


def fix(a: np.ndarray):
    """A seam column: inside the opaque fill, for at least FRAC of a long vertical stretch, its pixel is darker than the pixels 1-3 px to its
    left and right (which match each other). Each such column's dark pixels in that stretch take the nearest left pixel outside the seam."""
    rgb = a[..., :3].astype(np.float32)
    L = (rgb * np.array([0.299, 0.587, 0.114], np.float32)).sum(-1)
    op = a[..., 3] > 0
    h, w = L.shape
    hit = np.zeros((h, w), bool)
    for x in range(4, w - 4):
        for width in (1, 2, 3):
            if x + width + 3 > w:
                continue
            left = L[:, x - 1]
            right = L[:, x + width]
            band = L[:, x:x + width].max(axis=1)
            dark = op[:, x - 1] & op[:, x + width] & (band + 4.0 <= np.minimum(left, right)) & (np.abs(left - right) < 20.0)
            # a long stretch: a window of 60 rows with >= 70 % dark rows
            c = np.convolve(dark.astype(np.float32), np.ones(60, np.float32), "same")
            stretch = c >= 42.0
            if not stretch.any():
                continue
            ys = np.nonzero(stretch)[0]
            y0, y1 = max(0, ys.min() - 30), min(h, ys.max() + 30)
            col_dark = np.zeros(h, bool)
            col_dark[y0:y1] = (band[y0:y1] + 4.0 <= np.minimum(left[y0:y1], right[y0:y1]))
            hit[col_dark, x:x + width] = True
            break
    out = a.copy()
    ys, xs = np.nonzero(hit)
    for y, x in zip(ys, xs):
        lx = x - 1
        while lx > 0 and hit[y, lx]:
            lx -= 1
        out[y, x] = a[y, lx]
    return out, int(hit.sum())


def main() -> int:
    os.makedirs(OUT, exist_ok=True)
    changed = []
    for f in sorted(glob.glob(os.path.join(SRC, "trail_r38_*.png"))):
        a = np.array(Image.open(f).convert("RGBA"))
        out, n = fix(a)
        if n:
            Image.fromarray(out, "RGBA").save(os.path.join(OUT, os.path.basename(f)))
            changed.append((os.path.basename(f), n))
    for name, n in changed:
        print(f"R56P trail seams: {name} {n} px")
    return 0


if __name__ == "__main__":
    sys.exit(main())
