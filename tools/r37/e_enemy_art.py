#!/usr/bin/env python3
"""Run 37 lane E: the Snow's enemy sheets. ONE PixelLab drawing per enemy (create_image_pro, 64 px, material named: wool + ice, stone + ice, bronze + iron, frost + mist), the clips made here
from it by pixel moves (a lean, a shear, a crumble, a dithered fade) and colour swaps (the tell = the crimson ramp, never gold: gold is the parry). Palette-snapped, alpha 0 / 255.
  python tools/r37/e_enemy_art.py pilgrim|warden|bell|wisp|cub     # assets/wip/r37_enemies/<..>.png -> assets/enemies/snow/<id>/<id>.png + .json (+ proofs/r37/e/en_<id>_x3.png)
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
from e_leopard_art import snap_keep, CRIMSON, DIM, de_gold  # noqa: E402

WIP = os.path.join(ROOT, "assets", "wip", "r37_enemies")
OUT = os.path.join(ROOT, "assets", "enemies", "snow")
PROOF = os.path.join(ROOT, "proofs", "r37", "e")
CELL = 64
AMBER = [(0x8A, 0x44, 0x10), (0xE0, 0x8A, 0x14), (0xF2, 0xA9, 0x3B), (0xFF, 0xC8, 0x90)]
CYAN_RED = [(0x5A, 0x1E, 0x2E), (0xE0, 0x31, 0x4A), (0xFF, 0x5A, 0x5A), (0xFF, 0xC8, 0x90)]
EYE_RED = [(0xE0, 0x31, 0x4A), (0xFF, 0x5A, 0x5A)]
ICE = [(0x3A, 0x5A, 0x80), (0x6A, 0x94, 0xB8), (0x9C, 0xC4, 0xDE), (0xC4, 0xE0, 0xEE), (0xE8, 0xF4, 0xFA)]  # the Snow's ice ramp
DUSK = [(0x1E, 0x28, 0x44), (0x2E, 0x42, 0x68), (0x4A, 0x6A, 0x98), (0x7A, 0xA0, 0xC8), (0xB8, 0xD8, 0xEE)]
KEEP = [tuple(c) for c in CRIMSON] + [tuple(c) for c in AMBER] + [tuple(c) for c in CYAN_RED] + ICE + DUSK + EYE_RED


def load(name: str, mirror: bool = False) -> np.ndarray:
    im = Image.open(os.path.join(WIP, name + ".png")).convert("RGBA")
    if mirror:
        im = im.transpose(Image.FLIP_LEFT_RIGHT)
    a = np.array(im)
    a[a[..., 3] < 128] = 0
    a[a[..., 3] >= 128, 3] = 255
    return a


def bbox(a: np.ndarray) -> tuple[int, int, int, int]:
    ys, xs = np.nonzero(a[..., 3] > 0)
    return int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())


def shift(a: np.ndarray, dx: int, dy: int) -> np.ndarray:
    out = np.zeros_like(a)
    h, w = a.shape[:2]
    ys = slice(max(0, dy), min(h, h + dy))
    yd = slice(max(0, -dy), min(h, h - dy))
    xs = slice(max(0, dx), min(w, w + dx))
    xd = slice(max(0, -dx), min(w, w - dx))
    out[ys, xs] = a[yd, xd]
    return out


def shift_rows(a: np.ndarray, y0: int, y1: int, dx: int, dy: int = 0) -> np.ndarray:
    """Only the rows [y0, y1) move (a leg that steps, a cloak that sways); the rest stays."""
    part = a.copy()
    part[:y0] = 0
    part[y1:] = 0
    rest = a.copy()
    rest[y0:y1] = 0
    moved = shift(part, dx, dy)
    out = rest.copy()
    m = moved[..., 3] > 0
    out[m] = moved[m]
    return out


def move_mask(a: np.ndarray, mask: np.ndarray, dx: int, dy: int, behind: bool = True) -> np.ndarray:
    """The pixels in `mask` move by (dx, dy); the others stay and (behind) are drawn over them."""
    part = np.zeros_like(a)
    part[mask] = a[mask]
    rest = a.copy()
    rest[mask] = 0
    moved = shift(part, dx, dy)
    out = moved.copy()
    m = rest[..., 3] > 0
    if behind:
        out[m] = rest[m]
    else:
        mm = (moved[..., 3] == 0) & m
        out[mm] = rest[mm]
    return out


def shear(a: np.ndarray, mask: np.ndarray, y_top: int, y_bot: int, amp: float) -> np.ndarray:
    """The masked part swings like a pendulum hung at y_top: each row moves by amp * (y - y_top) / (y_bot - y_top), whole pixels."""
    part = np.zeros_like(a)
    part[mask] = a[mask]
    rest = a.copy()
    rest[mask] = 0
    out = np.zeros_like(a)
    h, w = a.shape[:2]
    for y in range(h):
        k = (y - y_top) / max(1.0, float(y_bot - y_top))
        dx = int(round(amp * max(0.0, k)))
        row = np.roll(part[y], dx, axis=0)
        if dx > 0:
            row[:dx] = 0
        elif dx < 0:
            row[dx:] = 0
        out[y] = row
    m = rest[..., 3] > 0
    mm = (out[..., 3] == 0) & m
    res = out.copy()
    res[mm] = rest[mm]
    return res


def lum(a: np.ndarray) -> np.ndarray:
    return 0.3 * a[..., 0].astype(float) + 0.59 * a[..., 1].astype(float) + 0.11 * a[..., 2].astype(float)


def recolor(a: np.ndarray, mask: np.ndarray, ramp: list[tuple[int, int, int]]) -> np.ndarray:
    out = a.copy()
    ys, xs = np.nonzero(mask)
    if len(ys) == 0:
        return out
    L = lum(a)
    lo, hi = float(L[mask].min()), float(L[mask].max())
    for y, x in zip(ys, xs):
        k = (L[y, x] - lo) / max(hi - lo, 1.0)
        out[y, x, :3] = ramp[min(len(ramp) - 1, int(k * len(ramp)))]
    return out


def fade(a: np.ndarray, k: float) -> np.ndarray:
    bayer = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0
    out = a.copy()
    for y in range(a.shape[0]):
        for x in range(a.shape[1]):
            if a[y, x, 3] and bayer[y % 4, x % 4] < k:
                out[y, x] = (0, 0, 0, 0)
    return out


def dilate(a: np.ndarray, mask: np.ndarray, col: tuple[int, int, int]) -> np.ndarray:
    out = a.copy()
    h, w = mask.shape
    for y, x in zip(*np.nonzero(mask)):
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            yy, xx = y + dy, x + dx
            if 0 <= yy < h and 0 <= xx < w and not a[yy, xx, 3]:
                out[yy, xx] = (*col, 255)
    return out


def amber_mask(a: np.ndarray) -> np.ndarray:
    r, g, b = a[..., 0].astype(int), a[..., 1].astype(int), a[..., 2].astype(int)
    return (a[..., 3] > 0) & (r > 170) & (g > 80) & (g < 215) & (b < 120) & (r > g + 25)


def cyan_mask(a: np.ndarray) -> np.ndarray:
    """The wisp's eyes: saturated cyan pixels that sit in the dark of the hood (>= 3 of their 8 neighbours dark), not the pale body."""
    r, g, b = a[..., 0].astype(int), a[..., 1].astype(int), a[..., 2].astype(int)
    cyan = (a[..., 3] > 0) & (g > 175) & (b > 190) & (r < 150) & (b - r > 70)
    dark = (a[..., 3] > 0) & (lum(a) < 70)
    pad = np.pad(dark, 1)
    n = np.zeros(dark.shape, int)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            if dy or dx:
                n += pad[1 + dy:1 + dy + dark.shape[0], 1 + dx:1 + dx + dark.shape[1]]
    return cyan & (n >= 3)


def hood_cracks(a: np.ndarray, eyes: np.ndarray) -> np.ndarray:
    """Thin amber forking cracks over the hood's dark face (only on its dark pixels), grown from beside the eyes."""
    from e_leopard_art import grow_cracks
    dark = (a[..., 3] > 0) & (lum(a) < 60) & ~eyes
    if dark.sum() < 12:
        return a
    probe = np.zeros_like(a)
    probe[dark] = a[dark]
    ys, xs = np.nonzero(eyes)
    cy, cx = (float(ys.mean()), float(xs.mean())) if len(ys) else (float(np.nonzero(dark)[0].mean()), float(np.nonzero(dark)[1].mean()))
    dy_, dx_ = np.nonzero(dark)
    k = int(np.argmin((dy_ - (cy + 5.0)) ** 2 + (dx_ - cx) ** 2))
    old = np.zeros(dark.shape, bool)
    old[dy_[k], dx_[k]] = True  # the root: the dark pixel just under the eyes
    grown = np.array(grow_cracks(Image.fromarray(probe, "RGBA"), old, [(0x8A, 0x44, 0x10), (0xE0, 0x8A, 0x14), (0xFF, 0xB4, 0x30)], 3, 1))
    changed = dark & (np.abs(grown[..., :3].astype(int) - probe[..., :3].astype(int)).sum(-1) > 0)
    out = a.copy()
    out[changed] = grown[changed]
    return out



# ------------------------------------------------------------------ the five
def pilgrim() -> tuple[list[tuple[str, list[np.ndarray], dict]], tuple[int, int]]:
    base = load("pilgrim_base", mirror=True)  # PixelLab drew him facing left: the sheet faces right
    x0, y0, x1, y1 = bbox(base)
    # the slab is the Snow's ice, pale blue (the palette snap made it mint): its light pixels go onto the ice ramp by luminance
    slab = (base[..., 3] > 0) & (base[..., 2] >= 190) & (base[..., 1] >= 150) & (lum(base) > 150)
    slab[:, :34] = False
    base = recolor(base, slab, ICE)
    eyes = amber_mask(base)
    ice = (base[..., 3] > 0) & (base[..., 2] >= 200) & (base[..., 1] >= 190) & (base[..., 0] >= 150)  # the slab's glints and highlights
    clips = []
    clips.append(("idle", [base, shift(base, 0, 1)], {"fps": 3, "loop": True}))
    walk = []
    for k, (dl, dy) in enumerate([(1, 0), (0, -1), (-1, 0), (0, -1)]):
        f = shift_rows(base, y1 - 14, y1 + 1, dl)
        walk.append(shift(f, 0, dy))
    clips.append(("walk", walk, {"fps": 6, "loop": True}))
    tell = []
    for k, (dx, lvl) in enumerate([(0, 0), (-1, 1), (-2, 2), (-2, 3), (-3, 3)]):
        f = shift(base, dx, 0)
        em = amber_mask(f)
        if lvl >= 1:
            f = recolor(f, em, CYAN_RED)
        if lvl >= 2:
            im = (f[..., 3] > 0) & (f[..., 2] >= 200) & (f[..., 1] >= 190) & (f[..., 0] >= 150)
            im[:, :40] = False  # the slab only (the right of the drawing): the hood's snow stays white
            im[:20] = False
            f = recolor(f, im, CRIMSON)
        tell.append(f)
    clips.append(("tell", tell, {"fps": 8, "loop": False}))
    atk = []
    for dx in (3, 7, 7):
        f = shift(base, dx, 0)
        f = recolor(f, amber_mask(f), CYAN_RED)
        atk.append(f)
    clips.append(("attack", atk, {"fps": 8, "loop": False}))
    clips.append(("hurt", [shift(base, -1, 0), shift(base, 1, 1)], {"fps": 12, "loop": False}))
    death = []
    for k, (dx, dy, f) in enumerate([(0, 0, 0.0), (0, 1, 0.0), (1, 3, 0.15), (2, 6, 0.35), (3, 10, 0.6), (3, 14, 0.85)]):
        death.append(fade(shift(base, dx, dy), f))
    clips.append(("death", death, {"fps": 8, "loop": False}))
    return clips, (CELL // 2, y1 + 1)


def warden() -> tuple[list[tuple[str, list[np.ndarray], dict]], tuple[int, int]]:
    """The Cairn Warden: stacked flat dusk-blue stones with rime ice, a cold Ichor seam between the middle slabs that is its HEART. Everything is the one drawing (PixelLab, `create_image_pro`):
    the seam glows crimson in the tell and opens (the stones above lift a few px, the gap lit from inside) when it fires and in the recovery (the open heart); it crumbles when it dies."""
    base = load("warden_cairn")
    x0, y0, x1, y1 = bbox(base)
    frost = (base[..., 3] > 0) & (base[..., 2] >= 190) & (base[..., 1] >= 180) & (lum(base) > 165)
    base = recolor(base, frost, ICE[1:])  # the rime is the Snow's ice ramp (pale blue), not mint
    am = amber_mask(base)
    ys, xs = np.nonzero(am)
    sy = int(np.median(ys))  # the seam's row
    xa, xb = int(xs.min()) - 1, int(xs.max()) + 1
    GLOW = {"amber": [(0x6A, 0x2E, 0x10), (0xE0, 0x8A, 0x14), (0xFF, 0xB4, 0x30)], "crimson": [(0x6A, 0x12, 0x24), (0xE0, 0x31, 0x4A), (0xFF, 0x5A, 0x5A)], "hot": [(0xE0, 0x31, 0x4A), (0xFF, 0x5A, 0x5A), (0xFF, 0xD8, 0xC0)]}

    def seam_colour(a: np.ndarray, ramp: list[tuple[int, int, int]]) -> np.ndarray:
        return recolor(a, amber_mask(a), ramp)

    def opened(a: np.ndarray, gap: int, ramp: list[tuple[int, int, int]], dx: int = 0) -> np.ndarray:
        """The stones above the seam lift by `gap` px; the gap is lit from inside in `ramp` (dark rim, bright body, a hot line in the middle)."""
        if gap <= 0:
            return shift(seam_colour(a, ramp), dx, 0)
        up = np.zeros_like(a)
        up[:sy] = a[:sy]
        lo = a.copy()
        lo[:sy] = 0
        out = shift(lo, 0, 0)
        moved = shift(up, 0, -gap)
        m = moved[..., 3] > 0
        out[m] = moved[m]
        for yy in range(sy - gap + 1, sy + 1):
            for xx in range(xa, xb + 1):
                if out[yy, xx, 3] == 0 or amber_mask(out[yy:yy + 1, xx:xx + 1])[0, 0] or (moved[yy, xx, 3] == 0 and lo[yy, xx, 3] == 0):
                    k = 1 if (yy - (sy - gap + 1)) in range(max(0, gap // 2 - 1), gap // 2 + 1) else 0
                    out[yy, xx] = (*ramp[2 if k else 1], 255) if gap >= 2 else (*ramp[1], 255)
        top = sy - gap
        for xx in range(xa, xb + 1):
            if out[top, xx, 3] != 0:
                out[top, xx, :3] = ramp[0]
        return shift(out, dx, 0)

    clips = []
    clips.append(("idle", [seam_colour(base, GLOW["amber"]), seam_colour(base, [(0x8A, 0x44, 0x10), (0xF2, 0xA9, 0x3B), (0xFF, 0xD0, 0x70)])], {"fps": 2, "loop": True}))
    tell = []
    for k, (gap, ramp, dx) in enumerate([(0, "amber", 0), (0, "crimson", 0), (1, "crimson", 0), (1, "crimson", 1), (2, "crimson", 0), (2, "hot", 1)]):
        tell.append(opened(base, gap, GLOW[ramp], dx))
    clips.append(("tell", tell, {"fps": 7, "loop": False}))
    clips.append(("attack", [opened(base, 3, GLOW["hot"], -1), opened(base, 3, GLOW["hot"], 0)], {"fps": 8, "loop": False}))
    clips.append(("open", [opened(base, 4, GLOW["amber"]), opened(base, 3, GLOW["amber"])], {"fps": 3, "loop": True}))
    clips.append(("hurt", [shift(seam_colour(base, GLOW["amber"]), -1, 0), shift(seam_colour(base, GLOW["amber"]), 1, 0)], {"fps": 12, "loop": False}))
    death = []
    h = base.shape[0]
    for k in range(6):
        out = np.zeros_like(base)
        for (ya, yb, g, sp) in ((0, 22, 3.6, 2.0), (22, 42, 2.0, 1.0), (42, h, 0.6, 0.3)):
            part = np.zeros_like(base)
            part[ya:yb] = base[ya:yb]
            moved = shift(part, int(round(sp * k * (1 if ya == 0 else (-1 if ya == 22 else 0)))), int(round(g * k * k * 0.5)))
            m = moved[..., 3] > 0
            out[m] = moved[m]
        death.append(fade(out, [0, 0, 0.1, 0.3, 0.55, 0.85][k]))
    clips.append(("death", death, {"fps": 8, "loop": False}))
    return clips, (CELL // 2, y1 + 1)


def bell() -> tuple[list[tuple[str, list[np.ndarray], dict]], tuple[int, int]]:
    base = load("bell_base")
    x0, y0, x1, y1 = bbox(base)
    r, g, b = base[..., 0].astype(int), base[..., 1].astype(int), base[..., 2].astype(int)
    bellm = (base[..., 3] > 0) & (np.arange(base.shape[0])[:, None] > y0 + 14) & (np.arange(base.shape[1])[None, :] >= 16) & (np.arange(base.shape[1])[None, :] <= 47) & (np.arange(base.shape[0])[:, None] < y1 - 8)
    # the bell hangs from the frame's top bar; the clapper hangs inside
    top = y0 + 12
    bot = y1 - 6
    rim = amber_mask(base)
    clips = []
    clips.append(("idle", [base, shear(base, bellm, top, bot, 1.0)], {"fps": 2, "loop": True}))
    tell = []
    for k, (amp, lvl) in enumerate([(0.0, 0), (1.5, 1), (3.0, 2), (-3.0, 2), (4.0, 3), (-4.0, 3)]):
        f = shear(base, bellm, top, bot, amp)
        if lvl >= 1:
            f = recolor(f, amber_mask(f), CYAN_RED)
        if lvl >= 2:
            f = dilate(f, amber_mask(f), CYAN_RED[0])
        if lvl >= 3:
            f = dilate(f, amber_mask(f), CYAN_RED[1])
        tell.append(f)
    clips.append(("tell", tell, {"fps": 9, "loop": False}))
    atk = []
    for amp in (-5.0, 3.0, -1.0):
        f = shear(base, bellm, top, bot, amp)
        f = recolor(f, amber_mask(f), CYAN_RED)
        atk.append(dilate(f, amber_mask(f), CYAN_RED[1]))
    clips.append(("attack", atk, {"fps": 10, "loop": False}))
    clips.append(("hurt", [shear(base, bellm, top, bot, -2.0), shear(base, bellm, top, bot, 2.0)], {"fps": 12, "loop": False}))
    death = []
    for k, (dy, f) in enumerate([(0, 0.0), (2, 0.0), (6, 0.15), (11, 0.4), (14, 0.7)]):
        p = move_mask(base, bellm, (k % 2) * 2 - 1, dy)
        death.append(fade(p, f))
    clips.append(("death", death, {"fps": 8, "loop": False}))
    return clips, (CELL // 2, y1 + 1)


def wisp() -> tuple[list[tuple[str, list[np.ndarray], dict]], tuple[int, int]]:
    base = load("wisp_base")
    x0, y0, x1, y1 = bbox(base)
    eyes = cyan_mask(base)
    eyes[y0 + 26:] = False  # the eyes are in the hood (the tatters' edges are not)
    # a spirit of this world, not a white ghost: the body goes onto a dusk-blue frost ramp, and the dark of the hood is cracked with amber (the dead god's Ichor in it)
    body = (base[..., 3] > 0) & (lum(base) > 95) & ~eyes
    base = recolor(base, body, DUSK)
    base = hood_cracks(base, eyes)
    clips = []
    idle = []
    for k, (dy, dl) in enumerate([(0, 1), (-1, 0), (-1, -1), (0, 0)]):
        f = shift_rows(base, y0 + 36, y1 + 1, dl)
        idle.append(shift(f, 0, dy))
    clips.append(("idle", idle, {"fps": 5, "loop": True}))
    tell = []
    for k, (dx, dy, lvl) in enumerate([(0, 0, 0), (-1, -1, 1), (-2, -1, 2), (-3, -2, 3), (-3, -2, 3)]):
        f = shift(base, dx, dy)
        em = cyan_mask(f)
        em[y0 + 26 + 3:] = False
        # the eyes are a few pixels: grow them, then colour them
        if lvl >= 1:
            f = recolor(f, em, EYE_RED)
        if lvl >= 2:
            f = dilate(f, (f[..., 3] > 0) & (f[..., 0] > 200) & (f[..., 1] < 140), CYAN_RED[0])
        tell.append(f)
    clips.append(("tell", tell, {"fps": 8, "loop": False}))
    atk = []
    for dx in (3, 1):
        f = shift(base, dx, 0)
        em2 = cyan_mask(f)
        em2[y0 + 26 + 3:] = False
        atk.append(recolor(f, em2, EYE_RED))
    clips.append(("attack", atk, {"fps": 8, "loop": False}))
    clips.append(("hurt", [shift(base, -2, 0), shift(base, 1, -1)], {"fps": 12, "loop": False}))
    death = [fade(shift(base, 0, -k * 2), [0.0, 0.15, 0.35, 0.6, 0.8, 0.95][k]) for k in range(6)]
    clips.append(("death", death, {"fps": 8, "loop": False}))
    return clips, (CELL // 2, y1 + 1)


def cub() -> tuple[list[tuple[str, list[np.ndarray], dict]], tuple[int, int]]:
    """Rimefang's cub: PixelLab drew a lanky young cub (big head, big paws, a short tail; our Rimefang as the identity reference, 2 calls); the several trotting poses are the walk, the long stride is the pounce, the low-headed one is the crouch."""
    from e_leopard_art import recrack  # the cracks as Rimefang's: organic forking, not the stick figure
    f = {i: np.array(recrack(Image.fromarray(load(f"cubn_{i}"), "RGBA"), 7, 1)) for i in (0, 4, 5, 6, 7, 8)}
    x0, y0, x1, y1 = bbox(f[4])
    clips = []
    clips.append(("idle", [f[4], f[0]], {"fps": 3, "loop": True}))
    clips.append(("walk", [f[4], f[8], f[6], f[0]], {"fps": 9, "loop": True}))
    tell = []
    for k, (dy, lvl) in enumerate([(0, 0), (1, 1), (2, 2), (3, 3), (3, 3)]):
        t = shift(f[8], 0, dy)
        am = amber_mask(t)
        if lvl >= 1:
            t = recolor(t, am, CYAN_RED)
        if lvl >= 2:
            t = dilate(t, amber_mask(t), CYAN_RED[0])
        tell.append(t)
    clips.append(("tell", tell, {"fps": 8, "loop": False}))
    atk = [f[7], shift(f[7], 1, -1)]
    clips.append(("attack", [recolor(a, amber_mask(a), CYAN_RED) for a in atk], {"fps": 8, "loop": False}))
    clips.append(("hurt", [shift(f[4], -2, 0), shift(f[4], 1, 1)], {"fps": 12, "loop": False}))
    death = [fade(shift(f[4], k, k * 2), [0.0, 0.1, 0.3, 0.55, 0.8, 0.95][k]) for k in range(6)]
    clips.append(("death", death, {"fps": 8, "loop": False}))
    return clips, (48, y1 + 1)


def build(eid: str) -> None:
    fn = {"pilgrim": pilgrim, "warden": warden, "bell": bell, "wisp": wisp, "cub": cub}[eid]
    clips, anchor = fn()
    cw, ch = {"cub": (96, 64)}.get(eid, (64, 64))
    rows = len(clips)
    wmax = max(len(c[1]) for c in clips)
    sheet = Image.new("RGBA", (wmax * cw, rows * ch), (0, 0, 0, 0))
    meta: dict = {"cell": [cw, ch], "anchor": list(anchor), "clips": {}, "_about": f"Run 37 lane E: snow_{eid}, tools/r37/e_enemy_art.py (one PixelLab drawing, the clips made from it)"}
    for r, (name, frames, opt) in enumerate(clips):
        for i, f in enumerate(frames):
            im = snap_keep(Image.fromarray(f, "RGBA"), KEEP) if eid not in ("wisp", "warden") else Image.fromarray(f, "RGBA")
            im = de_gold(im)  # gold is the parry's colour only (the palette snap's #ffc934 / #fff08a become the Ichor's own amber)
            sheet.alpha_composite(im, (i * cw, r * ch))
        meta["clips"][name] = {"row": r, "frames": len(frames), "fps": opt["fps"], "loop": opt["loop"]}
    out = os.path.join(OUT, eid)
    os.makedirs(out, exist_ok=True)
    sheet.save(os.path.join(out, f"{eid}.png"))
    with open(os.path.join(out, f"{eid}.json"), "w", newline="\n") as fh:
        json.dump(meta, fh, indent=1)
    os.makedirs(PROOF, exist_ok=True)
    big = sheet.resize((sheet.width * 3, sheet.height * 3), Image.NEAREST)
    bg = Image.new("RGBA", big.size, (28, 36, 64, 255))
    bg.alpha_composite(big)
    bg.save(os.path.join(PROOF, f"en_{eid}_x3.png"))
    print("wrote", out, sheet.size, "clips", [(c[0], len(c[1])) for c in clips])


if __name__ == "__main__":
    for e in (sys.argv[1:] or ["pilgrim", "warden", "bell", "wisp", "cub"]):
        build(e)
