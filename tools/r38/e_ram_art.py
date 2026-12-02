#!/usr/bin/env python3
"""Run 38 lane E: the Votive Ram's sheet (docs/goal38/ENEMIES.md E6). ONE PixelLab drawing (create_image_pro, 64 px, material named: frost-crusted wool, black ice horns, bronze collar; candidate 0 of 16,
assets/wip/r38_enemies/ram.png), the clips made from it by pixel moves (a lean, a shear, a dithered fade) and colour swaps (the tell = the crimson ramp, never gold: gold is the parry).
  python tools/r38/e_ram_art.py      # -> assets/enemies/snow/ram/ram.png + .json (cells 96 x 64, feet at y 62) + proofs/r38/e/en_ram_x3.png
"""
from __future__ import annotations

import json
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools", "r37"))
sys.path.insert(0, os.path.join(ROOT, "tools", "boss_art"))
from e_enemy_art import shift, shift_rows, move_mask, fade, dilate, lum, KEEP, CYAN_RED  # noqa: E402
from e_leopard_art import snap_keep, de_gold  # noqa: E402

WIP = os.path.join(ROOT, "assets", "wip", "r38_enemies")
OUT = os.path.join(ROOT, "assets", "enemies", "snow", "ram")
PROOF = os.path.join(ROOT, "proofs", "r38", "e")
CELL = (96, 64)
PAD_X = 16
MINE = [(0x1e, 0x28, 0x44), (0x2e, 0x42, 0x68), (0x4a, 0x6a, 0x98), (0x7a, 0xa0, 0xc8), (0xb8, 0xd8, 0xee), (0x3a, 0x30, 0x40), (0x5a, 0x4a, 0x54), (0x8a, 0x7a, 0x80), (0x8a, 0x44, 0x10),
        (0xe0, 0x8a, 0x14), (0xf2, 0xa9, 0x3b), (0x7a, 0x5a, 0x2a), (0xb8, 0x8a, 0x3a), (0x12, 0x08, 0x1a)]
AMBER = {(0x8a, 0x44, 0x10), (0xe0, 0x8a, 0x14), (0xf2, 0xa9, 0x3b)}
BRONZE = {(0x7a, 0x5a, 0x2a), (0xb8, 0x8a, 0x3a)}


def load() -> np.ndarray:
    a = np.array(Image.open(os.path.join(WIP, "ram.png")).convert("RGBA"))
    a[a[..., 3] < 128] = 0
    a[a[..., 3] >= 128, 3] = 255
    return a


def colour_mask(a: np.ndarray, cols: set) -> np.ndarray:
    m = np.zeros(a.shape[:2], bool)
    for c in cols:
        m |= (a[..., 0] == c[0]) & (a[..., 1] == c[1]) & (a[..., 2] == c[2]) & (a[..., 3] > 0)
    return m


def region(a: np.ndarray, x0: int, x1: int, y0: int, y1: int) -> np.ndarray:
    m = np.zeros(a.shape[:2], bool)
    m[y0:y1, x0:x1] = True
    return m & (a[..., 3] > 0)


def crimson(a: np.ndarray, level: int) -> np.ndarray:
    """The tell: the amber of the eyes and the horn cracks goes crimson (level 1), the pixels around them too (level 2)."""
    am = colour_mask(a, AMBER)
    out = a.copy()
    ys, xs = np.nonzero(am)
    for y, x in zip(ys, xs):
        out[y, x, :3] = CYAN_RED[2] if level < 3 else CYAN_RED[3]
    if level >= 2:
        out = dilate(out, am, CYAN_RED[0])
    return out


def build() -> None:
    base = load()
    head = region(base, 34, 64, 0, 36)
    front_legs = region(base, 38, 64, 46, 64)
    back_legs = region(base, 0, 30, 46, 64)
    body = region(base, 0, 38, 20, 46) | back_legs
    clips: list[tuple[str, list[np.ndarray], dict]] = []
    clips.append(("idle", [base, move_mask(base, head, 0, 1), base], {"fps": 3, "loop": True}))
    walk = []
    for k in range(4):
        f = base
        dx = [1, 0, -1, 0][k]
        f = move_mask(f, front_legs, dx, 0)
        f = move_mask(f, back_legs, -dx, 0)
        f = shift(f, 0, -1 if k % 2 else 0)
        walk.append(f)
    clips.append(("walk", walk, {"fps": 6, "loop": True}))
    tell = []
    for k, (hdy, hdx, leg, lvl, coil) in enumerate([(0, 0, 0, 0, 0), (1, 0, 0, 0, 0), (2, -1, -2, 1, 0), (3, -1, 0, 1, 1), (4, -2, -2, 2, 1), (4, -2, 0, 3, 1)]):
        t = base
        if coil:
            t = move_mask(t, body, -1, 0)
        t = move_mask(t, head, hdx, hdy)
        if leg:
            t = move_mask(t, front_legs, leg, 0)
        tell.append(crimson(t, lvl) if lvl else t)
    clips.append(("tell", tell, {"fps": 8, "loop": False}))
    atk = []
    for k, (fx, hdy, back) in enumerate([(2, 2, -2), (4, 3, -3), (3, 2, -2)]):
        t = shift(base, fx, 0)
        t = move_mask(t, region(t, 38 + fx, 64, 0, 36), 0, hdy)
        t = move_mask(t, region(t, 0, 30 + fx, 46, 64), back, 0)
        atk.append(crimson(t, 2))
    clips.append(("attack", atk, {"fps": 10, "loop": False}))
    yank = [move_mask(shift(base, -2, 0), region(shift(base, -2, 0), 32, 64, 0, 36), -1, -2), move_mask(shift(base, -3, 0), region(shift(base, -3, 0), 30, 64, 0, 36), -2, -3)]
    clips.append(("yank", yank, {"fps": 4, "loop": True}))
    clips.append(("hurt", [shift(base, -2, 0), shift(base, 1, 1)], {"fps": 12, "loop": False}))
    death = [fade(shift(base, k, k * 2), [0.0, 0.1, 0.3, 0.55, 0.8, 0.95][k]) for k in range(6)]
    clips.append(("death", death, {"fps": 8, "loop": False}))
    rows = len(clips)
    wmax = max(len(c[1]) for c in clips)
    sheet = Image.new("RGBA", (wmax * CELL[0], rows * CELL[1]), (0, 0, 0, 0))
    meta: dict = {"cell": list(CELL), "anchor": [PAD_X + 32, 62], "clips": {}, "_about": "Run 38 lane E: snow_ram (the Votive Ram), tools/r38/e_ram_art.py (one PixelLab drawing, the clips made from it)"}
    for r, (name, frames, opt) in enumerate(clips):
        for i, f in enumerate(frames):
            im = snap_keep(Image.fromarray(f, "RGBA"), KEEP + MINE + [tuple(c) for c in CYAN_RED])
            im = de_gold(im)
            sheet.alpha_composite(im, (i * CELL[0] + PAD_X, r * CELL[1]))
        meta["clips"][name] = {"row": r, "frames": len(frames), "fps": opt["fps"], "loop": opt["loop"]}
    os.makedirs(OUT, exist_ok=True)
    sheet.save(os.path.join(OUT, "ram.png"))
    with open(os.path.join(OUT, "ram.json"), "w", newline="\n") as fh:
        json.dump(meta, fh, indent=1)
    os.makedirs(PROOF, exist_ok=True)
    big = sheet.resize((sheet.width * 3, sheet.height * 3), Image.NEAREST)
    bg = Image.new("RGBA", big.size, (28, 36, 64, 255))
    bg.alpha_composite(big)
    bg.save(os.path.join(PROOF, "en_ram_x3.png"))
    bz = np.nonzero(colour_mask(base, BRONZE))
    print("wrote", OUT, sheet.size, [(c[0], len(c[1])) for c in clips])
    print("bronze collar candidates (x,y):", sorted(set(zip(bz[1].tolist(), bz[0].tolist())), key=lambda p: (p[1], p[0]))[:60])


if __name__ == "__main__":
    build()
