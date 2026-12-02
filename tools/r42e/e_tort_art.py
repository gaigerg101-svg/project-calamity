#!/usr/bin/env python3
"""Run 42 lane E: the Glacier Tortoise's sheet (docs/goal42/ITER_E.md enemy 2). ONE PixelLab drawing (create_image_pro 64x48, material named: black glacier ice shell,
amber ichor in the cracks, bone-white beak, stone-ice legs; candidate 6 of 16, assets/wip/r42e/tort_src.png), faces right. Clips by pixel moves: the head slides under the shell
rim (it withdraws) and shoots out on a neck of the neck's own pixels; the legs trade steps; the cracks and the slit eyes go crimson in the tell.  python tools/r42e/e_tort_art.py
-> assets/enemies/snow/tortoise/tortoise.png + .json (cell 96 x 56) + proofs/r42/e/en_tortoise_x3.png"""
from __future__ import annotations

import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import e_common as C  # noqa: E402

CELL = (96, 56)
AT = (6, 6)
ANCHOR = (AT[0] + 32, AT[1] + 43)  # the feet (src y 43 is the lowest leg row)
HX, HY0, HY1 = 47 + AT[0], 19 + AT[1], 31 + AT[1]  # the head: x >= HX, rows [HY0, HY1)
NECK_X = 46 + AT[0]


def base() -> np.ndarray:
    return C.place(C.load_src("tort"), CELL, AT)


def head_mask(a: np.ndarray) -> np.ndarray:
    m = np.zeros(a.shape[:2], bool)
    m[HY0:HY1, HX:] = True
    return m & (a[..., 3] > 0)


def crack_mask(a: np.ndarray) -> np.ndarray:
    return C.warm_mask(a)


def head_to(a: np.ndarray, dx: int, dy: int = 0) -> np.ndarray:
    """The head moves dx (< 0: it slides under the shell rim; > 0: it shoots out and the neck's own column is repeated to join it)."""
    hm = head_mask(a)
    out = C.move_mask(a, hm, dx, dy, behind=True)
    if dx > 0:
        # neck: the column just behind the head is repeated across the gap, on the rows the head covers
        for x in range(HX, HX + dx):
            for y in range(HY0, HY1):
                if out[y, x, 3] == 0 and a[y, HX + 3, 3]:
                    out[y, x] = a[y, HX + 3]  # the head's own skin column, so the neck is a tube of the head's shading
                    # folds: a darker line every 5th column, a darker underside (the lead 10:55: "a flat grey rectangle stretched out like a pipe")
                    if y >= HY1 - 3 or (x - HX) % 5 == 4:
                        out[y, x, :3] = np.round(out[y, x, :3].astype(float) * (0.58 if y >= HY1 - 3 else 0.76)).astype(np.uint8)
    return out


def slit(a: np.ndarray, level: int) -> np.ndarray:
    """The empty head hole at the shell's front: a dark slit with two crimson eyes (level 1) that glow harder (level 2/3)."""
    out = a.copy()
    cx, cy = NECK_X - 1, 24 + AT[1]
    for y in range(cy - 1, cy + 4):
        for x in range(cx - 1, cx + 3):
            if out[y, x, 3]:
                out[y, x] = (0x0b, 0x09, 0x12, 255)
    eye = C.RED_RAMP[2] if level < 3 else C.RED_RAMP[3]
    out[cy, cx] = (*eye, 255)
    out[cy, cx + 1] = (*C.RED_RAMP[1], 255)
    out[cy + 2, cx] = (*C.RED_RAMP[1], 255)
    out[cy + 2, cx + 1] = (*eye, 255)
    return out


def steam(a: np.ndarray, t: int) -> np.ndarray:
    """Pale puffs rise from the opening: whole pixels, dusk-blue (the cold breath), never white."""
    out = a.copy()
    col = (0x7a, 0xa0, 0xc8, 255)
    col2 = (0xb8, 0xd8, 0xee, 255)
    for i, (x, y) in enumerate([(NECK_X - 2, 18 + AT[1]), (NECK_X, 15 + AT[1]), (NECK_X - 3, 12 + AT[1]), (NECK_X + 1, 10 + AT[1])]):
        yy = y - (t * 2 + i) % 4
        if 0 <= yy < CELL[1]:
            out[yy, x] = col2 if i % 2 == 0 else col
            out[yy, x - 1] = col if i % 2 == 0 else out[yy, x - 1]
    return out


def legs(a: np.ndarray, front: int, rear: int) -> np.ndarray:
    m_front = np.zeros(a.shape[:2], bool)
    m_front[AT[1] + 31:, AT[0] + 34:] = True
    m_rear = np.zeros(a.shape[:2], bool)
    m_rear[AT[1] + 31:, :AT[0] + 34] = True
    out = C.move_mask(a, m_front & (a[..., 3] > 0), front, 0)
    return C.move_mask(out, m_rear & (out[..., 3] > 0), rear, 0)


def build() -> None:
    b = base()
    b = C.dim(b, crack_mask(b), 0.74)  # the cracks rest one step dimmer than a lantern: crimson (the tell) is the hottest thing the shell ever shows
    cr = crack_mask(b)
    # idle: a slow breath (the shell lifts 1 px), the head nods
    idle = [b, C.shift(b, 0, -1), head_to(b, 0, 1), C.shift(b, 0, -1)]
    idle = [idle[0], C.move_mask(b, ~head_mask(b), 0, -1), head_to(b, 0, 1), C.move_mask(b, ~head_mask(b), 0, -1)]
    walk = []
    spans = [(AT[0] + 7, AT[0] + 20), (AT[0] + 20, AT[0] + 34), (AT[0] + 34, AT[0] + 45), (AT[0] + 45, AT[0] + 58)]  # the four legs, rear to front
    order = [3, 1, 2, 0]  # the lifted leg trades front-near, rear-mid, front-far, rear-near: a slow plod, each drawing differs
    for k in range(4):
        f = b
        for li, (x0, x1) in enumerate(spans):
            m = np.zeros(b.shape[:2], bool)
            m[AT[1] + 31:, x0:x1] = True
            m &= f[..., 3] > 0
            if li == order[k]:
                f = C.move_mask(f, m, 2, -3)  # this foot is up and forward
            else:
                f = C.move_mask(f, m, [0, -1, 0, 1][(k + li) % 4], 0)  # the others push back along the ground
        f = C.shift(f, 0, -1 if k % 2 else 0)  # the shell rides up on the swing
        walk.append(f)
    # tell: the head slides under the rim (frames 1-3), the slit eyes glow crimson, steam rises, the cracks go crimson in the last two
    tell = [b]
    for i, (dx, lvl, red) in enumerate([(-4, 0, False), (-9, 0, False), (-13, 1, False), (-13, 2, True), (-13, 3, True)], start=1):
        f = head_to(b, dx)
        if lvl:
            f = slit(f, lvl)
            f = steam(f, i)
        if red:
            f = C.to_red(f, C.warm_mask(f) & ~(np.arange(CELL[0])[None, :] > NECK_X + 3), 3 if lvl >= 3 else 2)
        if i >= 3:
            f = C.shift(f, 0, 1)  # it hunkers down
        tell.append(f)
    # strike: the head shoots out (the beak 4 px past the first drawing), the cracks crimson
    strike = []
    for dx, dy in [(8, 0), (18, 1), (14, 1)]:
        f = head_to(b, dx, dy)
        f = C.to_red(f, C.warm_mask(f), 2)
        strike.append(f)
    # open: the head hangs out, tired (amber again, dimmed), the legs braced
    open_c = []
    for dx, dy in [(14, 3), (13, 4)]:
        f = head_to(b, dx, dy)
        open_c.append(f)
    hurt = [C.shift(b, -2, 0), C.shift(head_to(b, -3), 1, 1)]
    # death: the shell cracks open (amber light), legs splay, sags and dissolves
    death = [b]
    for i, (spl, sag, fd) in enumerate([(1, 1, 0.0), (2, 2, 0.1), (3, 3, 0.3), (3, 4, 0.55), (3, 5, 0.85)], start=1):
        f = legs(b, spl, -spl)
        f = C.move_mask(f, f[..., 3] > 0, 0, sag)
        f = C.shift_rows(f, 0, AT[1] + 20, 0, 0)
        death.append(C.fade(f, fd) if fd else f)
    clips = [
        ("idle", idle, {"fps": 5, "loop": True}),
        ("walk", walk, {"fps": 6, "loop": True}),
        ("tell", tell, {"fps": 8, "loop": False}),
        ("strike", strike, {"fps": 10, "loop": False}),
        ("open", open_c, {"fps": 6, "loop": True}),
        ("hurt", hurt, {"fps": 14, "loop": False}),
        ("death", death, {"fps": 8, "loop": False}),
    ]
    C.pack("tortoise", os.path.join(C.ROOT, "assets", "enemies", "snow", "tortoise"), CELL, ANCHOR, clips, "en_tortoise_x3.png",
           about="Run 42 lane E: snow_tortoise (the Glacier Tortoise), tools/r42e/e_tort_art.py, one PixelLab drawing, clips by pixel moves")


if __name__ == "__main__":
    build()
