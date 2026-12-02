"""Run 42 A: the night approach's ground (x >= 15360), the lead's note on the Wasteland's walk band (Run 41 head 4: "a mid-tone cobble mosaic with a 1 px light top line that runs ruler-flat for screens"):
a darker, drier body, a top that is never one line: ash drifts (a hump 3-7 px high, 60-150 px wide, painted over the surface in the cap tones: art only, the walk line is unchanged), wheel ruts (two darker
scoops 2 px deep along 90-180 px), and loose stones along the lip. Whole pixels, the earth ramp's own tones, deterministic. Used by wl_build.py --paint --new (chunks 24+ only)."""
from __future__ import annotations

import numpy as np

import wl_paint as P

X0 = 15360


def dress(img: np.ndarray, solid: np.ndarray) -> None:
    h, w = solid.shape
    top = np.full(w, h, np.int32)
    has = solid.any(axis=0)
    top[has] = solid.argmax(axis=0)[has]
    # a darker body below the lip (the night: the ground goes down a step)
    for x in range(X0, w):
        t = int(top[x])
        if t >= h - 2:
            continue
        sl = img[t + 6:, x, :3].astype(np.float32)
        img[t + 6:, x, :3] = np.clip(sl * np.array([0.78, 0.78, 0.84], np.float32), 0, 255).astype(np.uint8)
    rng = np.random.RandomState(42)
    # ash drifts: humps over the lip
    x = X0 + 60
    while x < w - 120:
        wd = int(rng.randint(60, 150))
        ht = int(rng.randint(3, 8))
        for k in range(wd):
            xx = x + k
            if xx >= w or top[xx] >= h - 2:
                continue
            hump = int(round(ht * np.sin(np.pi * k / wd) ** 1.3))
            for d in range(hump):
                y = int(top[xx]) - 1 - d
                col = P.E[8] if d == hump - 1 else (P.E[7] if d >= hump - 3 else P.hx("#5f5465"))
                P.put(img, xx, y, col)
        x += wd + int(rng.randint(110, 260))
    # wheel ruts: a scoop two px deep, a lit lower lip, 90-180 px long
    x = X0 + 130
    while x < w - 200:
        L = int(rng.randint(90, 180))
        for k in range(L):
            xx = x + k
            if xx >= w or top[xx] >= h - 2:
                continue
            depth = int(round(2.0 * np.sin(np.pi * k / L)))
            for d in range(depth):
                y = int(top[xx]) + d
                img[y, xx, :3] = P.hx("#241f22")
                img[y, xx, 3] = 255
            if depth:
                img[int(top[xx]) + depth, xx, :3] = P.hx("#4a3c30")
        x += L + int(rng.randint(150, 320))
    # loose stones on the lip (a 3-6 px cluster every 40-90 px)
    x = X0 + 20
    while x < w - 10:
        sz = int(rng.randint(2, 5))
        t = int(top[x])
        if t < h - 2:
            for yy in range(sz):
                for xx in range(sz + 1):
                    if (xx == 0 or xx == sz) and (yy == 0 or yy == sz - 1) and sz > 2:
                        continue
                    P.put(img, x + xx, t - 1 - yy, P.WARM[5] if (yy == sz - 1 or xx == 0) else (P.WARM[1] if xx == sz else P.WARM[3]))
        x += int(rng.randint(40, 90))
