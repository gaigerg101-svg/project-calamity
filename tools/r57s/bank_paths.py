#!/usr/bin/env python3
"""Run 57 lane S: the road's far bank, its walk line made a path (the lead's look 01:07: "make the walk line a path ... lit like the bridge deck").
  python tools/r57s/bank_paths.py
Reads the kept PixelLab candidate (proofs/r57/s/batches/01_bank_s5704_fixed.png: seed 5704, the bottom rows repaired) and our kept bridge deck
(art/arenas/road/deck_r30.png). Lays the deck's own plank band (its rows 320-325, the boards and their underside) on the landing and on every
step's tread, so the walk line reads as the bridge's path going on down; writes art/arenas/road/r57_far_bank.png. Also cuts the deck's far
anchor post (x 1913-1918, y 288-330) to art/arenas/road/r57_rail_post.png (the rail posts the road's code plants beside the steps).
Checks every row: no row more than half near-white or flat grey (the repaired band's leftover, the lead's look 01:07). Exit 1 on a bad row.
The geometry is rooms/story/road.gd's: landing lx 0-88 at ly 136, seven treads 24 wide, 16 lower each (lx = world x - 1920, ly = world y - 184).
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "proofs/r57/s/batches/01_bank_s5704_fixed.png"
DECK = ROOT / "art/arenas/road/deck_r30.png"
OUT = ROOT / "art/arenas/road/r57_far_bank.png"
POST = ROOT / "art/arenas/road/r57_rail_post.png"
BAND_Y0, BAND_Y1 = 320, 326  # the deck's plank band rows (boards + underside)
DECK_X0 = 1300  # where the plank pattern is copied from (the deck's middle, away from the anchor)


def treads() -> list[tuple[int, int, int]]:
    out = [(0, 88, 136)]
    for i in range(7):
        out.append((88 + 24 * i, 112 + 24 * i, 152 + 16 * i))
    return out


def bad_rows(im: Image.Image) -> list[int]:
    px = im.load()
    w, h = im.size
    bad = []
    for y in range(h):
        row = [px[x, y] for x in range(w) if px[x, y][3] == 255]
        if not row:
            continue
        light = sum(1 for p in row if min(p[:3]) > 200)
        flat = sum(1 for p in row if abs(p[0] - p[1]) < 8 and abs(p[1] - p[2]) < 10 and p[0] > 110)
        if light > len(row) // 2 or flat > len(row) * 0.6:
            bad.append(y)
    return bad


def main() -> int:
    im = Image.open(SRC).convert("RGBA")
    deck = Image.open(DECK).convert("RGBA")
    px = im.load()
    dpx = deck.load()
    for y in bad_rows(im):  # the candidate's own white / grey band rows: each takes the nearest good row above
        src = y - 1
        while src in bad_rows(im) and src > 0:
            src -= 1
        for x in range(im.size[0]):
            if px[x, y][3] == 255 and px[x, src][3] == 255:
                px[x, y] = px[x, src]
    for x0, x1, top in treads():
        for lx in range(x0, min(x1, im.size[0])):
            sx = DECK_X0 + lx
            for k, dy in enumerate(range(BAND_Y0, BAND_Y1)):
                p = dpx[sx, dy]
                y = top + k
                if p[3] == 255 and y < im.size[1] and px[lx, y][3] == 255:
                    px[lx, y] = p
    bad = bad_rows(im)
    im.save(OUT)
    deck.crop((1913, 288, 1919, 331)).save(POST)
    print("wrote", OUT.relative_to(ROOT), "and", POST.relative_to(ROOT), "bad rows", bad)
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
