#!/usr/bin/env python3
"""Run 19 lane C: the Hall's play-layer fixes for GG's 02_hall_tall_form ("flat chairs", "noisy floor", "an empty dark strip along
the bottom of the screen"). Drawn pixel by pixel in the Run 17 piece palette (tools/r17c/hall_pieces.py), 1 px = 1 game px, alpha 0/255.
No mock-up is read.

  pew / pew_broken  36 x 22  (one value step under the hero's coat: art_checks contrast) a carved pew from the side: a turned back post with a finial, a moulded seat board lit along its top, a
                             tufted wine cushion, a scrolled arm, turned legs with a stretcher, light from the upper left (the moon)
  hall_floor      1120 x 64  the floor seen a little from above: the lit edge, polished slabs (no scattered streaks: the mirror is the
                             reflection), then flagstones that grow taller toward the viewer, each with a lit top edge and a slow fall
                             into shadow, warm candle-light lying on them under the three candelabra (banded, never gold), a dark front
                             edge at the bottom. No empty strip: the floor reaches the screen's edge.
    python tools/r19/hall_props.py
"""
from __future__ import annotations

import random
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/r17c"))
import hall_pieces as hp  # noqa: E402
from hall_pieces import Canvas  # noqa: E402

CANDLE_X = [176, 624, 848]


def pew(name: str, broken: bool = False) -> None:
    c = Canvas(36, 22)
    def post(x: int, y0: int, y1: int) -> None:
        for y in range(y0, y1):
            c.px(x, y, "lm")
            c.px(x + 1, y, "ld")
            c.px(x + 2, y, "ld" if y % 5 else "g2")  # a turned ring every 5 px
            c.px(x + 3, y, "g2")
    if not broken:
        post(2, 3, 22)
        c.rect(2, 1, 4, 2, "ld")  # the finial
        c.px(3, 0, "lm")
        c.px(4, 0, "ld")
        c.px(2, 1, "lm")
        c.rect(1, 3, 6, 1, "g2")
        # the cushion: tufted wine, a lighter top row
        c.hline(6, 32, 7, "wine")
        c.hline(6, 32, 8, "wine")
        c.hline(6, 32, 9, "f1")
        for x in range(9, 32, 6):
            c.px(x, 8, "f1")
        c.px(6, 7, "f1")
        # the seat board: lit top, moulding, shadow
        c.hline(2, 34, 10, "lm")
        c.hline(2, 34, 11, "ld")
        c.hline(2, 34, 12, "g2")
        c.px(34, 11, "g2")
        # the scrolled arm
        c.rect(31, 5, 3, 5, "ld")
        c.px(31, 5, "lm")
        c.px(32, 4, "lm")
        c.px(33, 4, "ld")
        c.px(34, 5, "ld")
        c.px(34, 6, "g2")
        c.px(33, 9, "g2")
        # the legs and the stretcher
        for lx in (7, 29):
            for y in range(13, 22):
                c.px(lx, y, "ld")
                c.px(lx + 1, y, "g2" if y % 4 else "ld")
                c.px(lx + 2, y, "g2")
        c.hline(10, 29, 18, "g2")
        c.hline(10, 29, 17, "ld")
        c.px(7, 21, "lm")
        c.px(29, 21, "lm")
    else:
        post(2, 7, 22)
        c.px(3, 6, "lm")
        c.px(4, 5, "ld")
        c.px(5, 4, "g2")
        for x in range(6, 16):  # the seat snapped and hanging
            y = 12 + (x - 6) // 4
            c.px(x, y - 1, "lm")
            c.px(x, y, "ld")
            c.px(x, y + 1, "g2")
        c.px(16, 15, "ld")
        c.px(17, 16, "g2")
        for x in range(19, 34):
            y = 19 - (x - 19) // 6
            c.px(x, y - 1, "ld")
            c.px(x, y, "g2")
        for y in range(17, 22):
            c.px(29, y, "ld")
            c.px(30, y, "g2")
        c.hline(7, 16, 20, "wine")
        c.hline(7, 16, 21, "f1")
        for x in (18, 22, 26):
            c.px(x, 21, "lm")
    c.save(name)


def hall_floor(name: str = "hall_floor", w: int = 1120, h: int = 64) -> None:
    c = Canvas(w, h)
    rng = random.Random(1919)
    # rows 0-1: the lit edge
    c.hline(0, w, 0, "g6")
    c.hline(0, w, 1, "g4")
    # rows 2-13: polished slabs (dark, even: the mirror draws the reflection over them)
    x = 0
    while x < w:
        sw = rng.choice((56, 64, 72))
        c.rect(x, 2, sw, 12, "g2")
        c.rect(x, 2, sw, 1, "g3")
        c.rect(x, 2, 1, 12, "g1")
        x += sw
    # the flagstones toward the viewer: courses 12, 16, 20 px tall; each stone lit along its top edge, darker toward its bottom
    courses = [(14, 12), (26, 16), (42, 20)]
    for ci, (y0, ch) in enumerate(courses):
        x = -rng.randint(0, 40)
        while x < w:
            sw = rng.choice((72, 88, 96, 104)) + ci * 16
            x0 = max(0, x)
            x1 = min(w, x + sw)
            if x1 > x0:
                # Run 19 C (the B1 critic: "an empty dark strip under the floor"): a step lighter, so the near flagstones read as floor
                c.rect(x0, y0, x1 - x0, ch, ("g4" if rng.random() < 0.25 else "g3") if ci < 2 else "g2")
                c.rect(x0, y0, x1 - x0, 1, "g5" if ci == 0 else "g4")  # the lit top edge
                c.rect(x0, y0 + 1, x1 - x0, 1, "g4" if ci == 0 else "g3")
                c.rect(x0, y0 + ch - 3, x1 - x0, 3, "g2" if ci < 2 else "g1")  # the fall into shadow
                if x >= 0:
                    c.rect(x, y0, 1, ch, "ink")  # the joint
                    c.rect(x + 1, y0 + 1, 1, ch - 4, "g3")
                # a few worn chips on the edge, never a scatter of dots
                if rng.random() < 0.5:
                    cx = x0 + rng.randint(6, max(7, x1 - x0 - 10))
                    c.rect(cx, y0 + 1, rng.randint(3, 6), 1, "g1")
            x += sw
        c.hline(0, w, y0 - 1, "ink")
    # candle light lying on the floor under the candelabra: the floor is seen almost edge-on, so a pool is a thin wide strip: two hard solid
    # bands (ld outer, lm inner), widest at the floor line; never gold, no dither
    for cx in CANDLE_X:
        for col, widths in (("ld", (38, 36, 32, 26, 18)), ("lm", (14, 10))):
            for i, hw in enumerate(widths):
                for xx in range(max(0, cx - hw), min(w, cx + hw)):
                    c.px(xx, 2 + i, col)
    # the front edge: the floor's last row dark, a 1 px step lit under it
    c.hline(0, w, h - 2, "g1")
    c.hline(0, w, h - 1, "ink")
    c.save(name)


def main() -> None:
    pew("pew")
    pew("pew_broken", broken=True)
    hall_floor()
    print("wrote pew, pew_broken, hall_floor")


if __name__ == "__main__":
    main()
