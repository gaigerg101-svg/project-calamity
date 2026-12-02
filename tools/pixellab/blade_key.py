#!/usr/bin/env python3
"""blade_key: make a KEY pose with the blade re-aimed (Run 06, lane A, session 3, A2 sword).

    python -I tools/pixellab/blade_key.py src.png out.png --angle 45        # blade 45 degrees above horizontal (forward = 0, up = 90, down = -90)

Finds the blade of a 128x96 hero drawing (the longest connected run of steel pixels), removes it and draws a new one of the same length from the same hand
point, in the same steel colours, at the given angle (degrees, + up; the hero faces right). It is a KEY for the next PixelLab call (start / end frame): the
model fills in the arm and the body between two keys. Never used in the game directly. Nothing here runs in the game.
"""
from __future__ import annotations

import argparse
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import split_layers as sl  # noqa: E402


def components(mask: np.ndarray) -> list[list[tuple[int, int]]]:
    h, w = mask.shape
    seen = np.zeros_like(mask, dtype=bool)
    out: list[list[tuple[int, int]]] = []
    for y in range(h):
        for x in range(w):
            if mask[y, x] and not seen[y, x]:
                stack = [(y, x)]
                seen[y, x] = True
                comp = []
                while stack:
                    cy, cx = stack.pop()
                    comp.append((cy, cx))
                    for dy in (-1, 0, 1):
                        for dx in (-1, 0, 1):
                            ny, nx = cy + dy, cx + dx
                            if 0 <= ny < h and 0 <= nx < w and mask[ny, nx] and not seen[ny, nx]:
                                seen[ny, nx] = True
                                stack.append((ny, nx))
                out.append(comp)
    return out


def find_blade(cell: np.ndarray) -> tuple[list[tuple[int, int]], tuple[float, float], tuple[float, float]]:
    steel = sl.steel_mask(cell) & (cell[..., 3] > 127)
    comps = components(steel)
    if not comps:
        raise SystemExit("no blade found")
    best = max(comps, key=len)
    pts = np.array(best, dtype=float)  # (y, x)
    body = (cell[..., 3] > 127) & ~sl.steel_mask(cell)
    by, bx = np.where(body)
    cy, cx = float(by.mean()), float(bx.mean())
    # the two ends of the blade: the pair of points farthest apart; the pivot is the end nearer the body centre
    d0 = pts[np.argmax(((pts - pts.mean(axis=0)) ** 2).sum(axis=1))]
    d1 = pts[np.argmax(((pts - d0) ** 2).sum(axis=1))]
    e0 = pts[np.argmax(((pts - d1) ** 2).sum(axis=1))]
    ends = [d1, e0]
    ends.sort(key=lambda p: (p[0] - cy) ** 2 + (p[1] - cx) ** 2)
    pivot, tip = ends[0], ends[1]
    return best, (float(pivot[1]), float(pivot[0])), (float(tip[1]), float(tip[0]))


CLEAR_X: int | None = None
BLADE_RGB = (217, 203, 176)  # the blade colour of the long-sword state (a dashed 1 px line of cream pixels)


def blade_on_segment(cell: np.ndarray, pivot: tuple[float, float], tip: tuple[float, float], tol: float = 1.3) -> list[tuple[int, int]]:
    """Cream pixels within tol px of the segment pivot -> tip (the blade is dashed: connected components miss it)."""
    ys, xs = np.where(cell[..., 3] > 127)  # every opaque pixel on the segment: the dashed blade also has darker shading pixels
    px, py, tx, ty = pivot[0], pivot[1], tip[0], tip[1]
    vx, vy = tx - px, ty - py
    ln2 = max(vx * vx + vy * vy, 1e-6)
    out = []
    for x, y in zip(xs.tolist(), ys.tolist()):
        t = ((x - px) * vx + (y - py) * vy) / ln2
        if 0.06 <= t <= 1.08:
            d = abs((x - px) * vy - (y - py) * vx) / math.sqrt(ln2)
            if d <= tol:
                out.append((y, x))
    return out


def reaim(cell: np.ndarray, angle_deg: float, length_scale: float = 1.0, pivot: tuple[float, float] | None = None, tip: tuple[float, float] | None = None) -> np.ndarray:
    if pivot is not None and tip is not None:
        blade = blade_on_segment(cell, pivot, tip)
    else:
        blade, pivot, tip = find_blade(cell)
    out = cell.copy()
    shaft = BLADE_RGB
    bright = (244, 238, 224)
    for (y, x) in blade:
        out[y, x] = 0
    if CLEAR_X is not None:
        out[:, CLEAR_X:] = 0  # everything in front of the fist is blade in these drawings
    length = math.hypot(tip[0] - pivot[0], tip[1] - pivot[1]) * length_scale
    a = math.radians(angle_deg)
    nx, ny = pivot[0] + length * math.cos(a), pivot[1] - length * math.sin(a)
    n = int(round(max(abs(nx - pivot[0]), abs(ny - pivot[1]), 1)))
    h, w = out.shape[:2]
    for k in range(n + 1):
        px, py = int(round(pivot[0] + (nx - pivot[0]) * k / n)), int(round(pivot[1] + (ny - pivot[1]) * k / n))
        if 0 <= py < h and 0 <= px < w:
            out[py, px] = (*(bright if k >= n - 1 else shaft), 255)
    print(f"blade pivot ({pivot[0]:.0f},{pivot[1]:.0f}) tip ({tip[0]:.0f},{tip[1]:.0f}) length {length:.0f} -> angle {angle_deg}")
    return out


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("src")
    ap.add_argument("out")
    ap.add_argument("--angle", type=float, required=True)
    ap.add_argument("--scale", type=float, default=1.0)
    ap.add_argument("--clear-x", type=int, default=None, help="erase every pixel at this x and further right before drawing the new blade")
    ap.add_argument("--pivot", help="x,y of the hand end of the blade (cell px)")
    ap.add_argument("--tip", help="x,y of the far end of the blade")
    a = ap.parse_args()
    global CLEAR_X
    CLEAR_X = a.clear_x
    cell = np.array(Image.open(a.src).convert("RGBA"))
    pv = tuple(float(v) for v in a.pivot.split(",")) if a.pivot else None
    tp = tuple(float(v) for v in a.tip.split(",")) if a.tip else None
    Image.fromarray(reaim(cell, a.angle, a.scale, pv, tp), "RGBA").save(a.out)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
