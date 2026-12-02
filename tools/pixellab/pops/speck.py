#!/usr/bin/env python3
"""speck: removes PixelLab noise specks from hero strips (Run 10 lane A, lead's b1 note: "scattered single orange / tan pixels inside the body
on jump_rise, apex and jump_fall read as dirt").

    python -I tools/pixellab/pops/speck.py [--write] strip.png [strip.png ...]

A speck = a cluster of at most MAX_PX warm pixels (leather 3b221f / 6b4230 / 9c6a42, gold b08d57) whose every 8-neighbour outside the cluster
is a cloth colour (night / dusk / slate). It becomes the most common cloth colour around it. The satchel, the strap, the boots, the hands and
the face touch other warm pixels or the outline, so they stay. Alpha never changes. Without --write it only counts.
"""
from __future__ import annotations

import sys
from collections import Counter
from pathlib import Path

import numpy as np
from PIL import Image

WARM = {(0x3B, 0x22, 0x1F), (0x6B, 0x42, 0x30), (0x9C, 0x6A, 0x42), (0xB0, 0x8D, 0x57)}
CLOTH = {(0x23, 0x20, 0x2B), (0x2E, 0x27, 0x42), (0x4A, 0x4E, 0x5C)}
MAX_PX = 5
HEAD_ROWS = 13  # the face (skin = leather / gold colours inside the hair) is never touched: the top rows of each drawing's body


def clean(a: np.ndarray, cell_w: int = 0) -> tuple[np.ndarray, int]:
    h, w = a.shape[:2]
    cell_h = h
    cw = cell_w or h  # strips are square cells unless told

    def top_of(cy: int, cx: int) -> int:  # the top opaque row of the drawing (cell) that holds this pixel
        c0 = (cx // cw) * cw
        rows = np.nonzero(a[:, c0:c0 + cw, 3].max(axis=1) > 127)[0]
        return int(rows[0]) if len(rows) else 0

    op = a[..., 3] > 127
    col = [[tuple(int(v) for v in a[y, x, :3]) if op[y, x] else None for x in range(w)] for y in range(h)]
    warm = np.array([[c in WARM for c in row] for row in col])
    seen = np.zeros((h, w), bool)
    out = a.copy()
    n = 0
    ys_op = np.nonzero(op.any(axis=1))[0]
    for y in range(h):
        for x in range(w):
            if not warm[y, x] or seen[y, x]:
                continue
            stack, comp = [(y, x)], []
            seen[y, x] = True
            while stack:
                cy, cx = stack.pop()
                comp.append((cy, cx))
                for dy in (-1, 0, 1):
                    for dx in (-1, 0, 1):
                        ny, nx = cy + dy, cx + dx
                        if 0 <= ny < h and 0 <= nx < w and warm[ny, nx] and not seen[ny, nx]:
                            seen[ny, nx] = True
                            stack.append((ny, nx))
            if len(comp) > MAX_PX:
                continue
            if cell_h and any(cy - top_of(cy, cx) < HEAD_ROWS for cy, cx in comp):
                continue
            cs = set(comp)
            ring = Counter()
            ok = True
            for cy, cx in comp:
                for dy in (-1, 0, 1):
                    for dx in (-1, 0, 1):
                        ny, nx = cy + dy, cx + dx
                        if (ny, nx) in cs:
                            continue
                        if not (0 <= ny < h and 0 <= nx < w) or col[ny][nx] not in CLOTH:
                            ok = False
                            break
                        ring[col[ny][nx]] += 1
                    if not ok:
                        break
                if not ok:
                    break
            if not ok:
                continue
            fill = ring.most_common(1)[0][0]
            for cy, cx in comp:
                out[cy, cx, :3] = fill
                n += 1
    return out, n


def main() -> int:
    write = "--write" in sys.argv
    total = 0
    for p in [Path(a) for a in sys.argv[1:] if not a.startswith("--")]:
        a = np.array(Image.open(p).convert("RGBA"))
        b, n = clean(a)
        total += n
        print(f"{p.name}: {n} speck px")
        if write and n:
            Image.fromarray(b).save(p)
    print("total", total)
    return 0


if __name__ == "__main__":
    sys.exit(main())
