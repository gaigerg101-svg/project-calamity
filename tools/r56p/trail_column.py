#!/usr/bin/env python3
"""Run 56 lane P, audit rows 6 + 8 (TRAIL-COLUMN): the Snow trail's big bark column (art/arenas/snow/trail/play/trail_r38_5.png, local x 62-290) ends in
a dither strip and its footprint runs down to the picture's bottom as a flat slab between two 1 px lines (the 'panel seams' at world x 3262).
A copy with the PixelLab inpaint (P15, IN the picture: the roots spreading into the cliff, the strata continuing) pasted at the crop, its left and
right 10 columns feathered by an ordered dither into the untouched picture, the original alpha kept (no hole, no new edge), every colour snapped to
one the picture already uses.  python tools/r56p/trail_column.py -> art/arenas/snow/trail/r56p/trail_r38_5.png"""
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
SRC = os.path.join(ROOT, "art", "arenas", "snow", "trail", "play", "trail_r38_5.png")
INP = os.path.join(ROOT, "tools", "r56p", "src", "p15", "p15_column.png")
OUT = os.path.join(ROOT, "art", "arenas", "snow", "trail", "r56p", "trail_r38_5.png")
CX, CY, MY = 40, 520, 58
FEATHER = 10
BAY = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], np.float32) / 16.0


def main() -> int:
    base = np.array(Image.open(SRC).convert("RGBA"))
    inp = np.array(Image.open(INP).convert("RGBA"))
    h, w = inp.shape[:2]
    pal = np.unique(base[base[..., 3] > 0][:, :3], axis=0).astype(np.int32)
    out = base.copy()
    for y in range(MY, h):
        wy = CY + y
        row = inp[y, :, :3].astype(np.int32)
        d = ((row[:, None, :] - pal[None, :, :]) ** 2).sum(axis=-1)
        snapped = pal[np.argmin(d, axis=1)]
        xs = np.arange(w)
        edge = np.minimum(xs, w - 1 - xs).astype(np.float32)
        wgt = np.clip((edge + 1) / FEATHER, 0, 1) * min(1.0, (y - MY + 1) / 6.0)
        take = BAY[wy % 4, (CX + xs) % 4] < wgt
        keep_alpha = base[wy, CX:CX + w, 3] > 0
        cur = out[wy, CX:CX + w, :3]
        out[wy, CX:CX + w, :3] = np.where((take & keep_alpha)[:, None], snapped, cur)
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    Image.fromarray(out, "RGBA").save(OUT)
    print("R56P trail column ->", OUT)
    return 0


if __name__ == "__main__":
    sys.exit(main())
