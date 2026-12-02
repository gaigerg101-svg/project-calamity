#!/usr/bin/env python3
"""Run 56 lane P, audit row ROAD-PROPS: the road's play picture (art/arenas/road/play_r29.png) stands its props in one row at even gaps (the notice
board, the barrow, the log stack, ~100 px apart) and draws the SAME twisted rot tree twice (x 300 and x 1050). A copy that:
  - moves the barrow beside the log stack (one woodpile, one reason to be there) and leaves the board alone by the path;
  - mirrors the second rot tree (the same drawing no longer reads as a stamp).
Only pixels above the grass line move (y < GRASS); the ground is untouched. -> art/arenas/road/r56p/play_r56p.png
  python tools/r56p/road_props_fix.py"""
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
SRC = os.path.join(ROOT, "art", "arenas", "road", "play_r29.png")
OUT = os.path.join(ROOT, "art", "arenas", "road", "r56p", "play_r56p.png")
GRASS = 314  # the first row of the walk line's grass (world y)


def column_run(op: np.ndarray, x0: int, x1: int):
    cols = op[:GRASS, x0:x1].any(axis=0)
    xs = np.nonzero(cols)[0]
    return x0 + int(xs.min()), x0 + int(xs.max()) + 1


def main() -> int:
    a = np.array(Image.open(SRC).convert("RGBA"))
    op = a[..., 3] > 0
    out = a.copy()
    # the barrow: its own columns between the board and the logs
    bx0, bx1 = column_run(op, 860, 930)
    lx0, lx1 = column_run(op, 960, 1030)
    piece = a[:GRASS, bx0:bx1].copy()
    pm = piece[..., 3] > 0
    out[:GRASS, bx0:bx1][pm] = 0  # lift it off (above the grass only)
    nx = lx0 - (bx1 - bx0) + 3  # leaning on the log stack's left end
    dst = out[:GRASS, nx:nx + (bx1 - bx0)]
    dst[pm] = piece[pm]
    # the second rot tree: mirrored in place (above the grass)
    tx0, tx1 = column_run(op, 1040, 1170)
    tree = out[:GRASS, tx0:tx1].copy()
    out[:GRASS, tx0:tx1] = tree[:, ::-1]
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    Image.fromarray(out, "RGBA").save(OUT)
    print(f"R56P road props: barrow {bx0}-{bx1} -> {nx}; logs {lx0}-{lx1}; tree {tx0}-{tx1} mirrored -> {OUT}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
