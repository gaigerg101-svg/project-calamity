"""Run 41 lane A: the Falls curtain's straight sides (SNOW_AUDIT F3/F4; Run 40 A named it NOT done). The frozen-waterfall picture in art/arenas/snow/falls/mid_r38.png (832 x 908) is a rectangle
pasted on the basalt wall: its left side stands at x ~100 and its right at x ~735 from y 370 to 670, a ruled vertical edge. Here each side gets a wandering boundary (+-30 px, two scales of noise,
pulled in toward the top and bottom so the patch is a lens) and a 34 px Bayer feather: outside the boundary the pixel is the wall's own, taken from the same row 96 px to the left (right side: 80 px to
the right: the wall is a vertical column pattern, so the joints stay at their heights); every pixel is an existing pixel of the picture (palette safe, alpha untouched).
  python tools/r41a/falls_curtain.py     (idempotent only from the committed picture: git checkout art/arenas/snow/falls/mid_r38.png first)
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
P = ROOT / "art" / "arenas" / "snow" / "falls" / "mid_r38.png"
BAY = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], dtype=np.float32) / 16.0


def smooth(n: int, cell: int, seed: int) -> np.ndarray:
    g = np.random.RandomState(seed).rand(n // cell + 3).astype(np.float32)
    xs = np.arange(n) / float(cell)
    i = xs.astype(int)
    f = xs - i
    f = f * f * (3 - 2 * f)
    return g[i] * (1 - f) + g[i + 1] * f


def main() -> int:
    a = np.array(Image.open(P).convert("RGBA"))
    H, W = a.shape[:2]
    out = a.copy()
    ys = np.arange(H)
    n_l = 0.65 * smooth(H, 37, 11) + 0.35 * smooth(H, 11, 12)
    n_r = 0.65 * smooth(H, 41, 13) + 0.35 * smooth(H, 13, 14)
    y0, y1 = 366, 676
    t = np.clip(np.minimum(ys - y0, y1 - ys) / 70.0, 0.0, 1.0)  # 0 at the ends, 1 in the middle: the patch is a lens
    pull = (1.0 - t) ** 1.5 * 70.0
    BL = 118.0 + 60.0 * (n_l - 0.5) + pull
    BR = 716.0 - 60.0 * (n_r - 0.5) - pull
    F = 34.0
    changed = 0
    for y in range(y0 - 4, y1 + 4):
        if not (0 <= y < H):
            continue
        for x in range(84, 160):
            d = x - BL[y]
            if d >= F:
                break
            src = a[y, x - 96] if x - 96 >= 0 else a[y, x]
            keep_curtain = d > 0 and (d / F) > (BAY[y % 4, x % 4] * 0.8 + 0.1)
            if not keep_curtain and (a[y, x] != src).any():
                out[y, x] = src
                changed += 1
        for x in range(W - 1, 640, -1):
            d = BR[y] - x
            if d >= F:
                break
            src = a[y, x + 80] if x + 80 < W else a[y, x]
            keep_curtain = d > 0 and (d / F) > (BAY[y % 4, x % 4] * 0.8 + 0.1)
            if not keep_curtain and (a[y, x] != src).any():
                out[y, x] = src
                changed += 1
    Image.fromarray(out).save(P, optimize=True)
    print("falls curtain: %d px replaced" % changed)
    return 0


if __name__ == "__main__":
    sys.exit(main())
