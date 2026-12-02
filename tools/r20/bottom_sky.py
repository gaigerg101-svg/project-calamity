#!/usr/bin/env python3
"""Run 20 lead (lane D): the Bottom's skies without the flat stripes (the brief: "the spare's dawn: replace the flat stripe with real
clouds and light breaking through"). Run 19's skies are hard horizontal bands (no dither on purpose: lane B's whole-frame 2x shots
turn dither into dot blocks). Here every band edge becomes thin interlocking streaks (stratus wisps: runs 12-90 px long, 1-2 px tall,
each band reaching into its neighbour), and the sun variant gets light breaking through: wedges of a step-lighter band colour fanning
down from the sun between the clouds. Still whole pixels, palette colours only, alpha 255. Reads the CURRENT sky (keeps the clouds).

    python tools/r20/bottom_sky.py      art/arenas/bottom/<dawn|storm|sun>/00_sky.png (backups in _to_delete/r20_lead_old/)
"""
from __future__ import annotations

import math
import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r18"))
import kit  # noqa: E402

SUNX, SUNY = 494, 256  ## the sun disc (02_sun.png at stage 380,128 + its centre 98,85) in the sky picture's frame (x -16, y -43)
BAK = ROOT / "_to_delete" / "r20_lead_old"


def band_rows(a: np.ndarray) -> list[tuple[int, tuple]]:
    """Per row, the commonest colour (the band); returns [(row, colour)] for rows where the band changes."""
    out: list[tuple[int, tuple]] = []
    prev = None
    for y in range(a.shape[0]):
        vals, counts = np.unique(a[y, :, :3], axis=0, return_counts=True)
        col = tuple(int(v) for v in vals[int(np.argmax(counts))])
        if prev is not None and col != prev and counts.max() > a.shape[1] * 0.35:
            out.append((y, col))
        if counts.max() > a.shape[1] * 0.35:
            prev = col
    return out


def streak(a: np.ndarray, rng: random.Random) -> np.ndarray:
    b = a.copy()
    h, w = a.shape[:2]
    edges = band_rows(a)
    for y, below in edges:
        above = tuple(int(v) for v in a[y - 1, w // 2, :3])
        # only touch background pixels (the band colours), never the clouds
        def is_bg(x: int, yy: int, col: tuple) -> bool:
            return 0 <= yy < h and tuple(int(v) for v in a[yy, x, :3]) == col
        for direction, col_from, col_into in ((-1, below, above), (1, above, below)):
            x = rng.randint(-40, 0)
            while x < w:
                run = rng.randint(12, 90)
                gap = rng.randint(10, 70)
                depth = rng.choice((1, 1, 2, 2, 3))
                for d in range(depth):
                    yy = y + direction * (d + 1) if direction > 0 else y - (d + 1)
                    yy = y + d if direction > 0 else y - 1 - d
                    taper = d * rng.randint(3, 9)
                    for xx in range(max(0, x + taper), min(w, x + run - taper)):
                        if is_bg(xx, yy, col_into):
                            b[yy, xx, :3] = col_from
                x += run + gap
    return b


def rays(a: np.ndarray, sun: tuple[int, int], rng: random.Random) -> np.ndarray:
    """Light breaking through: 5 thin wedges fanning down and out from the sun, one palette step lighter than the band under them."""
    b = a.copy()
    h, w = a.shape[:2]
    pal = np.array(kit.palette_cols(), np.float32)
    lum = pal @ np.array([0.3, 0.5, 0.2], np.float32)
    lighter: dict[tuple, tuple] = {}

    def up(col: tuple) -> tuple:
        if col not in lighter:
            l0 = float(np.dot(np.array(col, np.float32), [0.3, 0.5, 0.2]))
            d = np.abs(pal - np.array(col, np.float32)).sum(1) + np.where(lum > l0 + 6, 0, 1e6)
            d += np.maximum(0, lum - l0 - 40) * 4  # one step, not a jump
            lighter[col] = tuple(int(v) for v in pal[int(np.argmin(d))])
        return lighter[col]
    sx, sy = sun
    for ang in (-62, -38, -14, 12, 36, 58):
        a0 = math.radians(90 + ang + rng.uniform(-4, 4))
        half = math.radians(rng.uniform(2.2, 3.6))
        for y in range(sy + 18, h):
            for x in range(w):
                t = math.atan2(y - sy, x - sx)
                if abs(t - a0) < half * (1.0 - (y - sy) / (h * 1.6)):
                    col = tuple(int(v) for v in a[y, x, :3])
                    # only on the sky's flat bands (skip clouds: they change colour within 2 px)
                    if x + 2 < w and tuple(int(v) for v in a[y, x + 2, :3]) == col and tuple(int(v) for v in a[y, x - 2, :3]) == col:
                        b[y, x, :3] = up(col)
    return b


def main() -> None:
    BAK.mkdir(parents=True, exist_ok=True)
    out = ROOT / "proofs" / "r20" / "lead"
    for v in ("dawn", "storm", "sun"):
        p = ROOT / "art" / "arenas" / "bottom" / v / "00_sky.png"
        src = BAK / f"bottom_{v}_00_sky.png"
        im = Image.open(src if src.exists() else p).convert("RGBA")
        # (the Build 1 critic: "a flat black band across the top of the close shots"): a dark storm bank across the top rows, its
        # underside lit a step by the dawn below (PixelLab text-only cloud pieces, snapped, darkened per variant)
        bank = kit.snap(kit.load_piece("pl_cloud_storm"), gain={"dawn": 0.55, "storm": 0.42, "sun": 0.62}[v])
        bank2 = kit.snap(kit.load_piece("pl_cloud_bank"), gain={"dawn": 0.5, "storm": 0.38, "sun": 0.58}[v]).transpose(Image.FLIP_TOP_BOTTOM)
        top = Image.new("RGBA", im.size, (0, 0, 0, 0))
        for x0 in range(-60, im.width, 300):
            top.alpha_composite(bank2, (x0, -bank2.height + 70))
        for x0 in range(80, im.width, 360):
            top.alpha_composite(bank, (x0, -bank.height + 52))
        im = im.copy()
        im.alpha_composite(top)
        a = np.asarray(im).copy()
        rng = random.Random(2020 + len(v))
        a = streak(a, rng)
        if v == "sun":
            a = rays(a, (SUNX, SUNY), rng)  # the sun disc's centre in the sky picture (02_sun.png sits there)
        if a.shape[0] == 300:
            vals, counts = np.unique(a[-1].reshape(-1, 4), axis=0, return_counts=True)
            band = vals[int(np.argmax(counts))]  # the horizon band's own colour (repeating the last row drew clouds as columns)
            a = np.concatenate([a, np.tile(band, (90, a.shape[1], 1)).astype(a.dtype)], 0)
        Image.fromarray(a, "RGBA").save(p)
        kit.record(p, "tools/r19/ending_world.py + tools/r20/bottom_sky.py (band edges as streaks, sun rays)", ["code: the shared sky"])
        print(v, p.relative_to(ROOT), a.shape)


if __name__ == "__main__":
    main()
