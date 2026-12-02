#!/usr/bin/env python3
"""Run 42 lane E: the Flare Kite's sheet (docs/goal42/ITER_E.md enemy 3, also the Warden's Eye's drone). ONE PixelLab drawing (create_image_pro 48x40, material named: brass lantern,
glass, patched dusty canvas kite-wing, rusted iron ribs; candidate 11 of 25, assets/wip/r42e/kite_src.png), faces right. Clips by pixel moves: a bob, the lantern's pendulum,
the tail fin's flutter, the lantern's flame going crimson (+ a 1-2 px crimson rim) in the tell, the lantern dark after the flare drops, the lantern falling in the death.
  python tools/r42e/e_kite_art.py -> assets/enemies/wl_kite/wl_kite.png + .json (cell 56 x 64) + proofs/r42/e/en_wl_kite_x3.png"""
from __future__ import annotations

import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import e_common as C  # noqa: E402

CELL = (56, 64)
AT = (4, 10)
ANCHOR = (AT[0] + 25, AT[1] + 17)  # the wing's centre (it flies)


def base() -> np.ndarray:
    return C.place(C.load_src("kite"), CELL, AT)


def lantern_mask(a: np.ndarray) -> np.ndarray:
    m = np.zeros(a.shape[:2], bool)
    m[AT[1] + 27:AT[1] + 39, AT[0] + 30:AT[0] + 42] = True
    return m & (a[..., 3] > 0)


def glass_mask(a: np.ndarray) -> np.ndarray:
    """The lit interior of the lantern: its bright cream and orange pixels."""
    m = np.zeros(a.shape[:2], bool)
    m[AT[1] + 29:AT[1] + 36, AT[0] + 32:AT[0] + 39] = True
    return m & (a[..., 3] > 0) & (C.lum(a) > 100)


def tail_mask(a: np.ndarray) -> np.ndarray:
    m = np.zeros(a.shape[:2], bool)
    m[:, :AT[0] + 14] = True
    return m & (a[..., 3] > 0)


def sway(a: np.ndarray, lx: int, ly: int, ty: int) -> np.ndarray:
    out = C.move_mask(a, lantern_mask(a), lx, ly)
    return C.move_mask(out, tail_mask(out), 0, ty)


def red_lantern(a: np.ndarray, level: int) -> np.ndarray:
    gm = glass_mask(a)
    out = C.to_red(a, gm, 3 if level >= 3 else 2)
    lm = lantern_mask(a)
    if level >= 2:
        out = C.dilate(out, lm, C.RED_RAMP[1])
    if level >= 3:
        out = C.dilate(out, lm, C.RED_RAMP[2])
    return out


def dark_lantern(a: np.ndarray) -> np.ndarray:
    out = a.copy()
    gm = glass_mask(a)
    out[gm, :3] = (0x2e, 0x27, 0x42)
    ys, xs = np.nonzero(gm)
    for i, (y, x) in enumerate(zip(ys, xs)):
        if i % 4 == 0:
            out[y, x, :3] = C.RED_RAMP[0]
    return out


def build() -> None:
    b = base()
    idle, walk = [], []
    for k, (dy, lx, ty) in enumerate([(0, 0, 0), (-1, 1, 1), (0, 0, 0), (1, -1, -1)]):
        idle.append(C.shift(sway(b, lx, 0, ty), 0, dy))
    for k, (dy, lx, ty) in enumerate([(-1, 1, 1), (0, 2, 0), (1, 1, -1), (0, 0, 0)]):
        walk.append(C.shift(sway(b, lx, 0, ty), 1, dy))
    tell = []
    for i, (dy, lvl, lx) in enumerate([(0, 0, 0), (-1, 1, 0), (-1, 2, 0), (-2, 2, 1), (-2, 3, -1), (-3, 3, 1)]):
        f = sway(b, lx, 0, 0)
        if lvl:
            f = red_lantern(f, lvl)
        tell.append(C.shift(f, 0, dy))
    strike = []
    for dy, lvl in [(-4, 3), (-3, 2), (-2, 0)]:
        f = dark_lantern(sway(b, 0, 1, 0))
        if lvl:
            f = C.dilate(f, lantern_mask(f), C.RED_RAMP[0 if lvl == 2 else 1])
        strike.append(C.shift(f, 0, dy))
    hurt = [C.shift(sway(b, 2, 0, 1), -2, 1), C.shift(sway(b, -2, 0, -1), 1, 0)]
    death = [b]
    for i, (wy, ly, fd) in enumerate([(1, 2, 0.0), (2, 6, 0.1), (3, 11, 0.3), (5, 17, 0.55), (7, 22, 0.85)], start=1):
        lm = lantern_mask(b)
        f = C.move_mask(b, lm, 0, ly)
        f = C.move_mask(f, ~(np.arange(CELL[1])[:, None] > AT[1] + 26 + ly - 1) & (f[..., 3] > 0), 0, 0)
        f = C.shift_rows(f, 0, AT[1] + 27, 0, wy)
        death.append(C.fade(f, fd) if fd else f)
    clips = [
        ("idle", idle, {"fps": 6, "loop": True}),
        ("walk", walk, {"fps": 6, "loop": True}),
        ("tell", tell, {"fps": 8, "loop": False}),
        ("strike", strike, {"fps": 10, "loop": False}),
        ("hurt", hurt, {"fps": 14, "loop": False}),
        ("death", death, {"fps": 8, "loop": False}),
    ]
    C.pack("wl_kite", os.path.join(C.ROOT, "assets", "enemies", "wl_kite"), CELL, ANCHOR, clips, "en_wl_kite_x3.png",
           about="Run 42 lane E: wl_kite (the Flare Kite), tools/r42e/e_kite_art.py, one PixelLab drawing, clips by pixel moves")


if __name__ == "__main__":
    build()
