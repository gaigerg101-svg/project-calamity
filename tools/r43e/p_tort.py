#!/usr/bin/env python3
"""Run 43 E: the Glacier Tortoise re-animated: every clip is PixelLab's redraw on the rig's poses (tools/r43e/m_tort.py, rigs/tort.json), packed here.
python tools/r43e/p_tort.py [--out <dir>]   -> assets/enemies/snow/tortoise/tortoise.png + .json (cell 112 x 56, anchor 37,50) + proofs/r43/e/en_tortoise_x3.png
The cracks rest one step dimmer than a lantern; the tell and the strike take the danger crimson; the head's neck gets skin folds."""
from __future__ import annotations

import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import pk  # noqa: E402
from pk import C  # noqa: E402

BOX = (8, 15, 120, 63)  # the canvas window: 112 x 48 (soles on cell row 44)
CELL = (112, 48)
ANCHOR = (37, 44)  # the body's middle, the soles' row
TAKE = {"idle": "tort_idle_a", "walk": "tort_walk_a", "tell": "tort_tell_a", "strike": "tort_strike_a", "hurt": "tort_hurt_a", "death": "tort_death_c"}


def ground(fs, row=44):
    """PixelLab drew some poses 1-2 px lower than the rest pose (a crouch lengthens the legs): the soles go back on the ground row, never below it."""
    return [pk.shift(a, 0, -(pk.bottom(a) - row)) if pk.bottom(a) > row else a for a in fs]


REST = 0.6  # the seams rest well below a lantern (the lead, 21 Nov: the tell must stay the brightest thing; measured luminance rest 120 -> ~90, tell 120 -> 150+)


def hot(a: np.ndarray, level: int) -> np.ndarray:
    """The crimson tell on the cracks: every seam pixel at least the dodge red e0314a, most of them ff5a5a (lum 139), level 3 puts the brightest third at the pale-hot core ffc890 (lum 196)."""
    out = a.copy()
    m = C.warm_mask(a)
    ys, xs = np.nonzero(m)
    if len(ys) == 0:
        return out
    L = C.lum(a)
    lo, hi = float(L[m].min()), float(L[m].max())
    for y, x in zip(ys, xs):
        k = (L[y, x] - lo) / max(hi - lo, 1.0)
        i = 1 if k < 0.2 else (2 if (k < 0.68 or level < 3) else 3)
        out[y, x, :3] = C.RED_RAMP[i]
    return out


def dim_cracks(fs, f=REST):
    return [C.dim(a, C.warm_mask(a), f) for a in fs]


def fold_neck(a: np.ndarray, x_from: int = 60) -> np.ndarray:
    """Skin on the stretched neck (the lead, 21 Nov: 'a pipe'): dark wrinkle rings that bunch up near the shell (every 3rd column in the first 16 px, every 5th beyond), the column before each ring catches
    light, the underside is darker, and the top edge is scaly: a notch is taken out of the topmost row every 3rd column (the silhouette is serrated, one pixel deep)."""
    out = a.copy()
    ys, xs = np.nonzero(a[..., 3] > 0)
    if len(xs) == 0:
        return out
    head_x = int(xs.max()) - 10
    for x in range(x_from, head_x):
        col = np.nonzero(a[:, x, 3] > 0)[0]
        if len(col) == 0:
            continue
        top, bot = int(col.min()), int(col.max())
        step = 3 if x < x_from + 16 else 5
        k = (x - x_from) % step
        for y in range(top, bot + 1):
            r, g, b = (int(v) for v in a[y, x, :3])
            grey = abs(r - g) < 22 and abs(g - b) < 26 and r > 60
            if not grey or a[y, x, 3] == 0:
                continue
            if y >= bot - 2:
                out[y, x, :3] = np.round(a[y, x, :3].astype(float) * 0.58).astype(np.uint8)
            elif k == step - 1:
                out[y, x, :3] = np.round(a[y, x, :3].astype(float) * 0.6).astype(np.uint8)
            elif k == step - 2:
                out[y, x, :3] = np.minimum(255, np.round(a[y, x, :3].astype(float) * 1.16)).astype(np.uint8)
        if (x - x_from) % 3 == 1 and bot - top > 6:  # the scaly top edge
            out[top, x] = (0, 0, 0, 0)
            if top + 1 <= bot:
                out[top + 1, x, :3] = np.round(a[top + 1, x, :3].astype(float) * 1.18).clip(0, 255).astype(np.uint8)
    return out


def steam(a: np.ndarray, t: int, hx: int, hy: int) -> np.ndarray:
    out = a.copy()
    col, col2 = (0x7a, 0xa0, 0xc8, 255), (0xb8, 0xd8, 0xee, 255)
    for i, (dx, dy) in enumerate([(-2, 0), (0, -3), (-3, -6), (1, -9)]):
        y = hy + dy - (t * 2 + i) % 4
        x = hx + dx
        if 0 <= y < out.shape[0] and 0 <= x < out.shape[1]:
            out[y, x] = col2 if i % 2 == 0 else col
            if x - 1 >= 0 and i % 2 == 0:
                out[y, x - 1] = col
    return out


def build(out_dir: str | None = None) -> None:
    S = {k: (pk.crop(pk.take(v), BOX) if k == "death" else ground(pk.crop(pk.take(v), BOX))) for k, v in TAKE.items() if os.path.isdir(os.path.join(pk.TAKES, v))}
    idle = dim_cracks(S["idle"])
    walk = dim_cracks(S["walk"])
    # tell: the head draws in (the drawings), the cracks glow crimson from drawing 2, steam over the shell's front hole in the last three
    tell = []
    for i, f in enumerate(S["tell"]):
        f = C.dim(f, C.warm_mask(f), REST) if i < 2 else hot(f, 3 if i >= 4 else 2)
        if i >= 3:
            f = steam(f, i, 58 - 8 + 4, 24)
        tell.append(f)
    strike = [fold_neck(hot(f, 3 if i == 1 else 2)) for i, f in enumerate(S["strike"])]
    open_c = [fold_neck(C.dim(S["strike"][3], C.warm_mask(S["strike"][3]), REST)), fold_neck(C.dim(pk.shift(S["strike"][2], 0, 1), C.warm_mask(S["strike"][2]), REST))]
    hurt = dim_cracks(S["hurt"])
    clips = [("idle", idle, {"fps": 6, "loop": True}), ("walk", walk, {"fps": 8, "loop": True}), ("tell", tell, {"fps": 10, "loop": False}),
             ("strike", strike, {"fps": 20, "loop": False}), ("open", open_c, {"fps": 6, "loop": True}), ("hurt", hurt, {"fps": 12, "loop": False})]
    if "death" in S:
        # PixelLab's collapse (the shell sinks, the head sags) + the body settling INTO the ground (soles buried row by row) + the ordered-dither fade
        death = []
        for i, f in enumerate(S["death"]):
            f = pk.shift(C.dim(f, C.warm_mask(f), REST), 0, [0, 1, 2, 3, 4, 5][i])
            f[45:] = 0  # below the ground row nothing shows: he sinks into it
            death.append(C.fade(f, [0.0, 0.0, 0.0, 0.12, 0.4, 0.75][i]) if i >= 3 else f)
        clips.append(("death", death, {"fps": 8, "loop": False}))
    C.pack("tortoise", out_dir or os.path.join(C.ROOT, "assets", "enemies", "snow", "tortoise"), CELL, ANCHOR, clips, "../../r43/e/en_tortoise_x3.png",
           about="Run 43 lane E: snow_tortoise (the Glacier Tortoise): rig-driven skeleton (tools/r43e/m_tort.py -> PixelLab animate_with_skeleton_v3), packed by tools/r43e/p_tort.py")


if __name__ == "__main__":
    build(sys.argv[2] if len(sys.argv) > 2 and sys.argv[1] == "--out" else None)
