#!/usr/bin/env python3
"""Run 17 lane C: the Cloister's (`ledge`) play-layer pieces, pixel art in art/palette.json colours (1 px = 1 game px, alpha 0/255),
drawn to mock-ups 16 and 04: the arcaded walkway (its pale ashlar deck and the arches hanging under it), the balustrade behind the
fighters, the lanterns on posts, the statues on plinths, the broken flying-buttress arch with the ring hanging from it.

    python tools/r17c/cloister_pieces.py        -> art/arenas/ledge/pieces/*.png
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from hall_pieces import Canvas  # noqa: E402
import hall_pieces  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
hall_pieces.OUT = ROOT / "art/arenas/ledge/pieces"
hall_pieces.C.update({"b6": "#394572", "b7": "#4a577f", "d4": "#50467f", "d5": "#685b94", "y5": "#5b3d6e", "y3": "#31244f"})


def deck(name: str) -> None:
    """One 64 px tile of the walkway (16, 04): a pale ashlar deck 32 px thick lit from above, a moulding, and under it the arcade's arches
    (40 px) with dark openings (the cloud below shows through as near-black). The deck's top line is y 0."""
    c = Canvas(64, 72)
    for y in range(32):
        for x in range(64):
            col = "g5"
            if y == 0:
                col = "lavender"
            elif y == 1:
                col = "g6"
            elif y in (12, 24) or (x % 32 == (0 if y < 12 else 16) and 1 < y < 31 and y not in (12, 24)):
                col = "g3"
            elif y > 28:
                col = "g3"
            elif y > 24:
                col = "g4"
            c.px(x, y, col)
    # a moulding, then the arches: two per tile, 32 px apart, pointed, piers between
    c.hline(0, 64, 32, "g6")
    c.hline(0, 64, 33, "g4")
    for bay in (0, 32):
        cx = bay + 16
        for y in range(34, 72):
            for x in range(bay, bay + 32):
                dx = abs(x - cx)
                inside = dx < 12 and (y - 40) * 2 >= (dx * dx) // 6
                if inside:
                    c.px(x, y, "ink" if y > 44 else "night")
                else:
                    c.px(x, y, "g4" if dx > 14 else ("g5" if x < cx else "g3"))
        c.px(cx, 39, "g6")
    c.save(name)


def balustrade(name: str) -> None:
    """A 36 px tile of the balustrade that stands on the walkway behind the fighters (22 px)."""
    c = Canvas(36, 22)
    c.rect(0, 0, 36, 3, "g5")
    c.hline(0, 36, 0, "lavender")
    c.rect(0, 19, 36, 3, "g4")
    c.hline(0, 36, 19, "g5")
    for x in (4, 13, 22, 31):
        for y in range(3, 19):
            t = y - 3
            half = 2 if 3 <= t <= 6 or 10 <= t <= 12 else 1
            for dx in range(-half, half + 1):
                c.px(x + dx, y, "g5" if dx < 0 else ("g4" if dx == 0 else "g3"))
    c.save(name)


def stub(name: str) -> None:
    """A broken balustrade stub: a pier snapped at a slant."""
    c = Canvas(10, 16)
    for y in range(16):
        for x in range(10):
            if y >= 6 - x // 2:
                c.px(x, y, "g5" if x < 2 else ("g3" if x > 7 else "g4"))
    c.save(name)


def lantern(name: str) -> None:
    """An Ichor lantern on an iron post (16): a cage, a dim amber flame (world Ichor, never gold). 10 x 34."""
    c = Canvas(10, 34)
    c.rect(4, 12, 2, 22, "g2")
    c.px(4, 12, "g4")
    c.rect(1, 2, 8, 9, "ld")
    c.rect(2, 3, 6, 7, "ich")
    c.rect(3, 4, 4, 5, "um2")
    c.px(4, 5, "um3")
    c.px(5, 5, "um3")
    c.rect(1, 0, 8, 2, "g3")
    c.px(4, 0, "g5")
    c.hline(1, 9, 10, "g3")
    for y in (3, 6, 9):
        c.hline(2, 8, y, "ld")
    c.save(name)


def plinth(name: str) -> None:
    """A statue on its plinth (04, 11, 16): the plinth (24 x 26) is a low platform; the robed figure stands on it, behind the fighters."""
    c = Canvas(24, 82)
    pb = 82
    for y in range(pb - 26, pb):
        for x in range(24):
            col = "g4"
            if y == pb - 26:
                col = "lavender" if x < 12 else "g6"
            elif x < 2:
                col = "g6"
            elif x > 20:
                col = "g2"
            elif y in (pb - 22, pb - 5):
                col = "g3"
            c.px(x, y, col)
    sx = 12
    top = pb - 26 - 54
    for y in range(top, pb - 26):
        k = y - top
        if k < 8:
            half = [2, 3, 3, 4, 4, 4, 3, 3][k]
        elif k < 10:
            half = 3
        elif k < 14:
            half = 6 + (k - 10) // 2
        else:
            half = min(10, 7 + (k - 14) // 12)
        for x in range(sx - half, sx + half + 1):
            d = x - sx
            col = "g5"
            if d <= -half + 1:
                col = "b10" if k > 2 else "g6"
            elif d >= half - 1:
                col = "g3"
            elif k < 8 and d > -1:
                col = "g3"
            elif 20 <= k <= 23 and abs(d) < 5:
                col = "g6" if k == 20 else "g4"
            elif k > 24 and d in (-4, 1, 5):
                col = "g4"
            c.px(x, y, col)
    c.save(name)


def buttress(name: str, w: int = 420, h: int = 170) -> None:
    """The broken flying buttress over the Cloister's west end (16): a thick stone arc springing from the tower face (left), rising, then
    falling toward the deck and snapped off at its far end, a ring on a short chain hanging from the break (the grapple point; the ring's
    centre is at (w - 26, h - 12)). Pale ashlar lit from above, the underside dark."""
    c = Canvas(w, h)
    th = 18
    for x in range(w - 20):
        t = x / (w - 20)
        yc = int(4 + 100 * t ** 1.7)  # it springs high from the tower face and falls toward the deck (16)
        for y in range(yc, yc + th):
            col = "g5"
            if y == yc:
                col = "lavender"
            elif y == yc + 1:
                col = "g6"
            elif y > yc + th - 4:
                col = "g3"
            elif (x // 24 + (y - yc) // 9) % 2 == 0 and (y - yc) % 9 == 0:
                col = "g4"
            c.px(x, y, col)
        if x % 24 == 0:
            for y in range(yc + 2, yc + th - 3):
                c.px(x, y, "g4")
        # the crockets on its back (gothic)
        if x % 40 == 20 and x < w - 60 and yc > 6:
            for k in range(5):
                c.px(x, yc - 1 - k, "g5")
                c.px(x + 1, yc - 1 - k, "g4")
    # the snapped end: a jagged face
    ex = w - 21
    yc = int(4 + 100 * ((w - 21) / (w - 20)) ** 1.7)
    for y in range(yc, yc + th):
        for k in range(0, 3 + (y * 7) % 5):
            c.px(ex - k, y, "g3" if k == 0 else "g4")
    # the chain and the ring
    rx, ry = w - 26, h - 12
    for y in range(yc + th - 2, ry - 6):
        c.px(rx, y, "g6" if y % 3 else "g4")
    for a in range(0, 360, 12):
        x = rx + round(5 * math.cos(math.radians(a)))
        y = ry + round(5 * math.sin(math.radians(a)))
        c.px(x, y, "b10" if a > 180 else "lavender")
    c.save(name)


def wall(name: str) -> None:
    """The tower's outer face over the Lip (16, 04: the arcade's pale stone in shadow): 64 x 32 coursed ashlar, a step darker than the deck."""
    c = Canvas(64, 32)
    for y in range(32):
        for x in range(64):
            col = "g4"
            if y % 16 == 15:
                col = "g2"
            elif x % 32 == (8 if (y // 16) % 2 == 0 else 24):
                col = "g2"
            elif y % 16 == 0:
                col = "g5"
            elif (x * 5 + y * 3) % 29 == 0:
                col = "g3"
            c.px(x, y, col)
    c.save(name)


def main() -> None:
    wall("wall")
    deck("deck")
    balustrade("balustrade")
    stub("stub")
    lantern("lantern")
    plinth("plinth")
    buttress("buttress")
    print("pieces ->", hall_pieces.OUT)


if __name__ == "__main__":
    main()
