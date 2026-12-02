#!/usr/bin/env python3
"""Run 56 lane P, audit row 5 (the rest of ROAD-GORGE): the road's play picture (art/arenas/road/r56p/play_r56p.png, after road_props_fix.py) fills the
gorge under the bridge with three flat colour bands of mist. A PixelLab inpaint IN the picture with a mask of exactly those band colours (P16)
replaces them; only masked pixels change, every colour snapped to one the region already uses (outside the old bands), alpha kept.
  python tools/r56p/road_play_mist.py  (run after road_props_fix.py) -> art/arenas/road/r56p/play_r56p.png"""
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = os.path.join(ROOT, "art", "arenas", "road", "r56p", "play_r56p.png")
INP = os.path.join(ROOT, "tools", "r56p", "src", "p16", "p16_mist.png")
CX, CY = 1188, 248
KEYS = [(0x2c, 0x32, 0x4e), (0x38, 0x3e, 0x5c), (0x46, 0x4c, 0x6a), (0x30, 0x36, 0x54)]


def main() -> int:
    base = np.array(Image.open(OUT).convert("RGBA"))
    inp = np.array(Image.open(INP).convert("RGBA"))
    h, w = inp.shape[:2]
    reg = base[CY:CY + h, CX:CX + w]
    m = np.zeros((h, w), bool)
    for k in KEYS:
        m |= (reg[..., 0] == k[0]) & (reg[..., 1] == k[1]) & (reg[..., 2] == k[2]) & (reg[..., 3] > 0)
    m2 = m.copy()
    m2[1:] |= m[:-1]
    m2[:-1] |= m[1:]
    m2[:, 1:] |= m[:, :-1]
    m2[:, :-1] |= m[:, 1:]
    m2 &= reg[..., 3] > 0
    pal = np.unique(reg[(reg[..., 3] > 0) & ~m2][:, :3], axis=0).astype(np.int32)  # the colours around the mist (the region's own)
    src = inp[..., :3][m2].astype(np.int32)
    d = ((src[:, None, :] - pal[None, :, :]) ** 2).sum(axis=-1)
    reg[..., :3][m2] = pal[np.argmin(d, axis=1)].astype(np.uint8)
    base[CY:CY + h, CX:CX + w] = reg
    Image.fromarray(base, "RGBA").save(OUT)
    print(f"R56P road play mist: {int(m2.sum())} px -> {OUT}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
