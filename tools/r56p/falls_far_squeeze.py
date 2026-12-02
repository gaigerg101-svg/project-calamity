#!/usr/bin/env python3
"""Run 56 lane P, audit row FALLS-PEAKS (Run 55 NEXT 9): the Frozen Falls' far band (art/arenas/snow/falls/far.png, scroll 0.12) carries the
lightest pixels behind the play layer (its snow peaks, luminance up to 165 while the mid's 95th percentile is 87). A copy whose highlights are
squeezed (L above KNEE keeps only SLOPE of its rise; hue kept, every colour snapped to one the picture already uses): far bands cooler and paler
is the rule, never the brightest thing behind the fighters.  python tools/r56p/falls_far_squeeze.py -> art/arenas/snow/falls/r56p/far_r56p.png"""
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
SRC = os.path.join(ROOT, "art", "arenas", "snow", "falls", "far.png")
OUT = os.path.join(ROOT, "art", "arenas", "snow", "falls", "r56p", "far_r56p.png")
KNEE, SLOPE = 88.0, 0.4


def main() -> int:
    a = np.array(Image.open(SRC).convert("RGBA")).astype(np.float32)
    rgb = a[..., :3]
    L = (rgb * np.array([0.299, 0.587, 0.114], np.float32)).sum(axis=-1)
    target = np.where(L > KNEE, KNEE + (L - KNEE) * SLOPE, L)
    k = np.where(L > 0, target / np.maximum(L, 1e-3), 1.0)
    new = np.clip(rgb * k[..., None], 0, 255)
    op = a[..., 3] > 0
    pal = np.unique(a[op][:, :3].astype(np.int32), axis=0)
    changed = op & (L > KNEE)
    src = new[changed].astype(np.int32)
    d = ((src[:, None, :] - pal[None, :, :]) ** 2).sum(axis=-1)
    out = a.astype(np.uint8)
    out[changed, :3] = pal[np.argmin(d, axis=1)].astype(np.uint8)
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    Image.fromarray(out, "RGBA").save(OUT)
    Lo = (out[..., :3].astype(np.float32) * np.array([0.299, 0.587, 0.114], np.float32)).sum(axis=-1)
    print(f"R56P falls far: {int(changed.sum())} px squeezed; max L {L[op].max():.0f} -> {Lo[op].max():.0f} -> {OUT}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
