#!/usr/bin/env python3
"""RotSprite in Python (Run 04B, lane C): rotate a pixel-art sprite without breaking its pixels. Offline only; nothing rotates at runtime.

The method (Xenowhirl's RotSprite): scale x8 with the Scale2x / EPX rule applied three times (corners that already agree are joined, so
diagonals stay clean), rotate that big image with NEAREST sampling, then downsample by 8 taking the MOST COMMON colour of each 8 x 8 block
(a block that is mostly empty stays empty). Every output pixel is a colour the sprite already had, so the palette is kept and alpha stays 0 or 255.

  from rotsprite import rotsprite
  out = rotsprite(img, 33.75)        # PIL RGBA image, degrees CLOCKWISE on the screen, about the centre of the image

Self test: python tools/boss_art/rotsprite.py   (rotates a small arrow through 8 angles into proofs/r4b/bosses_worm/rotsprite_selftest.png)
"""
from __future__ import annotations

import math

import numpy as np
from PIL import Image


def _scale2x(a: np.ndarray) -> np.ndarray:
    h, w = a.shape[:2]
    pad = np.pad(a, ((1, 1), (1, 1), (0, 0)), mode="edge")
    p = a
    up = pad[:-2, 1:-1]
    right = pad[1:-1, 2:]
    left = pad[1:-1, :-2]
    down = pad[2:, 1:-1]

    def eq(x: np.ndarray, y: np.ndarray) -> np.ndarray:
        return np.all(x == y, axis=-1)

    o1, o2, o3, o4 = p.copy(), p.copy(), p.copy(), p.copy()
    m1 = eq(left, up) & ~eq(left, down) & ~eq(up, right)
    m2 = eq(up, right) & ~eq(up, left) & ~eq(right, down)
    m3 = eq(down, left) & ~eq(down, right) & ~eq(left, up)
    m4 = eq(right, down) & ~eq(right, up) & ~eq(down, left)
    o1[m1] = up[m1]
    o2[m2] = right[m2]
    o3[m3] = left[m3]
    o4[m4] = down[m4]
    out = np.empty((h * 2, w * 2, 4), dtype=a.dtype)
    out[0::2, 0::2] = o1
    out[0::2, 1::2] = o2
    out[1::2, 0::2] = o3
    out[1::2, 1::2] = o4
    return out


def rotsprite(img: Image.Image, degrees_cw: float) -> Image.Image:
    """Rotate `img` (RGBA, alpha 0 or 255) clockwise on the screen by `degrees_cw` about its centre. Same size out."""
    a = np.array(img.convert("RGBA"))
    a[a[..., 3] == 0] = 0
    h, w = a.shape[:2]
    big = a
    for _ in range(3):
        big = _scale2x(big)
    bh, bw = big.shape[:2]
    th = math.radians(degrees_cw)
    ct, st = math.cos(th), math.sin(th)
    ys, xs = np.mgrid[0:bh, 0:bw]
    dx = xs + 0.5 - bw / 2.0
    dy = ys + 0.5 - bh / 2.0
    sx = dx * ct + dy * st + bw / 2.0  # the inverse rotation (counter-clockwise)
    sy = -dx * st + dy * ct + bh / 2.0
    ix = np.floor(sx).astype(int)
    iy = np.floor(sy).astype(int)
    ok = (ix >= 0) & (ix < bw) & (iy >= 0) & (iy < bh)
    rot = np.zeros_like(big)
    rot[ok] = big[iy[ok], ix[ok]]
    # downsample 8x: the most common colour of each block; mostly-empty blocks stay empty
    keys = (rot[..., 0].astype(np.uint32) << 24) | (rot[..., 1].astype(np.uint32) << 16) | (rot[..., 2].astype(np.uint32) << 8) | rot[..., 3].astype(np.uint32)
    uniq, inv = np.unique(keys, return_inverse=True)
    inv = inv.reshape(bh, bw)
    k = len(uniq)
    blocks = inv.reshape(h, 8, w, 8).transpose(0, 2, 1, 3).reshape(h * w, 64)
    counts = np.zeros((h * w, k), dtype=np.int32)
    np.add.at(counts, (np.repeat(np.arange(h * w), 64), blocks.reshape(-1)), 1)
    empty = np.array([(u & 0xFF) == 0 for u in uniq])
    solid = counts.copy()
    solid[:, empty] = 0
    n_solid = solid.sum(axis=1)
    pick = solid.argmax(axis=1)
    out = np.zeros((h * w, 4), dtype=np.uint8)
    cols = np.stack([(uniq >> 24) & 0xFF, (uniq >> 16) & 0xFF, (uniq >> 8) & 0xFF, uniq & 0xFF], axis=-1).astype(np.uint8)
    keep = n_solid >= 32
    out[keep] = cols[pick[keep]]
    return Image.fromarray(out.reshape(h, w, 4), "RGBA")


def _selftest() -> None:
    from pathlib import Path
    root = Path(__file__).resolve().parent.parent.parent
    base = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    px = base.load()
    for x in range(4, 20):
        px[x, 11] = (184, 165, 138, 255)
        px[x, 12] = (184, 165, 138, 255)
    for i in range(6):
        px[19 - i, 11 - i] = (248, 242, 224, 255)
        px[19 - i, 12 + i] = (248, 242, 224, 255)
    sheet = Image.new("RGBA", (24 * 8, 24), (46, 39, 66, 255))
    for i in range(8):
        sheet.alpha_composite(rotsprite(base, i * 45.0 / 2), (i * 24, 0))
    out = root / "proofs" / "r4b" / "bosses_worm"
    out.mkdir(parents=True, exist_ok=True)
    sheet.resize((sheet.width * 4, sheet.height * 4), Image.NEAREST).save(out / "rotsprite_selftest.png")
    print("wrote", out / "rotsprite_selftest.png")


if __name__ == "__main__":
    _selftest()
