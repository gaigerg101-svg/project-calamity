#!/usr/bin/env python3
"""Run 56 lane P, audit row ROAD-GORGE: the road's far picture (art/arenas/road/far.png, 640 x 440, screen-fixed) ends at y 360 and its last 80 rows
are four flat 20 px bars (an extension by repeated strips). When the camera drops for the bridge (top y 80) those bars show through the gorge
under the deck as straight lines across it (audit rows 5: "a straight line spans the gorge; the gorge floor a flat band"). This continues the
picture's own bottom instead: rows 360-439 = rows 359..280 mirrored (the cliff and the dark pines go on down), darkened with depth by an ordered
dither, every colour snapped to a colour the picture already uses.
  python tools/r56p/road_far_fix.py  -> art/arenas/road/r56p/far_r56p.png"""
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
SRC = os.path.join(ROOT, "art", "arenas", "road", "far.png")
OUT = os.path.join(ROOT, "art", "arenas", "road", "r56p", "far_r56p.png")
Y0 = 360
BAY = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], np.float32) / 16.0


def main() -> int:
    a = np.array(Image.open(SRC).convert("RGBA"))
    h, w = a.shape[:2]
    pal = np.unique(a[:Y0][a[:Y0, :, 3] > 0][:, :3], axis=0).astype(np.int32)
    out = a.copy()
    for y in range(Y0, h):
        src_y = 2 * Y0 - 1 - y
        row = a[src_y, :, :3].astype(np.float32)
        t = (y - Y0) / float(h - Y0)
        k = 1.0 - 0.45 * t - (BAY[y % 4, np.arange(w) % 4] - 0.5) * 0.06
        row = row * k[:, None]
        d = ((row[:, None, :] - pal[None, :, :]) ** 2).sum(axis=-1)
        out[y, :, :3] = pal[np.argmin(d, axis=1)]
        out[y, :, 3] = 255
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    Image.fromarray(out, "RGBA").save(OUT)
    print("R56P road far:", OUT)
    return 0


if __name__ == "__main__":
    sys.exit(main())
