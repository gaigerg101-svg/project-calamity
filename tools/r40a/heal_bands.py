"""Run 40 lane A, item 2: heal the joins left in the Snow's band pictures (docs/goal38/SNOW_AUDIT.md section 5: T16 the far ice cliff's hard edge, T18 the S2 far-band cut and the
mirrored V in the mid band, T2 the S1 mid band's interior seam; F3/F4 the Falls curtain's straight sides). Reads the pristine R38 pictures kept in art/wip/r40a/src/ and writes the
shaped (R38) bands in place, so it can run again. Every pixel it adds is an existing pixel of the same picture (palette-true), alpha 0/255.
  python tools/r40a/heal_bands.py"""
import math
import random
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "art" / "wip" / "r40a" / "src"
BAY = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], dtype=np.float32) / 16.0


def _h(i: int, s: int) -> float:
    return ((i * 73856093) ^ (s * 19349663) ^ 0x5bd1e995) % 10007 / 5003.5 - 1.0


def vn(x: float, cell: float, s: int) -> float:
    i = math.floor(x / cell)
    t = x / cell - i
    t = t * t * (3 - 2 * t)
    return _h(i, s) + (_h(i + 1, s) - _h(i, s)) * t


def lum(c) -> float:
    return 0.3 * float(c[0]) + 0.59 * float(c[1]) + 0.11 * float(c[2])


def far_ice_cliff(a: np.ndarray) -> int:
    """T16: the far ice cliff's left side is one straight 45-degree cut. Erode it into a ragged rock edge (4-34 px, ledges every 20-40 rows), the new edge's first 2 px the
    darkest pixel of the cliff nearby (a shadowed rim), sky behind."""
    al = a[..., 3] > 0
    n = 0
    for r in range(0, 300):
        idx = np.nonzero(al[r, 1420:2000])[0]
        if not len(idx):
            continue
        e = int(idx[0]) + 1420
        diag = 1751 - (r - 120)
        if abs(e - diag) > 3:
            continue
        ledge = (r // 29) % 2 == 0 and (r % 29) < 3
        d = int(round(15 + 11 * vn(r, 11.0, 1) + 6 * vn(r, 4.0, 2) + (8 if ledge else 0)))
        d = max(3, min(34, d))
        a[r, e:e + d, 3] = 0
        inner = a[r, e + d:e + d + 10, :3]
        if len(inner):
            dk = min(range(len(inner)), key=lambda k: lum(inner[k]))
            for k in (0, 1):
                if e + d + k < a.shape[1] and a[r, e + d + k, 3] > 0:
                    a[r, e + d + k, :3] = inner[dk]
        n += 1
    return n


def sink_columns(a: np.ndarray, x0: int, x1: int, depth: float, cell: float, seed: int, ramp: int = 40) -> None:
    """Each column of [x0, x1) slides DOWN by a smooth value-noise amount (0..depth, ramped to 0 at both ends): the skyline changes shape, the picture inside stays the same
    pixels (palette-true); the rows that open at the top are sky (alpha 0)."""
    h = a.shape[0]
    src = a.copy()
    for x in range(max(0, x0), min(a.shape[1], x1)):
        w = min(1.0, (x - x0) / float(ramp), (x1 - 1 - x) / float(ramp))
        sft = int(round(max(0.0, w) * depth * (0.5 + 0.35 * vn(x, cell, seed) + 0.15 * vn(x, cell / 3.0, seed + 1))))
        if sft <= 0:
            continue
        a[sft:, x] = src[:h - sft, x]
        a[:sft, x, 3] = 0


def seam_dither(a: np.ndarray, x: int, w: int = 8) -> None:
    """A vertical value seam between columns x and x+1 (two picture pieces meeting): the two sides are interleaved by an ordered dither over w px each way, each pixel
    taken from the other piece w+1 px across (so the textures run into each other); only where both pixels are opaque. Palette-true (only existing pixels move)."""
    src = a.copy()
    h, wd = a.shape[:2]
    for c in range(max(0, x - w + 1), min(wd, x + w + 1)):
        left = c <= x
        t = (c - (x - w)) / float(2 * w + 1)  # 0 far left .. 1 far right
        p_take = (t if left else (1.0 - t)) * 0.9  # the chance to take the other piece's pixel: highest at the seam
        oc = c + (w + 1) if left else c - (w + 1)
        if not (0 <= oc < wd):
            continue
        for r in range(h):
            if src[r, c, 3] == 0 or src[r, oc, 3] == 0:
                continue
            if BAY[r % 4, c % 4] < p_take:
                a[r, c] = src[r, oc]


def heal_trail() -> None:
    far = np.array(Image.open(SRC / "trail_far_r38.png").convert("RGBA"))
    n1 = far_ice_cliff(far)
    # T18's far plain top: NOT changed (a column slide broke the horizon glow's dither into vertical stripes; the dithered glow already softens that edge)
    Image.fromarray(far).save(ROOT / "art/arenas/snow/trail/far_r38.png", optimize=True)
    print("far: ice cliff rows", n1)
    mid = np.array(Image.open(SRC / "trail_mid_r38.png").convert("RGBA"))
    sink_columns(mid, 2451, 2451 + 330, 34.0, 37.0, 7)  # T18: the mirrored V (a mirror axis at x 2451, +-320 px): the right half's skyline sinks by its own profile
    for sx in (150, 306, 332, 343, 3161, 3593, 3788, 3872):  # T2 and the S2 end: vertical value seams (a luma step > 6 on 60-99 % of a column's rows, tools/r40a seam scan)
        seam_dither(mid, sx, 8)
    Image.fromarray(mid).save(ROOT / "art/arenas/snow/trail/mid_r38.png", optimize=True)
    print("mid: the V's right half re-skylined")


if __name__ == "__main__":
    heal_trail()
