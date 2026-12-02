#!/usr/bin/env python3
"""Run 08 A2 ranger spike: the ONE bow, drawn once in code, as its own layer, like the sword (tools/pixellab/sword_layer.py).

    python -I assets/wip/ranger_spike/bow_layer.py        # writes bow_<state>.png (32 RotSprite angles) + bow.json here

Three draw states: rest (straight string), half, full (limbs bend back, string pulled to a nock point behind the grip).
Grip (the front fist pixel) at (48, 48) of a 96x96 cell. Angle 0 = the bow aims forward (+x, the bow stands vertical),
clockwise on screen, 32 angles 11.25 degrees apart, pre-rotated OFFLINE with the sword's RotSprite (Scale2x x3,
nearest rotate, most frequent colour per 8x8 block). Nothing is rotated or scaled in the game. Colours: art/palette.json
master only (leather wood, sagitta teal wrap and tips, steel string). WIP: not wired into the game.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
sys.path.insert(0, str(ROOT / "tools" / "pixellab"))
from sword_layer import rotsprite  # noqa: E402  (Run 07's RotSprite, reused as is)

CELL, GRIP, ANGLES, COLUMNS = 96, (48, 48), 32, 16
STEP = 360.0 / ANGLES
HALF = 15  # limb length from the grip to a tip, px (bow 31 px tall: about 2/3 of the 48 px hero)
INK, WOOD_D, WOOD, WOOD_L = (11, 9, 18), (59, 34, 31), (107, 66, 48), (156, 106, 66)
WRAP, TIP, STRING = (20, 128, 138), (46, 208, 190), (118, 127, 158)
# state -> (how far the tips bend back toward the archer, nock point behind the grip; 0 = string straight)
STATES = {"rest": (3, 0), "half": (5, 11), "full": (7, 20)}


def line(im: np.ndarray, x0: int, y0: int, x1: int, y1: int, c: tuple[int, int, int]) -> None:
    dx, dy = abs(x1 - x0), -abs(y1 - y0)
    sx, sy = (1 if x0 < x1 else -1), (1 if y0 < y1 else -1)
    err = dx + dy
    while True:
        if im[y0, x0, 3] == 0:
            im[y0, x0] = (*c, 255)
        if x0 == x1 and y0 == y1:
            return
        e2 = 2 * err
        if e2 >= dy:
            err += dy
            x0 += sx
        if e2 <= dx:
            err += dx
            y0 += sy


def master(state: str) -> tuple[np.ndarray, dict]:
    back, draw = STATES[state]
    im = np.zeros((CELL, CELL, 4), np.uint8)
    gx, gy = GRIP

    def put(x: int, y: int, c: tuple[int, int, int]) -> None:
        im[gy + y, gx + x] = (*c, 255)

    xs = {}
    for y in range(-HALF, HALF + 1):
        t = abs(y) / HALF
        x = -round(back * t * t)
        if t > 0.86:  # the recurve: the last 2 px curl forward again
            x += round((t - 0.86) / 0.14 * 2)
        xs[y] = x
    prev = None
    for y in range(-HALF, HALF + 1):
        x = xs[y]
        cols = range(min(x, prev), max(x, prev) + 1) if prev is not None and abs(x - prev) > 1 else [x]
        for cx in cols:
            put(cx - 1, y, INK)       # belly outline (archer side)
            put(cx, y, WOOD)
            put(cx + 1, y, WOOD_L if abs(y) < HALF - 2 else WOOD_D)  # back of the limb catches the light
            put(cx + 2, y, INK)       # back outline (target side)
        prev = x
    for y in range(-3, 4):  # the grip: a teal wrap, one px thicker
        put(-1, y, INK)
        put(0, y, WRAP)
        put(1, y, WRAP)
        put(2, y, INK)
    for s in (-1, 1):  # tips
        put(xs[s * HALF], s * HALF, TIP)
        put(xs[s * HALF] + 1, s * HALF, TIP)
    # string: tip to tip (rest) or tip -> nock -> tip
    tx_top, tx_bot = gx + xs[-HALF] - 1, gx + xs[HALF] - 1
    if draw == 0:
        line(im, tx_top, gy - HALF, tx_bot, gy + HALF, STRING)
    else:
        line(im, tx_top, gy - HALF, gx - draw, gy, STRING)
        line(im, gx - draw, gy, tx_bot, gy + HALF, STRING)
    return im, {"nock": [gx - draw, gy] if draw else None, "tips": [[tx_top, gy - HALF], [tx_bot, gy + HALF]]}


def sheet(state: str) -> np.ndarray:
    m, _ = master(state)
    cells = [rotsprite(m, k * STEP, GRIP) for k in range(ANGLES)]
    rows = [np.concatenate(cells[r * COLUMNS:(r + 1) * COLUMNS], axis=1) for r in range(ANGLES // COLUMNS)]
    return np.concatenate(rows, axis=0)


def cell(state_sheet: np.ndarray, k: int) -> np.ndarray:
    r, c = divmod(k % ANGLES, COLUMNS)
    return state_sheet[r * CELL:(r + 1) * CELL, c * CELL:(c + 1) * CELL]


def build() -> dict:
    info = {"cell": [CELL, CELL], "grip": list(GRIP), "angles": ANGLES, "step": STEP, "columns": COLUMNS, "states": {},
            "about": "Run 08 A2 spike: assets/wip/ranger_spike/bow_layer.py. angle 0 = aim forward, clockwise on screen; cell k = angle k * step"}
    for st in STATES:
        sh = sheet(st)
        Image.fromarray(sh, "RGBA").save(HERE / f"bow_{st}.png")
        _, meta = master(st)
        info["states"][st] = {"sheet": f"bow_{st}.png", **meta}
        a = sh[..., 3]
        assert set(np.unique(a).tolist()) <= {0, 255}, "alpha must be 0 or 255"
        print(f"{st}: {ANGLES} cells, sheet {sh.shape[1]}x{sh.shape[0]}")
    (HERE / "bow.json").write_text(json.dumps(info, indent=1), encoding="utf-8")
    return info


if __name__ == "__main__":
    build()
