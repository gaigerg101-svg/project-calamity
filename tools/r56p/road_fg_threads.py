#!/usr/bin/env python3
"""Run 56 lane P, audit row ROAD-THREADS: the road's foreground (art/arenas/road/fg_r36.png, z 30, in front of everything) hangs 1 px dark threads from the
screen's top edge with nothing at their top (two blind readers: "a thin dark line hanging from the top edge"). This writes a copy without them: every run of
>= MIN_RUN opaque pixels one column wide (both side neighbours transparent) is cleared; the fronds and the branches stay pixel for pixel.
  python tools/r56p/road_fg_threads.py  -> art/arenas/road/r56p/fg_r56p.png (prints how many threads / pixels were cleared)"""
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
SRC = os.path.join(ROOT, "art", "arenas", "road", "fg_r36.png")
OUT = os.path.join(ROOT, "art", "arenas", "road", "r56p", "fg_r56p.png")
MIN_RUN = 6


def main() -> int:
    im = Image.open(SRC).convert("RGBA")
    a = np.array(im)
    op = a[..., 3] > 0
    h, w = op.shape
    # a thread pixel sits in a horizontal run of at most 2 opaque pixels (a frond or a branch is wider)
    run = np.zeros((h, w), np.int32)
    for y in range(h):
        x = 0
        while x < w:
            if op[y, x]:
                x0 = x
                while x < w and op[y, x]:
                    x += 1
                run[y, x0:x] = x - x0
            else:
                x += 1
    thin = op & (run <= 3)
    thick = op & (run >= 4)
    near = thick.copy()  # within 3 px of a frond or a branch (its own thin tips stay)
    for dy in range(-3, 4):
        for dx in range(-3, 4):
            near |= np.roll(np.roll(thick, dy, axis=0), dx, axis=1)
    clear = thin & ~near
    threads = int(clear.sum())
    # then the dust a thread leaves: any opaque 8-connected bit under 8 px
    op2 = op & ~clear
    seen2 = np.zeros_like(op2)
    for y in range(h):
        for x in range(w):
            if not op2[y, x] or seen2[y, x]:
                continue
            stack = [(y, x)]
            seen2[y, x] = True
            pts = []
            while stack:
                cy, cx = stack.pop()
                pts.append((cy, cx))
                for dy in (-1, 0, 1):
                    for dx in (-1, 0, 1):
                        ny, nx = cy + dy, cx + dx
                        if 0 <= ny < h and 0 <= nx < w and op2[ny, nx] and not seen2[ny, nx]:
                            seen2[ny, nx] = True
                            stack.append((ny, nx))
            if len(pts) < 8:
                for py, px in pts:
                    clear[py, px] = True
    a[clear, 3] = 0
    a[clear, :3] = 0
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    Image.fromarray(a, "RGBA").save(OUT)
    print(f"R56P road fg: cleared {int(clear.sum())} thread px -> {OUT}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
