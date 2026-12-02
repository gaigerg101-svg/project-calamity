#!/usr/bin/env python3
"""Run 36 lane L item 2 (LIGHT_RULES.md L5): the Forest's and the Deep's FOREGROUND band, which Run 30 left empty (fg_r30.png has 0 opaque pixels).

Dark leaf clumps along the top of the view with hanging vines, a few thin strands that reach down far enough to pass in front of the hero's head for
a moment (never a wall: gaps of 260-520 px between clumps, strands 1-2 px wide, nothing near the walk line), drawn by code in our own palette
(art/palette.json hollow ramp) with a 1 px pale rim on the lit (upper) edge and a Bayer-dithered underside. Pure pixel art: alpha is 0 or 255,
nothing is traced from any image, nothing scales. Same size as fg.png (6880 x 720: the layer scrolls at 1.5; row 680 is the walk line).

  python tools/r36/l_make_fg.py        # writes art/arenas/forest/fg_r36.png and prints the pieces
"""
from __future__ import annotations

from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "art" / "arenas" / "forest" / "fg_r36.png"
W, H = 6880, 720
TOP = 345  # layer row of the top of the view when the camera stands on the walk line (world y ~ -15): clumps hang from here
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]])
BODY = (7, 14, 21)        # #070e15 palette hollow_0: the darkest
BODY2 = (12, 24, 35)      # #0c1823 hollow_1
RIM = (42, 85, 96)        # a pale teal rim, one step above the far trunks (it is dimmed with the picture by DarkGlow)
RIM2 = (28, 58, 68)


def main() -> None:
    from PIL import ImageDraw
    rng = np.random.default_rng(3611)
    m = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(m)
    tone = np.zeros((H, W), dtype=np.uint8)
    pieces: list[tuple[int, int, int]] = []

    def frond(x0: float, y0: float, ang: float, length: float, droop: float, lmax: float) -> None:
        """A drooping fern frond: an arching spine with paired leaflets that are longest at the middle (pinnate)."""
        dx, dy = np.cos(ang), np.sin(ang)
        pts = []
        n = max(8, int(length / 2.2))
        for i in range(n + 1):
            tt = i / n
            pts.append((x0 + dx * length * tt, y0 + dy * length * tt + droop * length * tt * tt))
        d.line(pts, fill=255, width=1)
        for i in range(2, n, 1):
            tt = i / n
            px, py = pts[i]
            qx, qy = pts[min(i + 1, n)]
            sx, sy = qx - px, qy - py
            nrm = max(0.001, (sx * sx + sy * sy) ** 0.5)
            sx, sy = sx / nrm, sy / nrm
            ll = lmax * (np.sin(np.pi * min(1.0, tt * 1.05)) ** 0.7) + 1.0
            for side in (-1, 1):
                # a leaflet leaves the spine at ~55 deg toward the tip and droops
                ox = (-sy * side * 0.85 + sx * 0.5) * ll
                oy = (sx * side * 0.85 + sy * 0.5) * ll + ll * 0.35
                d.line([(px, py), (px + ox, py + oy)], fill=255, width=1)

    def leaf(x0: float, y0: float, ang: float, length: float, wid: float, droop: float) -> None:
        """A broad drooping leaf blade: a lens along an arching spine (width sin-shaped, a notch near the tip), filled."""
        dx, dy = np.cos(ang), np.sin(ang)
        n = max(10, int(length / 2))
        left, right = [], []
        for i in range(n + 1):
            tt = i / n
            cx = x0 + dx * length * tt
            cy = y0 + dy * length * tt + droop * length * tt * tt
            tx = dx
            ty = dy + 2 * droop * tt
            nn = max(0.001, (tx * tx + ty * ty) ** 0.5)
            wv = wid * 0.5 * (np.sin(np.pi * tt) ** 0.75) * (0.9 if i % 5 else 0.7)  # a serrated edge: every 5th step cut in
            left.append((cx - ty / nn * wv, cy + tx / nn * wv))
            right.append((cx + ty / nn * wv, cy - tx / nn * wv))
        d.polygon(left + right[::-1], fill=255)

    def limb(x0: float, y0: float, x1: float, y1: float, w0: float, w1: float) -> None:
        """A tapering branch: a polygon with a ragged lower edge."""
        n = 14
        top, bot = [], []
        for i in range(n + 1):
            tt = i / n
            cx = x0 + (x1 - x0) * tt
            cy = y0 + (y1 - y0) * tt + rng.normal(0, 1.0)
            w = w0 + (w1 - w0) * tt
            top.append((cx, cy - w * 0.5))
            bot.append((cx, cy + w * 0.5 + rng.normal(0, 0.8)))
        d.polygon(top + bot[::-1], fill=255)

    def vine(x: float, y: float, length: int, tufts: bool) -> None:
        px = x
        for i in range(length):
            px += rng.normal(0, 0.18)
            d.point((int(round(px)), int(y + i)), fill=255)
            if tufts and i % 11 == 6 and i < length - 8:
                s = 1 if rng.random() < 0.5 else -1
                d.line([(px, y + i), (px + s * rng.integers(3, 7), y + i + rng.integers(2, 5))], fill=255, width=1)
        d.ellipse([px - 1.5, y + length - 1, px + 1.5, y + length + 2], fill=255)  # a drip bud at the end

    x = 90
    k = 0
    while x < W - 420:
        w = int(rng.integers(200, 380))
        # the limb the clump hangs from: leaves the top edge and slopes, with fronds drooping from along it
        y0 = TOP - 14 + int(rng.integers(-4, 6))
        slope = float(rng.uniform(-0.12, 0.2))
        # a screen with enemies on high ledges (the Forest's climb world x 1960-2640, the Deep's canopy 2400-3860; the layer scrolls at 1.5, so layer x
        # = 1.5 x world x) gets only hairline vines: a front band never hides a tell (LIGHT_RULES L5)
        calm = 2940 <= x + w / 2 <= 5800
        if not calm:
            limb(x, y0, x + w, y0 + slope * w, 26.0, 7.0)
        nf = 0 if calm else int(rng.integers(7, 12))
        for j in range(nf):
            fx = x + w * (0.1 + 0.85 * rng.random())
            fy = y0 + slope * (fx - x)
            side = 1 if rng.random() < 0.5 else -1
            ang = np.pi / 2 + side * float(rng.uniform(0.15, 0.85))
            if rng.random() < 0.55:
                leaf(fx, fy + 2, ang, float(rng.uniform(46, 96)), float(rng.uniform(11, 22)), float(rng.uniform(0.3, 0.8)))
            else:
                frond(fx, fy + 2, ang, float(rng.uniform(46, 96)), float(rng.uniform(0.2, 0.6)), float(rng.uniform(9, 15)))
        for _ in range(int(rng.integers(2, 4)) if calm else int(rng.integers(4, 8))):
            vine(x + w * float(rng.uniform(0.05, 0.95)), y0 + 8, int(rng.integers(30, 130)), True)
        if k % 3 == 1:  # one long thin strand that passes in front of the hero's head (world y ~ 270): a moment, never a wall
            vx = x + w * float(rng.uniform(0.3, 0.7))
            vine(vx, y0 + 4, int(rng.integers(270, 305)), True)
            pieces.append((int(vx), y0, 1))
        pieces.append((x, w, 0))
        x += w + int(rng.integers(180, 420))
        k += 1
    solid = np.array(m) > 0
    tone[solid] = 1
    # a second, deeper tone on a few clumps' lower halves is not needed: one dark body, the rim does the shape

    img = np.zeros((H, W, 4), dtype=np.uint8)
    yy, xx = np.mgrid[0:H, 0:W]
    above = np.zeros_like(solid)
    above[1:, :] = solid[:-1, :]
    below = np.zeros_like(solid)
    below[:-1, :] = solid[1:, :]
    top_edge = solid & ~above               # the lit upper edge
    under = solid & ~below                  # the underside
    col = np.zeros((H, W, 3), dtype=np.uint8)
    col[:] = BODY
    col[tone == 2] = BODY2
    # a pale rim on the upper edge, and a dithered 2 px underside of body2 (so the clump's belly is not one flat slab)
    col[top_edge] = RIM
    just_below_edge = np.zeros_like(solid)
    just_below_edge[1:, :] = top_edge[:-1, :] & solid[1:, :]
    col[just_below_edge & (BAYER[yy % 4, xx % 4] < 6)] = RIM2
    belly = under | (np.zeros_like(solid))
    belly2 = np.zeros_like(solid)
    belly2[1:, :] = belly[:-1, :] & solid[1:, :]
    col[(belly | belly2) & (BAYER[yy % 4, xx % 4] < 8) & ~top_edge] = BODY2
    img[..., :3] = col
    img[..., 3] = np.where(solid, 255, 0)
    # no lone pixels: a solid pixel with no solid 4-neighbour goes
    nb = np.zeros_like(solid, dtype=int)
    nb[1:, :] += solid[:-1, :]
    nb[:-1, :] += solid[1:, :]
    nb[:, 1:] += solid[:, :-1]
    nb[:, :-1] += solid[:, 1:]
    img[solid & (nb == 0), 3] = 0
    Image.fromarray(img, "RGBA").save(OUT)
    print("wrote", OUT, "opaque px", int((img[..., 3] > 0).sum()), "pieces", len(pieces))


if __name__ == "__main__":
    main()
