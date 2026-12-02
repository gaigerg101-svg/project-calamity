#!/usr/bin/env python3
"""Run 16 lane C: which suspect draws the round disc on Desire (the critic's Build 1 finding).

tools/r16/c_shots.tscn --shot=disc writes the same still with one suspect off at a time. This compares each with the base still inside a ring
40..90 px round a centre (Desire's head on screen) and prints how much light left the ring: the suspect whose still loses the most is the one.

    python tools/r16/c_disc.py <dir with disc_*.png> [cx cy]
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image


def ring_sum(im: Image.Image, cx: int, cy: int, r0: int, r1: int) -> float:
    px = im.load()
    total = 0
    n = 0
    for y in range(max(0, cy - r1), min(im.height, cy + r1 + 1)):
        for x in range(max(0, cx - r1), min(im.width, cx + r1 + 1)):
            d2 = (x - cx) ** 2 + (y - cy) ** 2
            if r0 * r0 <= d2 <= r1 * r1:
                total += sum(px[x, y][:3])
                n += 1
    return total / max(n, 1)


def main() -> int:
    d = Path(sys.argv[1])
    base = Image.open(d / "disc_0_base.png").convert("RGB")
    if len(sys.argv) > 2 and sys.argv[2] == "auto":
        # the centre is where Desire is: the middle of the pixels that change a lot when it is hidden (above the floor row, argv[4])
        fy = int(sys.argv[4]) if len(sys.argv) > 4 else 300
        a0 = base.load()
        g0 = Image.open(d / "disc_6_no_desire.png").convert("RGB").load()
        xs = [(x, y) for y in range(40, fy) for x in range(base.width) if sum(abs(a0[x, y][i] - g0[x, y][i]) for i in range(3)) > 120]
        sys.argv[2] = str(sum(p[0] for p in xs) // max(len(xs), 1))
        sys.argv[3] = str(sum(p[1] for p in xs) // max(len(xs), 1))
        print(f"Desire's middle on screen: ({sys.argv[2]}, {sys.argv[3]}) from {len(xs)} body pixels")
    cx = int(sys.argv[2]) if len(sys.argv) > 2 else 320
    cy = int(sys.argv[3]) if len(sys.argv) > 3 else 180
    b = ring_sum(base, cx, cy, 40, 90)
    print(f"base ring mean (r+g+b) = {b:.2f} at ({cx}, {cy})")
    for f in sorted(d.glob("disc_*.png")):
        if f.name == "disc_0_base.png":
            continue
        v = ring_sum(Image.open(f).convert("RGB"), cx, cy, 40, 90)
        print(f"  {f.name:40s} {v:8.2f}  ({v - b:+.2f})")
    # Session 3: is anything faint and round still drawn round Desire? The base still against the one with Desire hidden, in rings round the
    # centre, above the floor (the mirror differs under it). A FAINT difference (1..40 summed over r, g, b) is light or a wash; a big one is
    # its own body or cloth. A disc shows as a ring that is mostly "faint".
    gone = d / "disc_6_no_desire.png"
    if gone.exists():
        floor_y = int(sys.argv[4]) if len(sys.argv) > 4 else 300
        a = base.load()
        g = Image.open(gone).convert("RGB").load()
        print(f"base against {gone.name} (above y {floor_y}): ring, pixels, faint (1..40), body (> 40)")
        for r0, r1 in [(0, 40), (40, 60), (60, 90), (90, 130)]:
            n = faint = body = 0
            for y in range(max(0, cy - r1), min(base.height, cy + r1 + 1, floor_y)):
                for x in range(max(0, cx - r1), min(base.width, cx + r1 + 1)):
                    d2 = (x - cx) ** 2 + (y - cy) ** 2
                    if r0 * r0 <= d2 < r1 * r1:
                        n += 1
                        diff = sum(abs(a[x, y][i] - g[x, y][i]) for i in range(3))
                        if diff > 40:
                            body += 1
                        elif diff > 0:
                            faint += 1
            print(f"  r {r0:3d}..{r1:3d}: {n:6d} px, faint {faint:5d} ({100.0 * faint / max(n, 1):4.1f}%), body {body:5d}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
