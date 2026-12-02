#!/usr/bin/env python3
"""Run 17 lane C: the Hall's play-layer pieces, drawn pixel by pixel in art/palette.json colours (1 px = 1 game px, alpha 0/255).
Shapes from GG's mock-ups 15 and 02 (the balcony with its balustrade and corbels, the chandelier on its chain, the pews, the lectern);
these stand in the play layer at 1 : 1, so they must be clean silhouettes, not converted paintings.

    python tools/r17c/hall_pieces.py        -> art/arenas/chamber/pieces/*.png
"""
from __future__ import annotations

from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "art/arenas/chamber/pieces"

C = {
    "ink": "#0b0912", "night": "#1a1526", "dusk": "#2e2742", "cloth_mid": "#4a4166", "lavender": "#766c98",
    "g1": "#13121c", "g2": "#1d1b29", "g3": "#292636", "g4": "#383345", "g5": "#4b4357", "g6": "#5f5465",
    "b8": "#5e6a90", "b9": "#767f9e", "b10": "#8f8aa0",
    "ld": "#3b221f", "lm": "#6b4230", "lt": "#9c6a42", "ich": "#8a4410", "um2": "#bf5700", "um3": "#e8823a",
    "wine": "#5a1e2e", "f1": "#4e1030", "ferrum2": "#9a1d3c", "verd": "#2c545b", "verd2": "#3b666a",
}


def rgb(name: str) -> tuple[int, int, int, int]:
    h = C[name].lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255)


class Canvas:
    def __init__(self, w: int, h: int) -> None:
        self.im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        self.p = self.im.load()
        self.w = w
        self.h = h

    def px(self, x: int, y: int, c: str) -> None:
        if 0 <= x < self.w and 0 <= y < self.h:
            self.p[x, y] = rgb(c)

    def rect(self, x: int, y: int, w: int, h: int, c: str) -> None:
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                self.px(xx, yy, c)

    def hline(self, x0: int, x1: int, y: int, c: str) -> None:
        for x in range(x0, x1):
            self.px(x, y, c)

    def save(self, name: str) -> None:
        OUT.mkdir(parents=True, exist_ok=True)
        self.im.save(OUT / f"{name}.png")


def balcony(w: int, name: str, wall_left: bool = True) -> None:
    """A balcony seen from the side: balustrade (24 px) on a slab (10 px) on corbels (14 px). The walk line is y 24 (the slab's top)."""
    bh, sh, ch = 24, 10, 16
    c = Canvas(w, bh + sh + ch)
    # balustrade: top rail, vase balusters every 9 px, bottom rail; the moon lights it from the upper left
    c.rect(0, 0, w, 4, "g5")
    c.hline(0, w, 0, "lavender")
    c.hline(0, w, 3, "g3")
    c.rect(0, bh - 3, w, 3, "g4")
    c.hline(0, w, bh - 3, "g5")
    for x in range(4, w - 3, 9):
        for y in range(4, bh - 3):
            t = y - 4
            half = 1 if t in (0, 1, 8, 9, 15, 16) else (2 if 3 <= t <= 6 or 11 <= t <= 13 else 1)
            for dx in range(-half, half + 1):
                c.px(x + dx, y, "g5" if dx < 0 else ("g4" if dx == 0 else "g3"))
            if half == 2:
                c.px(x - 2, y, "g6")
    # piers at both ends of the balustrade and every 72 px
    piers = [0, w - 6] + list(range(72, w - 40, 72))
    for x in piers:
        c.rect(x, -0 + 0, 6, bh, "g4")
        c.rect(x, 0, 1, bh, "g6")
        c.rect(x + 5, 0, 1, bh, "g3")
        c.hline(x, x + 6, 0, "lavender")
    # the slab
    y0 = bh
    c.rect(0, y0, w, sh, "g4")
    c.hline(0, w, y0, "lavender")
    c.hline(0, w, y0 + 1, "g6")
    c.hline(0, w, y0 + sh - 2, "g3")
    c.hline(0, w, y0 + sh - 1, "g2")
    for x in range(30, w, 40):
        c.rect(x, y0 + 2, 1, sh - 4, "g3")
    # a moulding line under it, then the corbels
    y1 = y0 + sh
    c.hline(2, w - 2, y1, "g3")
    for x in list(range(10 if wall_left else 6, w - 10, 44)) + [w - 14]:
        for t in range(ch - 1):
            half = max(1, 6 - t // 2)
            for dx in range(-half, half + 1):
                col = "g5" if dx <= -half + 1 else ("g2" if dx >= half - 1 else "g3")
                c.px(x + dx, y1 + 1 + t, col)
        c.px(x, y1 + ch - 1, "g2")
    # the wall end it grows from
    if wall_left:
        c.rect(0, 0, 3, bh + sh + ch, "g3")
    else:
        c.rect(w - 3, 0, 3, bh + sh + ch, "g3")
    c.save(name)


def chandelier(name: str, fallen: bool = False) -> None:
    """The chandelier of mock-ups 02 and 15: a brass ring with candles, a verdigris crown, hung on 4 chains. 48 x 40. Fallen: 56 x 18, on its side,
    twisted, the candles out."""
    if not fallen:
        # Run 17 C self-critique 2 (next to 15's chandelier): edge-on it read as a candle bar. Now a hanging cone in two tiers like 15's: a
        # verdigris crown, a small upper ring, a big lower ring drawn as an ellipse (back arc dark, front arc lit), candles on both, amber
        # drops converging to a finial, and a plain steel hook ring under it (the grapple point). 72 x 72. Brass stays dim (never gold).
        import math
        c = Canvas(72, 72)
        cx = 36
        c.rect(cx - 3, 0, 6, 6, "verd")
        c.rect(cx - 3, 0, 2, 6, "verd2")
        c.px(cx, 0, "g6")
        c.rect(cx - 1, 6, 2, 52, "lm")
        c.rect(cx - 1, 6, 1, 52, "lt")

        def ring(ry: int, rx: int, rh: int, candles: int, front: str, back: str) -> None:
            for x in range(-rx, rx + 1):
                k = math.sqrt(max(0.0, 1.0 - (x / rx) ** 2))
                yt = ry - round(rh * k)
                yb = ry + round(rh * k)
                c.px(cx + x, yt, back)
                c.px(cx + x, yb, front)
                c.px(cx + x, yb + 1, "ld")
            for n in range(candles):
                a = math.pi * (n + 0.5) / candles
                x = round(math.cos(a) * rx * 0.92)
                y = ry + round(math.sin(a) * rh) - 7
                c.rect(cx + x, y, 2, 6, "b10")
                c.px(cx + x + 1, y, "b9")
                c.px(cx + x, y - 2, "um2")
                c.px(cx + x, y - 1, "um3")

        # arms: S-curves from the stem to the big ring
        for side in (-1, 1):
            for t in range(24):
                x = cx + side * round(30 * (t / 23.0) ** 0.8)
                y = 18 + t + round(3 * math.sin(t / 23.0 * math.pi))
                c.px(x, y, "lm")
                c.px(x, y + 1, "ld")
        ring(18, 13, 2, 3, "lt", "ld")
        ring(42, 33, 4, 7, "lt", "ld")
        # amber drops from the big ring's front arc, converging to a finial
        for n in range(9):
            x0 = cx - 28 + n * 7
            for t in range(10):
                x = x0 + round((cx - x0) * t / 14.0)
                c.px(x, 47 + t, "ich" if t % 3 else "um2")
        c.rect(cx - 2, 56, 4, 3, "lm")
        c.px(cx, 59, "ich")
        # the hook ring: 9 px, steel, lit on its upper left
        ring_px = [(-2, -4), (-1, -4), (0, -4), (1, -4), (2, -4), (-3, -3), (3, -3), (-4, -2), (4, -2), (-4, -1), (4, -1), (-4, 0), (4, 0),
                   (-4, 1), (4, 1), (-3, 2), (3, 2), (-2, 3), (-1, 3), (0, 3), (1, 3), (2, 3)]
        c.rect(cx - 1, 60, 2, 3, "g5")
        for (dx, dy) in ring_px:
            c.px(cx + dx, 67 + dy, "b10" if dx + dy < 0 else "lavender")
        c.save(name)
    else:
        # session 4 (the critic could not see it): 03's fallen chandelier: the big ring crushed and tilted on the floor, its crown broken
        # off, candles spilled, embers glowing in the wreck (dim amber), as big as the hanging one. 88 x 34
        import math
        c = Canvas(88, 34)
        cx, cy = 44, 22
        for x in range(4, 84):  # the heap of broken crystal, wax and wood under it, dark
            hgt = 6 - abs(x - 44) // 9
            for y in range(34 - max(1, hgt), 34):
                c.px(x, y, "g4" if (x + y) % 4 else "lm")
        for a in range(0, 360, 2):
            r = math.radians(a)
            x = cx + round(38 * math.cos(r))
            y = cy + round(9 * math.sin(r) - 4 * math.cos(r))
            front = math.sin(r) > 0
            c.px(x, y, "lt" if front else "lm")
            c.px(x, y + 1, "lm")
            c.px(x, y + 2, "ld")
            if front:
                c.px(x, y + 3, "ld")
        for k in range(10):  # the arms, bent up out of the wreck
            a = math.radians(200 + k * 14)
            for t in range(16):
                x = cx + round((38 - t * 1.6) * math.cos(a))
                y = cy + round(-t * 0.9 + 4 * math.sin(a))
                c.px(x, y, "lm" if t % 3 else "lt")
        for x in range(cx - 6, cx + 2):  # the crown, snapped, lying at the ring's middle
            for y in range(cy - 3, cy + 2):
                c.px(x, y, "verd" if (x + y) % 3 else "verd2")
        for (x, y) in ((14, 30), (25, 31), (61, 31), (72, 29), (50, 32), (33, 28)):
            c.rect(x, y, 3, 2, "b10")
            c.px(x + 3, y + 1, "ich")
        for (x, y) in ((20, 25), (31, 27), (55, 26), (66, 24), (44, 28), (38, 24), (60, 29)):
            c.px(x, y, "um2")
            c.px(x + 1, y, "um3")
            c.px(x, y + 1, "ich")
        c.save(name)


def chain(name: str, h: int = 256) -> None:
    c = Canvas(3, h)
    for y in range(h):
        if y % 4 < 2:
            c.px(1, y, "g5")
        else:
            c.px(0, y, "g4")
            c.px(2, y, "g3")
    c.save(name)


def pew(name: str, broken: bool = False) -> None:
    """A pew from the side (02): a tall back, a seat with a wine cushion, two legs. 36 x 22. Broken: snapped in the middle."""
    c = Canvas(36, 22)
    if not broken:
        c.rect(2, 0, 4, 22, "ld")
        c.rect(2, 0, 1, 22, "lm")
        c.rect(1, 0, 6, 2, "lm")
        c.rect(2, 10, 32, 3, "ld")
        c.hline(2, 34, 10, "lm")
        c.rect(6, 8, 27, 2, "wine")
        c.hline(6, 33, 8, "f1")
        c.rect(30, 13, 3, 9, "ld")
        c.rect(30, 13, 1, 9, "lm")
        c.rect(7, 13, 3, 9, "ld")
        c.rect(32, 4, 2, 6, "ld")
        c.px(32, 4, "lm")
    else:
        c.rect(2, 6, 4, 16, "ld")
        c.rect(2, 6, 1, 16, "lm")
        c.px(3, 5, "lm")
        c.px(5, 4, "ld")
        for x in range(2, 16):
            c.px(x, 12 + (x - 2) // 5, "ld")
            c.px(x, 11 + (x - 2) // 5, "lm")
        for x in range(19, 34):
            c.px(x, 19 - (x - 19) // 6, "ld")
        c.rect(30, 18, 3, 4, "ld")
        c.rect(8, 20, 9, 2, "wine")
        for x in (18, 22, 26):
            c.px(x, 21, "lm")
    c.save(name)


def lectern(name: str) -> None:
    """The lectern under the rose window: a stone shaft on a foot, a slanted desk, an open book. 20 x 34."""
    c = Canvas(20, 34)
    c.rect(4, 30, 12, 4, "g4")
    c.hline(4, 16, 30, "g6")
    c.rect(8, 10, 4, 20, "g4")
    c.rect(8, 10, 1, 20, "g6")
    c.rect(11, 10, 1, 20, "g2")
    for t in range(8):
        c.hline(2 + t // 2, 18 - 0, 9 - t // 2 + t // 2, "g4") if False else None
    for x in range(1, 19):
        y = 9 - (x - 1) // 4
        c.px(x, y, "g6")
        c.px(x, y + 1, "g4")
        c.px(x, y + 2, "g3")
    for x in range(3, 17):
        y = 7 - (x - 3) // 4
        c.px(x, y, "b9" if x % 7 else "b8")
    c.px(10, 4, "b10")
    c.save(name)


def floor(name: str, w: int = 1120, h: int = 64) -> None:
    """The Hall's floor under the walk line (02, 15): dark polished stone in 32 px slabs, a lit lip, the vertical streak reflections of
    the windows (a sparse ordered dither, low contrast), and 15's inlaid sigil kept dim brass (never glowing gold) in the middle."""
    c = Canvas(w, h)
    bayer = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
    for y in range(h):
        for x in range(w):
            col = "night" if y < 20 else ("g1" if y < 40 else "ink")
            c.px(x, y, col)
    c.hline(0, w, 0, "g5")
    c.hline(0, w, 1, "g3")
    for x in range(0, w, 32):
        for y in range(2, h):
            c.px(x + (y // 12) * 6 % 32, y, "g1")
    for y in range(12, h, 12):
        c.hline(0, w, y, "g1")
    # the windows' reflections: streaks under the lancets, fading down
    for sx in range(40, w, 96):
        for y in range(3, 38):
            dens = max(0, 5 - y // 8)
            for x in range(sx, sx + 10):
                if bayer[(y % 4) * 4 + (x % 4)] < dens:
                    c.px(x, y, "dusk" if y > 14 else "g4")
    # the sigil (15): a flattened ring, an inner ring and a diamond star, inlaid brass (lt/lm, never gold), wide enough to read in play
    cx, cy = w // 2, 10
    for (rx, ry, col) in ((96, 8, "lt"), (88, 7, "lm"), (52, 4, "lt")):
        for x in range(-rx, rx + 1):
            t = x / float(rx)
            dy = round(ry * (1 - t * t) ** 0.5)
            c.px(cx + x, cy - dy, col)
            c.px(cx + x, cy + dy, col if abs(x) > 2 else "lm")
    for x in range(-40, 41):
        dy = round(6 * (1 - abs(x) / 40.0))
        c.px(cx + x, cy - dy, "lm")
        c.px(cx + x, cy + dy, "lm")
    for y in range(cy - 7, cy + 8):
        c.px(cx, y, "lt")
    for (dx, dy) in ((-1, 0), (1, 0), (0, -1), (0, 1), (0, 0)):
        c.px(cx + dx, cy + dy, "ich")
    c.save(name)


def banner(name: str, w: int = 16, h: int = 44) -> None:
    """15's crimson banner with its sigil, kept dark (wine, ferrum_1, one ferrum_2 edge; the sigil dim brass): never danger crimson."""
    c = Canvas(w, h)
    c.rect(0, 0, w, 2, "lm")
    c.px(0, 0, "lt")
    for y in range(2, h):
        for x in range(1, w - 1):
            cut = y > h - 8 and abs(x - (w - 1) / 2.0) < (y - (h - 8)) * 0.9
            if cut:
                continue
            col = "wine"
            if x == 1:
                col = "f1"
            elif x == w - 2:
                col = "f1"
            elif x == 2:
                col = "ferrum2"
            c.px(x, y, col)
    cx = w // 2
    for y in range(10, 24):
        c.px(cx, y, "lm")
    for x in range(cx - 4, cx + 4):
        c.px(x, 15, "lm")
    c.px(cx, 9, "ich")
    for (dx, dy) in ((-2, 12), (2, 12), (-2, 19), (2, 19)):
        c.px(cx + dx, dy, "ld")
    c.save(name)


def candelabrum(name: str) -> None:
    """15's standing candelabrum: a brass shaft on a tripod foot, three arms, three candles with small dim-amber flames. 16 x 44."""
    c = Canvas(16, 44)
    for y in range(14, 40):
        c.px(7, y, "lt" if y % 9 else "lm")
        c.px(8, y, "lm")
    for x in range(2, 14):
        c.px(x, 40 + abs(x - 7) // 3, "lm")
    c.rect(5, 41, 6, 3, "ld")
    c.px(5, 41, "lt")
    for x in range(1, 15):
        c.px(x, 14 + abs(x - 7.5) // 4, "lt" if x < 8 else "lm")
    for x in (1, 7, 13):
        c.rect(x, 8, 2, 6, "b10")
        c.px(x + 1, 8, "b9")
        c.px(x, 6, "um2")
        c.px(x, 7, "um3")
        c.px(x + 1, 7, "um2")
    c.save(name)


def main() -> None:
    candelabrum("candelabrum")
    banner("banner")
    floor("hall_floor")
    balcony(192, "balcony_t1")
    balcony(128, "balcony_t2")
    balcony(144, "balcony_r", wall_left=False)
    chandelier("chandelier")
    chandelier("chandelier_down", fallen=True)
    chain("chain")
    pew("pew")
    pew("pew_broken", broken=True)
    lectern("lectern")
    print("pieces ->", OUT)


if __name__ == "__main__":
    main()
