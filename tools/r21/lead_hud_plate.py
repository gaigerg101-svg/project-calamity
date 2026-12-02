#!/usr/bin/env python3
"""Run 21 lead (UI, GG C8/F2/H11): the HUD's backing plate, drawn at native size from the master palette.

One dark plate behind the weapon slot, the special slot and both bars, so the cluster reads as one designed piece on every
backdrop (the bars floated bare over the Hall's and the landing room's busy walls). A bronze bevel (lit top/left, shaded
bottom/right) inside a 1 px ink line, a cool top band in ordered dither (alpha stays 0/255), four corner studs, a bronze
divider between the slots and the bars, clipped corners.
  python tools/r21/lead_hud_plate.py   -> assets/ui/hud/r21_plate.png (+ a 4x preview in proofs/r21/lead/)
"""
from __future__ import annotations

from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
W, H = 154, 30  # drawn at (2, 2): slots at x 6..52, bars at x 55..151, y 6..29
INK = (0x0B, 0x09, 0x12, 255)
NIGHT = (0x1A, 0x15, 0x26, 255)
DUSK = (0x2E, 0x27, 0x42, 255)
BR_D = (0x3B, 0x22, 0x1F, 255)   # leather_dark: the bevel's shade
BR_M = (0x8A, 0x44, 0x10, 255)   # ichor_1: bronze
BR_L = (0x9C, 0x6A, 0x42, 255)   # leather_tan: the lit edge
CLR = (0, 0, 0, 0)
DIV_X = 52  # the divider (plate-local), between the special slot (ends 50) and the heart (starts 53)
CHAMF = 0


def inside(x: int, y: int) -> bool:
    # a rectangle with its four corner pixels clipped (the first try's chamfered right end read as a stray diagonal at 1x)
    if not (0 <= x < W and 0 <= y < H):
        return False
    return not ((x in (0, W - 1)) and (y in (0, H - 1)))


def build() -> Image.Image:
    im = Image.new("RGBA", (W, H), CLR)
    px = im.load()
    for y in range(H):
        for x in range(W):
            if not inside(x, y):
                continue
            edge = not (inside(x - 1, y) and inside(x + 1, y) and inside(x, y - 1) and inside(x, y + 1))
            if edge:
                px[x, y] = INK
                continue
            ring = not (inside(x - 2, y) and inside(x + 2, y) and inside(x, y - 2) and inside(x, y + 2))
            if ring:
                lit = (not inside(x, y - 2)) or (not inside(x - 2, y))
                px[x, y] = BR_L if lit and y < H // 2 else (BR_M if lit or y < H // 2 else BR_D)
                continue
            # the fill: a cool top band (dusk), dithered into the night below, a shadow line under the bevel
            if y == 2:
                px[x, y] = INK
            elif y < 6:
                px[x, y] = DUSK if y < 4 or (x + y) % 2 == 0 else NIGHT
            elif y < 8:
                px[x, y] = DUSK if (x + y) % 4 == 0 and y == 6 else NIGHT
            else:
                px[x, y] = NIGHT
    # the divider: bronze with a lit left side, studs at both ends
    for y in range(3, H - 3):
        px[DIV_X, y] = BR_M
        px[DIV_X + 1, y] = BR_D
    for y0 in (3, H - 6):
        stud(px, DIV_X, y0 + 1)
    # corner studs
    for (cx, cy) in ((3, 3), (3, H - 6), (W - CHAMF - 5, 3), (W - CHAMF - 5, H - 6)):
        stud(px, cx, cy + 1)
    return im


def stud(px, cx: int, cy: int) -> None:
    """A 3x3 bronze diamond with one lit pixel, inked round."""
    for dx, dy, c in ((0, -1, BR_L), (-1, 0, BR_M), (1, 0, BR_D), (0, 1, BR_D), (0, 0, BR_M)):
        px[cx + dx + 1, cy + dy] = c
    px[cx + 1, cy - 1] = BR_L


def main() -> None:
    im = build()
    out = ROOT / "assets" / "ui" / "hud" / "r21_plate.png"
    im.save(out)
    prev = ROOT / "proofs" / "r21" / "lead"
    prev.mkdir(parents=True, exist_ok=True)
    im.resize((W * 4, H * 4), Image.NEAREST).save(prev / "hud_plate_4x.png")
    print(f"wrote {out.relative_to(ROOT)} {im.size}")


if __name__ == "__main__":
    main()
