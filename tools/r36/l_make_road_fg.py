#!/usr/bin/env python3
"""Run 36 lane L item 6 (the Gorge Road, the lead's weakest #1: "a flat hazy mid band, the ground a flat strip, no near layer"): the road's FRONT band.
Dark conifer boughs hanging from the top of the view (a limb with drooping needle sprays and a few thin hanging strands), in the road's dusk navy with a pale rim on the lit
upper edges, drawn by code (alpha 0 / 255, our own palette, nothing traced). 2176 x 440 = StorySpace's front-strip size for a 1.2x parallax in the 1920 px room
(plate = 640 + 1.2 x (room_w - 640)). Clumps have 240-520 px gaps; nothing hangs lower than world y 250 (the hero's head is at ~272): a front band never hides him or a tell.

  python tools/r36/l_make_road_fg.py        # writes art/arenas/road/fg_r36.png
"""
from __future__ import annotations

from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "art" / "arenas" / "road" / "fg_r36.png"
W, H = 2176, 440
BODY = (11, 14, 28)
BODY2 = (16, 20, 38)
RIM = (58, 70, 108)
RIM2 = (38, 46, 78)
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]])


def main() -> None:
    rng = np.random.default_rng(7114)
    m = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(m)

    def spray(x0: float, y0: float, ang: float, length: float, droop: float) -> None:
        """A conifer bough: a broad drooping blade (a lens along an arching spine, the edge serrated like needle tips), filled: bold silhouettes, not a hatch."""
        dx, dy = np.cos(ang), np.sin(ang)
        n = max(10, int(length / 2))
        wid = float(rng.uniform(10, 18))
        left, right = [], []
        for i in range(n + 1):
            tt = i / n
            cx = x0 + dx * length * tt
            cy = y0 + dy * length * tt + droop * length * tt * tt
            tx, ty = dx, dy + 2 * droop * tt
            nn = max(0.001, (tx * tx + ty * ty) ** 0.5)
            wv = wid * 0.5 * (np.sin(np.pi * tt) ** 0.7) * (0.92 if i % 3 else 0.62)  # needle-tip serration
            left.append((cx - ty / nn * wv, cy + tx / nn * wv))
            right.append((cx + ty / nn * wv, cy - tx / nn * wv))
        d.polygon(left + right[::-1], fill=255)

    def limb(x0: float, y0: float, x1: float, y1: float, w0: float, w1: float) -> None:
        n = 16
        top, bot = [], []
        for i in range(n + 1):
            t = i / n
            cx, cy = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t + rng.normal(0, 0.9)
            w = w0 + (w1 - w0) * t
            top.append((cx, cy - w * 0.5))
            bot.append((cx, cy + w * 0.5 + rng.normal(0, 0.7)))
        d.polygon(top + bot[::-1], fill=255)

    def strand(x: float, y: float, length: int) -> None:
        px = x
        for i in range(length):
            px += rng.normal(0, 0.16)
            d.point((int(round(px)), int(y + i)), fill=255)
            if i % 12 == 7:
                s = 1 if rng.random() < 0.5 else -1
                d.line([(px, y + i), (px + s * rng.integers(3, 6), y + i + rng.integers(3, 6))], fill=255, width=1)

    x = 40
    k = 0
    while x < W - 300:
        w = int(rng.integers(220, 420))
        y0 = -8 + int(rng.integers(-3, 6))
        slope = float(rng.uniform(0.0, 0.18))
        limb(x, y0, x + w, y0 + slope * w, 22.0, 6.0)
        for j in range(int(rng.integers(4, 7))):
            fx = x + w * (0.08 + 0.88 * rng.random())
            fy = y0 + slope * (fx - x) + 4
            ang = np.pi / 2 + (1 if rng.random() < 0.5 else -1) * float(rng.uniform(0.2, 0.9))
            spray(fx, fy, ang, float(rng.uniform(40, 96)), float(rng.uniform(0.25, 0.7)))
        for _ in range(int(rng.integers(2, 5))):
            strand(x + w * float(rng.uniform(0.1, 0.9)), y0 + 10, int(rng.integers(40, 150)))
        x += w + int(rng.integers(240, 520))
        k += 1
    solid = np.array(m) > 0
    solid[250:, :] = False  # nothing hangs below world y 250
    img = np.zeros((H, W, 4), dtype=np.uint8)
    yy, xx = np.mgrid[0:H, 0:W]
    above = np.zeros_like(solid)
    above[1:, :] = solid[:-1, :]
    below = np.zeros_like(solid)
    below[:-1, :] = solid[1:, :]
    top_edge = solid & ~above
    col = np.zeros((H, W, 3), dtype=np.uint8)
    col[:] = BODY
    col[(BAYER[yy % 4, xx % 4] < 5) & solid] = BODY2
    col[top_edge] = RIM
    col[np.roll(top_edge, 1, axis=0) & solid & (BAYER[yy % 4, xx % 4] < 6)] = RIM2
    img[..., :3] = col
    img[..., 3] = np.where(solid, 255, 0)
    nb = np.zeros_like(solid, dtype=int)
    nb[1:, :] += solid[:-1, :]
    nb[:-1, :] += solid[1:, :]
    nb[:, 1:] += solid[:, :-1]
    nb[:, :-1] += solid[:, 1:]
    img[solid & (nb == 0), 3] = 0
    Image.fromarray(img, "RGBA").save(OUT)
    print("wrote", OUT, "opaque px", int((img[..., 3] > 0).sum()))


if __name__ == "__main__":
    main()
