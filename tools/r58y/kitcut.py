#!/usr/bin/env python3
"""Run 58 lane Y: cut a PixelLab kit sheet (objects standing on one floor strip, transparent background) into its pieces.

    python tools/r58y/kitcut.py <sheet.png> <out_dir> [--min_w=6]

The floor strip = the rows whose alpha covers >= 90 % of the sheet's width (its top row = the walk line). Every object above it is
split by empty columns (alpha 0 in every row above the floor) and saved as <out_dir>/obj_<i>.png, cropped to its own box, its
bottom row = the floor's top row (so it stands on the walk line). The floor strip is saved as floor.png. Prints each piece's box.
Alpha is forced to 0 or 255 (>= 128 -> 255).
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image


def cut(sheet: Path, out: Path, min_w: int = 6) -> list[tuple[str, tuple[int, int, int, int]]]:
    im = Image.open(sheet).convert("RGBA")
    a = np.array(im)
    a[..., 3] = np.where(a[..., 3] >= 128, 255, 0)
    H, W = a.shape[:2]
    cover = (a[..., 3] > 0).mean(1)
    rows = np.where(cover >= 0.9)[0]
    floor_top = int(rows.min()) if len(rows) else H
    out.mkdir(parents=True, exist_ok=True)
    res: list[tuple[str, tuple[int, int, int, int]]] = []
    if floor_top < H:
        fl = a[floor_top:]
        Image.fromarray(fl).save(out / "floor.png")
        res.append(("floor", (0, floor_top, W, H)))
    above = a[:floor_top, :, 3] > 0
    cols = above.any(0)
    i = 0
    x = 0
    while x < W:
        if not cols[x]:
            x += 1
            continue
        x0 = x
        while x < W and cols[x]:
            x += 1
        if x - x0 < min_w:
            continue
        ys = np.where(above[:, x0:x].any(1))[0]
        y0 = int(ys.min())
        piece = a[y0:floor_top, x0:x]
        Image.fromarray(piece).save(out / f"obj_{i}.png")
        res.append((f"obj_{i}", (x0, y0, x, floor_top)))
        i += 1
    return res


def main() -> int:
    args = [s for s in sys.argv[1:] if not s.startswith("--")]
    opts = dict(s[2:].split("=", 1) for s in sys.argv[1:] if s.startswith("--") and "=" in s)
    for name, box in cut(Path(args[0]), Path(args[1]), int(opts.get("min_w", 6))):
        print(name, box)
    return 0


if __name__ == "__main__":
    sys.exit(main())
