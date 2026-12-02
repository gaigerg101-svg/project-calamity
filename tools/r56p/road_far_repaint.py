#!/usr/bin/env python3
"""Run 56 lane P, audit row 1 (ROAD-STYLE, the readers: "the art style changes here"): the road's far picture repainted in the style of our kept yard far
art (P17: create_image_pro 632x424, lane B's ONE style image), extended to the picture's 640x440 by mirroring its last 8 columns and its last 16 rows
(a far picture: the seam is a reflection), alpha 255.  python tools/r56p/road_far_repaint.py -> art/arenas/road/r56p/far_r56p_v2.png"""
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
SRC = os.path.join(ROOT, "tools", "r56p", "src", "p17", "p17_far.png")
OUT = os.path.join(ROOT, "art", "arenas", "road", "r56p", "far_r56p_v2.png")
W, H = 640, 440


def main() -> int:
    a = np.array(Image.open(SRC).convert("RGBA"))
    h, w = a.shape[:2]
    out = np.zeros((H, W, 4), np.uint8)
    out[:h, :w] = a
    for x in range(w, W):
        out[:h, x] = a[:, 2 * w - 1 - x]
    for y in range(h, H):
        out[y] = out[2 * h - 1 - y]
    out[..., 3] = 255
    # far bands cooler and paler, never the brightest thing on screen (MILLYARD_STYLE: far snow at most #b3a2c4, L ~170): the snow peaks'
    # highlights squeezed (L above KNEE keeps SLOPE of its rise), every colour snapped to one the picture already uses
    KNEE, SLOPE = 160.0, 0.3
    rgb = out[..., :3].astype(np.float32)
    L = (rgb * np.array([0.299, 0.587, 0.114], np.float32)).sum(-1)
    ch = L > KNEE
    if ch.any():
        t = KNEE + (L - KNEE) * SLOPE
        new = np.clip(rgb * (t / np.maximum(L, 1e-3))[..., None], 0, 255)
        pal = np.unique(out[~ch][:, :3].astype(np.int32), axis=0)
        src = new[ch].astype(np.int32)
        d = ((src[:, None, :] - pal[None, :, :]) ** 2).sum(-1)
        out[ch, :3] = pal[np.argmin(d, axis=1)].astype(np.uint8)
    print(f"R56P road far repaint: {int(ch.sum())} px squeezed, max L {L.max():.0f}")
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    Image.fromarray(out, "RGBA").save(OUT)
    print("R56P road far repaint ->", OUT)
    return 0


if __name__ == "__main__":
    sys.exit(main())
