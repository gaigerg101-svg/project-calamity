#!/usr/bin/env python3
"""Run 18 lane C: the broken flying buttress on the Cloister's west end (art/arenas/ledge/pieces/buttress.png, 420 x 170, drawn at
FinaleRoom.BUTTRESS_AT). It was a flat grey band ending in a straight cut in the sky; now a flying buttress: a coped arch of voussoirs,
deep at the Hall's wall and thinning as it flies, its underside curving up (the intrados), crockets on the coping, and the end broken off
ragged. Code-drawn, the walkway's stone colours; no mock-up is read.

    python tools/r18/buttress.py
"""
from __future__ import annotations

import random
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import kit  # noqa: E402

HI = (118, 108, 152, 255)
LIT = (95, 84, 101, 255)
FACE = (75, 67, 87, 255)
SHADE = (56, 51, 69, 255)
DARK = (41, 38, 54, 255)
W, H = 420, 170
END = 398


def top(x: float) -> float:
    return 4.0 + 97.0 * (x / END) ** 1.6


def depth(x: float) -> float:
    return 21.0 + 26.0 * (1.0 - x / END) ** 2.0


def make() -> Image.Image:
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = im.load()
    rng = random.Random(1811)
    # the broken end: each row stops at its own x (a ragged break), deeper rows break off sooner
    stop = {}
    for x in range(0, END + 1):
        t0 = int(round(top(x)))
        d = int(round(depth(x)))
        for y in range(t0, t0 + d):
            k = y - t0
            if x > END - 40:
                key = k // 2
                if key not in stop:
                    stop[key] = END - rng.randint(0, 14) - max(0, k - 6) * 2
                if x > stop[key]:
                    continue
            if k == 0:
                c = HI
            elif k < 3:
                c = LIT
            elif k >= d - 1:
                c = DARK
            elif k >= d - 4:
                c = SHADE
            else:
                c = FACE
            px[x, y] = c
    # voussoir joints: radial lines under the coping, a block every ~17 px, a course line half way
    for xj in range(10, END - 4, 17):
        t0 = top(xj)
        d = depth(xj)
        for k in range(3, int(d) - 1):
            x = int(round(xj - (k - 3) * 0.35))  # the joints lean, they point at the arch's centre
            y = int(round(t0)) + k
            if 0 <= x < W and px[x, y][3]:
                px[x, y] = DARK
    for x in range(0, END):
        t0 = top(x)
        d = depth(x)
        if d > 22:
            y = int(round(t0 + 3 + (d - 4) * 0.5))
            if px[x, y][3] and x % 17 not in (0, 1):
                px[x, y] = SHADE
    # crockets on the coping: small knobs every 34 px, none on the broken stretch
    for xc in range(26, END - 34, 34):
        y = int(round(top(xc)))
        for (dx, dy, c) in ((-1, -1, LIT), (0, -1, LIT), (1, -1, LIT), (0, -2, HI), (1, -2, LIT), (0, -3, HI), (0, -4, LIT)):
            if 0 <= y + dy:
                px[xc + dx, y + dy] = c
    # the break: its raw face is the dark inside of the stone, 1 px along each row's end
    for y in range(H):
        row = [x for x in range(W) if px[x, y][3]]
        if row and row[-1] > END - 60:
            px[row[-1], y] = DARK
    return im


def main() -> None:
    p = kit.ROOT / "art/arenas/ledge/pieces/buttress.png"
    make().save(p)
    kit.record(p, "tools/r18/buttress.py", ["code: arch, voussoirs, coping, crockets, broken end"])
    print("wrote", p)


if __name__ == "__main__":
    main()
