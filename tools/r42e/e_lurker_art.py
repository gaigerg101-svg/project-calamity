#!/usr/bin/env python3
"""Run 42 lane E: the Sap Lurker's sheet (docs/goal42/ITER_E.md enemy 1). ONE PixelLab drawing (create_image_pro 64x64, material named: wet dark bark, hardened amber resin,
a split resin seed-pod bulb, an amber resin pool; candidate 7 of 16, assets/wip/r42e/lurker_src.png), mirrored to face right; the clips are pixel moves
(row stretch of the trunk, shear, recolour amber -> crimson for the tell, drawn thorn spikes in the strike, a dither fade).  python tools/r42e/e_lurker_art.py
-> assets/enemies/forest/sap_lurker/sap_lurker.png + .json (cell 80 x 104, feet = the pool's bottom edge) + proofs/r42/e/en_sap_lurker_x3.png"""
from __future__ import annotations

import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import e_common as C  # noqa: E402

CELL = (80, 104)
AT = (8, 38)  # the 64 px drawing sits here in the cell
Y0 = 40 + AT[1]  # the trunk row the tendril grows from
POOL_Y = 52 + AT[1]  # the pool's top row
ANCHOR = (AT[0] + 32, 60 + AT[1])  # the pool's lower edge is the floor


def base() -> np.ndarray:
    return C.place(C.load_src("lurker", mirror=True), CELL, AT)


def pool_mask(a: np.ndarray) -> np.ndarray:
    m = C.warm_mask(a)
    m[:POOL_Y - 2] = False
    return m


def spikes(a: np.ndarray, h: int, xs: list[int], red: bool = True) -> np.ndarray:
    """Thorns of dark bark that burst out of the pool: whole pixels, lit left, ink outline, crimson tips (danger)."""
    out = a.copy()
    base_y = POOL_Y + 3
    for j, cx in enumerate(xs):
        hh = int(h * [0.72, 1.0, 0.85, 1.0, 0.78][j % 5])
        for r in range(hh):
            t = r / max(1, hh)
            hw = max(1, int(round(4.2 * (1.0 - t))))
            y = base_y - r
            if y < 0:
                continue
            for x in range(cx - hw - 1, cx + hw + 2):
                if x < 0 or x >= CELL[0]:
                    continue
                edge = x == cx - hw - 1 or x == cx + hw + 1
                if edge and r > 0:
                    col = (5, 2, 1)
                elif r > hh - 6:
                    col = C.RED_RAMP[2] if x <= cx else C.RED_RAMP[1]
                elif x <= cx - hw // 2:
                    col = (0x95, 0x69, 0x40) if (r + x) % 5 else (0x6c, 0x43, 0x26)
                else:
                    col = (0x3b, 0x27, 0x1b) if (r + x) % 4 else (0x30, 0x1f, 0x17)
                out[y, x] = (*col, 255)
        out[base_y - hh, cx] = (*C.RED_RAMP[3], 255)  # the tip's pale-hot point
    return out


def open_slit(a: np.ndarray, grow: int) -> np.ndarray:
    """The bulb's split opens (the hanging, open weak spot): the dark slit widens and shows amber inside."""
    out = a.copy()
    # the slit sits at x 43-46 (mirrored), y 17-27 + AT
    for y in range(17 + AT[1], 29 + AT[1]):
        for x in range(42 + AT[0] - 8 + 8 - grow, 47 + AT[0] - 8 + grow):
            if a[y, x, 3] and abs(x - (44 + AT[0] - 8 + 8)) <= 1 + grow:
                out[y, x] = (0x05, 0x02, 0x01, 255)
        if grow:
            for x in (43 + AT[0] - grow - 1, 45 + AT[0] + grow + 1):
                if a[y, x, 3]:
                    out[y, x] = (0xf6, 0x80, 0x12, 255)
    return out


def shimmer(a: np.ndarray, phase: int) -> np.ndarray:
    """The pool's highlights trade places (a slow glint), whole pixels."""
    out = a.copy()
    pm = pool_mask(a)
    ys, xs = np.nonzero(pm)
    L = C.lum(a)
    for y, x in zip(ys, xs):
        if L[y, x] > 150 and (x + y + phase) % 3 == 0:
            out[y, x, :3] = (0xe5, 0x6a, 0x0e)
    return out


def build() -> None:
    b = base()
    warm = C.warm_mask(b)
    # --- idle: dimmed amber (the pool rests below the danger colour), the head bobbing by 1 px, the glints trading
    d0 = C.dim(b, C.warm_mask(b))
    idle = [d0, C.stretch(shimmer(d0, 1), Y0, 1), shimmer(d0, 2), C.stretch(shimmer(d0, 0), Y0, -1)]
    # --- tell: the tendril rears (k = 0..10), the glow goes crimson from the second drawing (frame 1 = tick 8), the head shivers
    tell = []
    for i, (k, lvl, dx) in enumerate([(0, 0, 0), (3, 1, 0), (6, 2, 1), (9, 2, -1), (11, 3, 1), (12, 3, -1)]):
        f = C.stretch(b, Y0, k)
        if i == 0:
            f = d0
        else:
            f = C.to_red(f, C.warm_mask(f), 3 if lvl >= 3 else 2)
        if dx:
            f = C.shift_rows(f, 0, Y0 - k, dx, 0)
        tell.append(f)
    # --- strike: thorns burst out of the whole pool, the neck whips tall
    strike = []
    for k, h, dx in [(16, 22, 0), (26, 46, 1), (22, 40, -1), (12, 20, 0)]:
        f = C.stretch(b, Y0, k)
        f = C.to_red(f, C.warm_mask(f), 3)
        f = open_slit(f, 1)
        f = spikes(f, h, [10, 20, 30, 40, 50])
        if dx:
            f = C.shift_rows(f, 0, Y0 - k, dx, 0)
        strike.append(f)
    # --- open: hanging, the bulb split and sagging (x2 damage window): amber, never crimson
    o1 = open_slit(C.stretch(d0, Y0, -7), 1)
    o2 = open_slit(C.stretch(shimmer(d0, 1), Y0, -6), 1)
    open_c = [o1, o2]
    # --- hurt / death
    hurt = [C.shift_rows(d0, 0, Y0, -2, 1), C.shift_rows(d0, 0, Y0, 1, 0)]
    death = []
    for i, (n, fd) in enumerate([(2, 0.0), (8, 0.0), (16, 0.12), (24, 0.34), (32, 0.62), (36, 0.9)]):
        f = C.stretch(d0, Y0, -min(n, 32)) if i else d0
        f = C.shift_rows(f, 0, Y0, 0, 0)
        death.append(C.fade(f, fd) if fd else f)
    clips = [
        ("idle", idle, {"fps": 6, "loop": True}),
        ("tell", tell, {"fps": 8, "loop": False}),
        ("strike", strike, {"fps": 10, "loop": False}),
        ("open", open_c, {"fps": 6, "loop": True}),
        ("hurt", hurt, {"fps": 14, "loop": False}),
        ("death", death, {"fps": 8, "loop": False}),
    ]
    C.pack("sap_lurker", os.path.join(C.ROOT, "assets", "enemies", "forest", "sap_lurker"), CELL, ANCHOR, clips, "en_sap_lurker_x3.png",
           about="Run 42 lane E: the Sap Lurker (tools/r42e/e_lurker_art.py), one PixelLab drawing, clips by pixel moves")


if __name__ == "__main__":
    build()
