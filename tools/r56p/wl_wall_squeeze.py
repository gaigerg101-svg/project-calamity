#!/usr/bin/env python3
"""Run 56 lane P, audit row WL-FORTWALL: the Wasteland mid band (art/arenas/wasteland/r41/mid.png, scroll 0.138) ends in a crenellated fort wall on its
crag (x 2240-2500) that is the band's lightest block (L 118 against the band's 95th percentile 83): the brightest thing behind the fighters in w3-w4.
A copy whose highlights there are squeezed (L above KNEE keeps SLOPE of its rise), hue kept, every colour snapped to one the band already uses.
  python tools/r56p/wl_wall_squeeze.py -> art/arenas/wasteland/r56p/mid_r56p.png"""
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
SRC = os.path.join(ROOT, "art", "arenas", "wasteland", "r41", "mid.png")
OUT = os.path.join(ROOT, "art", "arenas", "wasteland", "r56p", "mid_r56p.png")
KNEE, SLOPE = 84.0, 0.35
REGION = (slice(60, 340), slice(2240, 2500))


def main() -> int:
    a = np.array(Image.open(SRC).convert("RGBA")).astype(np.float32)
    rgb = a[..., :3]
    L = (rgb * np.array([0.299, 0.587, 0.114], np.float32)).sum(-1)
    op = a[..., 3] > 0
    reg = np.zeros(L.shape, bool)
    reg[REGION] = True
    ch = op & reg & (L > KNEE)
    t = KNEE + (L - KNEE) * SLOPE
    k = np.where(L > 0, t / np.maximum(L, 1e-3), 1.0)
    new = np.clip(rgb * k[..., None], 0, 255)
    pal = np.unique(a[op][:, :3].astype(np.int32), axis=0)
    s = new[ch].astype(np.int32)
    d = ((s[:, None, :] - pal[None, :, :]) ** 2).sum(-1)
    out = a.astype(np.uint8)
    out[ch, :3] = pal[np.argmin(d, axis=1)].astype(np.uint8)
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    Image.fromarray(out, "RGBA").save(OUT)
    print(f"R56P wl wall: {int(ch.sum())} px squeezed -> {OUT}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
