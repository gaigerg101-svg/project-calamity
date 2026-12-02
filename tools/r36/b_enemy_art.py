#!/usr/bin/env python3
"""Run 36 lane B: enemy sheets from ONE PixelLab drawing each (pixflux, our Mawroot art as the forced palette), the clips made here from that drawing by pixel moves
(a sway, a swell, a lean, a sag, a dithered fade): few drawings, the motion from the move (rule D1's spirit for enemies). Palette-snapped (art/palette.json master + extended),
alpha 0 / 255, the glow recoloured to the amber / crimson ramp (never gold: gold is the parry).

  python tools/r36/b_enemy_art.py lantern_bloom      # assets/wip/r36_enemies/lantern_bloom_base.png -> assets/enemies/forest/lantern_bloom/lantern_bloom.png + .json
"""
from __future__ import annotations

import json
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools", "r36"))
from b_serpent_art import snap_to_palette  # noqa: E402

AMBER = [(0x8A, 0x44, 0x10), (0xE0, 0x8A, 0x14), (0xF2, 0xA9, 0x3B), (0xFF, 0xC8, 0x90)]
CRIMSON = [(0x5A, 0x1E, 0x2E), (0xE0, 0x31, 0x4A), (0xFF, 0x7A, 0x66), (0xFF, 0xC8, 0x90)]
DARK = [(0x3B, 0x22, 0x1F), (0x6B, 0x42, 0x30), (0x7A, 0x3F, 0x48), (0x9C, 0x6A, 0x42)]
CELL = 64


def glow_mask(a: np.ndarray) -> np.ndarray:
    r, g, b = a[..., 0].astype(int), a[..., 1].astype(int), a[..., 2].astype(int)
    return (a[..., 3] > 0) & (((r > 170) & (g > 90) & (b < 150)) | ((r > 220) & (g > 200)))


def ramp_of(level: float) -> list[tuple[int, int, int]]:
    """0 = amber at rest .. 1 = crimson-hot (the tell), the ramp's own four steps."""
    return CRIMSON if level > 0.5 else AMBER


def recolor(a: np.ndarray, mask: np.ndarray, ramp: list[tuple[int, int, int]]) -> np.ndarray:
    out = a.copy()
    ys, xs = np.nonzero(mask)
    for y, x in zip(ys, xs):
        lum = 0.3 * a[y, x, 0] + 0.59 * a[y, x, 1] + 0.11 * a[y, x, 2]
        i = 0 if lum < 150 else (1 if lum < 190 else (2 if lum < 225 else 3))
        out[y, x, :3] = ramp[i]
    return out


def shift_upper(a: np.ndarray, split: int, dx: int, dy: int) -> np.ndarray:
    """The part of the drawing above row `split` moves by (dx, dy); the rest stays (a stalk that sways, a bulb that rises)."""
    out = np.zeros_like(a)
    out[split:] = a[split:]
    h, w = a.shape[:2]
    for y in range(split):
        for x in range(w):
            if a[y, x, 3]:
                ny, nx = y + dy, x + dx
                if 0 <= ny < h and 0 <= nx < w and not out[ny, nx, 3]:
                    out[ny, nx] = a[y, x]
    return out


def dilate(a: np.ndarray, mask: np.ndarray, col: tuple[int, int, int]) -> np.ndarray:
    out = a.copy()
    h, w = mask.shape
    for y in range(h):
        for x in range(w):
            if not mask[y, x]:
                continue
            for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                yy, xx = y + dy, x + dx
                if 0 <= yy < h and 0 <= xx < w and not a[yy, xx, 3]:
                    out[yy, xx] = (*col, 255)
    return out


def fade(a: np.ndarray, k: float) -> np.ndarray:
    """An ordered-dither fade: k 0..1 of the pixels go (a 4 x 4 Bayer step), alpha stays 0 / 255."""
    bayer = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0
    out = a.copy()
    for y in range(a.shape[0]):
        for x in range(a.shape[1]):
            if a[y, x, 3] and bayer[y % 4, x % 4] < k:
                out[y, x] = (0, 0, 0, 0)
    return out


def lantern_bloom(base: Image.Image) -> tuple[list[tuple[str, list[np.ndarray], dict]], tuple[int, int]]:
    a0 = np.array(base.convert("RGBA"))
    a0[a0[..., 3] < 128] = 0
    a0[a0[..., 3] >= 128, 3] = 255
    ys, xs = np.nonzero(a0[..., 3] > 0)
    bottom = int(ys.max())
    gm = glow_mask(a0)
    gys, _ = np.nonzero(gm)
    split = int(gys.max()) + 5  # below the bulb: the stalk stays, the bulb and leaves sway
    rest = recolor(a0, gm, AMBER)
    clips: list[tuple[str, list[np.ndarray], dict]] = []
    # idle: a slow sway, the glow pulsing
    idle: list[np.ndarray] = []
    for k, dx in enumerate([0, 1, 0, -1]):
        f = shift_upper(rest, split, dx, 0)
        if k % 2 == 1:
            f = dilate(f, glow_mask(f), AMBER[0])
        idle.append(f)
    clips.append(("idle", idle, {"fps": 4, "loop": True}))
    # tell: the bulb rises and swells and goes crimson-hot (a red tell; the room adds the rim)
    tell: list[np.ndarray] = []
    for k, (dy, lvl) in enumerate([(0, 0.0), (-1, 0.2), (-1, 0.45), (-2, 0.6), (-2, 0.8), (-2, 1.0)]):
        f = shift_upper(a0, split, 0, dy)
        f = recolor(f, glow_mask(f), ramp_of(lvl))
        if k >= 3:
            f = dilate(f, glow_mask(f), ramp_of(lvl)[1])
        if k >= 5:
            f = dilate(f, glow_mask(f), ramp_of(lvl)[0])
        tell.append(f)
    clips.append(("tell", tell, {"fps": 10, "loop": False}))
    # attack: it leans toward the target and the bulb is spent
    atk: list[np.ndarray] = []
    for dx in (2, 3):
        f = shift_upper(a0, split, dx, 1)
        f = recolor(f, glow_mask(f), DARK)
        atk.append(f)
    clips.append(("attack", atk, {"fps": 8, "loop": False}))
    hurt = [shift_upper(rest, split, -1, 1), shift_upper(rest, split, 1, 0)]
    clips.append(("hurt", hurt, {"fps": 12, "loop": False}))
    death: list[np.ndarray] = []
    for k, dy in enumerate([1, 3, 5, 7]):
        f = shift_upper(a0, split, -k, dy)
        f = recolor(f, glow_mask(f), DARK)
        death.append(fade(f, [0.0, 0.0, 0.25, 0.5][k]))
    clips.append(("death", death, {"fps": 8, "loop": False}))
    return clips, (CELL // 2, bottom + 1)


def build(eid: str) -> None:
    src = os.path.join(ROOT, "assets", "wip", "r36_enemies", f"{eid}_base.png")
    base = Image.open(src).convert("RGBA")
    clips, anchor = {"lantern_bloom": lantern_bloom}[eid](base)
    rows = len(clips)
    wmax = max(len(c[1]) for c in clips)
    sheet = Image.new("RGBA", (wmax * CELL, rows * CELL), (0, 0, 0, 0))
    meta: dict = {"cell": [CELL, CELL], "anchor": list(anchor), "clips": {}, "_about": f"Run 36 lane B: {eid}, tools/r36/b_enemy_art.py (one PixelLab drawing, the clips made from it)"}
    for r, (name, frames, opt) in enumerate(clips):
        for i, f in enumerate(frames):
            im = snap_to_palette(Image.fromarray(f, "RGBA"))
            sheet.alpha_composite(im, (i * CELL, r * CELL))
        meta["clips"][name] = {"row": r, "frames": len(frames), "fps": opt["fps"], "loop": opt["loop"]}
    out = os.path.join(ROOT, "assets", "enemies", "forest", eid)
    os.makedirs(out, exist_ok=True)
    sheet.save(os.path.join(out, f"{eid}.png"))
    with open(os.path.join(out, f"{eid}.json"), "w", newline="\n") as fh:
        json.dump(meta, fh, indent=1)
    proof = os.path.join(ROOT, "proofs", "r36", "b")
    os.makedirs(proof, exist_ok=True)
    big = sheet.resize((sheet.width * 3, sheet.height * 3), Image.NEAREST)
    bg = Image.new("RGBA", big.size, (40, 44, 52, 255))
    bg.alpha_composite(big)
    bg.save(os.path.join(proof, f"{eid}_contact_x3.png"))
    print("wrote", out)


if __name__ == "__main__":
    build(sys.argv[1] if len(sys.argv) > 1 else "lantern_bloom")
