"""Run 23 lane A: the audit's best-overlay shift (tools/r22/a_moves_pops.py best_shift) between two hero drawings, on their cells
aligned at the clip anchor (feet). Prints the shift for each pair given as clip:index.
  python tools/r23/a_pairshift.py jump_fall:0 land_hard:0 [clip:i clip:i ...]   (pairs: 1-2, 3-4, ...)
  a file path (png, a single cell, anchor = bottom-centre - (0,5)) may stand in for clip:index.
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]


def mask(spec):
    if ":" in spec and not Path(spec).exists():
        c, i = spec.split(":")
        j = json.load(open(ROOT / "data/anim/hero_pl" / f"{c}.json"))
        cw, ch = j["cell"]
        ax, ay = j["anchor"]
        im = np.array(Image.open(ROOT / "assets/approved/hero_pl" / f"{c}.png").convert("RGBA"))
        cell = im[:ch, int(i) * cw:(int(i) + 1) * cw]
    else:
        cell = np.array(Image.open(spec).convert("RGBA"))
        ch, cw = cell.shape[:2]
        ax, ay = cw // 2, ch - 5
    g = np.zeros((128, 128), np.float32)
    ys, xs = np.nonzero(cell[..., 3] > 127)
    for y, x in zip(ys, xs):
        X, Y = x - ax + 64, y - ay + 100
        if 0 <= X < 128 and 0 <= Y < 128:
            g[Y, X] = 1
    return g


def shift(a, b, R=14):
    c = np.fft.irfft2(np.fft.rfft2(a) * np.conj(np.fft.rfft2(b)), s=(128, 128))
    best, bs = -1e9, (0, 0)
    for dy in range(-R, R + 1):
        for dx in range(-R, R + 1):
            v = c[dy % 128, dx % 128] - 0.02 * (abs(dx) + abs(dy))
            if v > best:
                best, bs = v, (dx, dy)
    return -bs[0], -bs[1]


def box(g):
    ys, xs = np.nonzero(g)
    return (xs.min() - 64, ys.min() - 100, xs.max() - 64, ys.max() - 100)


if __name__ == "__main__":
    a = sys.argv[1:]
    for k in range(0, len(a) - 1, 2):
        ma, mb = mask(a[k]), mask(a[k + 1])
        s = shift(ma, mb)
        print("%-28s -> %-28s shift %s size %d   box %s -> %s" % (a[k], a[k + 1], s, max(abs(s[0]), abs(s[1])), box(ma), box(mb)))
