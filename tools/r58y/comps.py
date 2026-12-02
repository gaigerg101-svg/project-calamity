#!/usr/bin/env python3
"""Run 58 lane Y: connected pieces (8-connected opaque pixels) of a PixelLab sheet above a floor line: prints each box.

    python tools/r58y/comps.py <sheet.png> [--floor=<y>] [--min=40]
"""
from __future__ import annotations

import sys
from collections import deque

import numpy as np
from PIL import Image


def comps(path: str, floor: int | None = None, min_px: int = 40) -> list[tuple[int, int, int, int, int]]:
    a = np.array(Image.open(path).convert("RGBA"))[..., 3] > 127
    if floor is not None:
        a[floor:] = False
    H, W = a.shape
    seen = np.zeros_like(a)
    out = []
    for y in range(H):
        for x in range(W):
            if a[y, x] and not seen[y, x]:
                q = deque([(y, x)])
                seen[y, x] = True
                ys, xs = [], []
                while q:
                    cy, cx = q.popleft()
                    ys.append(cy); xs.append(cx)
                    for dy in (-1, 0, 1):
                        for dx in (-1, 0, 1):
                            ny, nx = cy + dy, cx + dx
                            if 0 <= ny < H and 0 <= nx < W and a[ny, nx] and not seen[ny, nx]:
                                seen[ny, nx] = True
                                q.append((ny, nx))
                if len(ys) >= min_px:
                    out.append((min(xs), min(ys), max(xs) + 1, max(ys) + 1, len(ys)))
    return sorted(out)


if __name__ == "__main__":
    args = [s for s in sys.argv[1:] if not s.startswith("--")]
    opts = dict(s[2:].split("=", 1) for s in sys.argv[1:] if s.startswith("--") and "=" in s)
    for c in comps(args[0], int(opts["floor"]) if "floor" in opts else None, int(opts.get("min", 40))):
        print(c)
