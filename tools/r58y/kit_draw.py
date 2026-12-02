#!/usr/bin/env python3
"""Run 58 lane Y: the hand-drawn (procedural, exact) pieces of the tutorial's play layer, in art/palette.json colours only.

    python tools/r58y/kit_draw.py            writes assets/world/tutorial58/{pave_*,face_*,gate,lamp_dark,lamp_lit,picto_*,mark_*,block,mud,log_*}.png

Why procedural: 8,960 px of walk line must never read as one tile repeated (the lead's note 1: "the floor strip is ONE carved face
repeated every ~40 px"), and a gate / lamp / mark must be exact to T's sizes. Each piece is drawn from a seed, so it is the same every run.
Light from the LEFT (a low red sun): lit edges are the top and the left; the play layer carries a 1 px dark outline (MILLYARD_STYLE 5).
Alpha 0 or 255 only.
"""
from __future__ import annotations

import random
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/world/tutorial58"


def hx(h: str) -> tuple[int, int, int, int]:
    return (int(h[1:3], 16), int(h[3:5], 16), int(h[5:7], 16), 255)


INK = hx("#0b0912")
NIGHT = hx("#1a1526")
# gate ramp (warm greys): stone
G = [hx(c) for c in "#13121c #1d1b29 #292636 #383345 #4b4357 #5f5465 #75646f #8d7578 #a58983 #bd9d8a #d4b496".split()]
# yard ramp (dusk): rims and warm light
Y = [hx(c) for c in "#17122b #221a3d #31244f #443060 #5b3d6e #774a78 #94587a #b0687a #c97f6e #dc9a64 #e8b66c #f0cf8c #f6e2ae".split()]
# hollow (cool green): moss
H = [hx(c) for c in "#070e15 #0c1823 #12242f #193340 #21434d #2c545b #3b666a #507a76".split()]
# leather / timber (master + gate)
TIMBER = [hx(c) for c in "#1d1b29 #3b221f #6b4230 #9c6a42".split()]
IRON = [hx(c) for c in "#0b0912 #1a1526 #2e2742 #4a4166 #766c98".split()]
CLEAR = (0, 0, 0, 0)


def new(w: int, h: int) -> Image.Image:
    return Image.new("RGBA", (w, h), CLEAR)


def put(im: Image.Image, x: int, y: int, c: tuple[int, int, int, int]) -> None:
    if 0 <= x < im.width and 0 <= y < im.height:
        im.putpixel((x, y), c)


def rect(im: Image.Image, x0: int, y0: int, x1: int, y1: int, c: tuple[int, int, int, int]) -> None:
    for y in range(max(0, y0), min(im.height, y1)):
        for x in range(max(0, x0), min(im.width, x1)):
            im.putpixel((x, y), c)


# ------------------------------------------------------------------ the walk line: a course of flagstones (varied widths) + the face

PAVE_W = 128
PAVE_H = 18  # row 0 the lit lip, rows 1-3 the slab tops, row 4 the shadow under the lip, rows 5-17 the course's face


def pave(seed: int) -> Image.Image:
    """One 128 px run of the walk line's top course: flagstones of varied widths, each lit on its top lip and left side, shaded to the
    right and bottom; a few pits, a chipped corner, a crack or a moss joint. No 1-px noise fields (MILLYARD_STYLE 5)."""
    r = random.Random(seed)
    im = new(PAVE_W, PAVE_H)
    x = 0
    joints = [0]
    while x < PAVE_W:
        w = r.choice([18, 22, 24, 26, 30, 34, 38])
        if PAVE_W - (x + w) < 14:
            w = PAVE_W - x
        x += w
        joints.append(x)
    for i in range(len(joints) - 1):
        a, b = joints[i], joints[i + 1]
        tone = r.choice([5, 5, 6, 4, 5])  # the slab's own tone (warm grey)
        for xx in range(a, b):
            put(im, xx, 0, G[8] if xx - a < (b - a) * 2 // 3 else G[7])  # the lit lip: brighter toward the sun
            put(im, xx, 1, G[7])
            put(im, xx, 2, G[tone + 1])
            put(im, xx, 3, G[tone])
            put(im, xx, 4, G[2])  # the shadow under the lip
            for yy in range(5, PAVE_H):
                c = G[tone]
                if yy >= PAVE_H - 4:
                    c = G[tone - 1]
                if xx == a + 1:
                    c = G[tone + 1]  # the lit left side
                elif xx == b - 1:
                    c = G[tone - 1]  # the shaded right side
                put(im, xx, yy, c)
        for yy in range(2, PAVE_H):
            put(im, a, yy, G[1])  # the joint
        put(im, a, 0, G[6])
        put(im, a, 1, G[5])
        # two or three weathered pits (2 x 1, one step darker)
        for _ in range(r.randint(1, 3)):
            px, py = r.randint(a + 3, max(a + 3, b - 5)), r.randint(7, PAVE_H - 5)
            put(im, px, py, G[tone - 1]); put(im, px + 1, py, G[tone - 1])
        # a chipped top-right corner on some slabs
        if r.random() < 0.35:
            put(im, b - 1, 0, G[5]); put(im, b - 2, 0, G[6])
        # a crack on some wide slabs
        if r.random() < 0.3 and b - a > 22:
            cx = r.randint(a + 7, b - 7)
            cy = 5
            while cy < PAVE_H - 2:
                put(im, cx, cy, G[2])
                if r.random() < 0.5:
                    cx += r.choice([-1, 1])
                    put(im, cx, cy, G[2])
                cy += 1
        # moss in a joint (dusk-cool green, low on the course)
        if r.random() < 0.25:
            for yy in range(r.randint(10, 13), PAVE_H):
                put(im, a, yy, H[4])
                put(im, a + 1, yy, H[3] if yy % 2 else H[5])
    return im


FACE_H = 14


def face(seed: int) -> Image.Image:
    """The cut-stone face under the course: darker staggered blocks (14 px a course), each lit on its top row and left column."""
    r = random.Random(seed)
    im = new(PAVE_W, FACE_H)
    x = -r.randint(0, 20)
    while x < PAVE_W:
        w = r.choice([20, 24, 28, 32, 36])
        tone = r.choice([3, 4, 4])  # mid-tone cut stone (a big block's face never reads near-black: the lead 10:50)
        for xx in range(max(0, x), min(PAVE_W, x + w)):
            for yy in range(FACE_H):
                c = G[tone]
                if yy == 0:
                    c = G[1]
                elif yy == 1 or xx == x + 1:
                    c = G[tone + 1]
                elif yy == FACE_H - 1 or xx == x + w - 1:
                    c = G[tone - 1]
                put(im, xx, yy, c)
        if 0 <= x < PAVE_W:
            for yy in range(FACE_H):
                put(im, x, yy, G[1])
        x += w
    return im


# ------------------------------------------------------------------ the gate: a tall iron-strapped timber portcullis (24 px column)

GATE_W = 32
GATE_H = 392  # from above the view down to the floor line (the column is sealed above the view: what is above y 0 is never seen)


def gate() -> Image.Image:
    """An iron portcullis grille, 32 px wide over T's 24 px column: six square bars (3 px, lit on the left) with gaps you see through,
    a riveted cross strap every 24 px, a riveted lamp plate over y 120-240 (screen), spiked feet into the floor slot."""
    im = new(GATE_W, GATE_H)
    bars = [1, 6, 11, 16, 21, 26]
    for a in bars:
        for y in range(GATE_H - 6):
            put(im, a, y, INK)
            put(im, a + 1, y, IRON[3])
            put(im, a + 2, y, IRON[2])
            put(im, a + 3, y, INK)
        for k in range(6):  # the spike
            w = 4 - (k * 4) // 6
            for x in range(a + (4 - w) // 2, a + (4 - w) // 2 + max(1, w)):
                put(im, x, GATE_H - 6 + k, IRON[2] if x > a else INK)
    y = 4
    while y < GATE_H - 10:
        for x in range(0, GATE_W):
            put(im, x, y, INK)
            put(im, x, y + 1, IRON[3] if x < 10 else IRON[2])
            put(im, x, y + 2, IRON[2] if x < 22 else IRON[1])
            put(im, x, y + 3, INK)
        for a in bars:
            put(im, a + 1, y + 1, IRON[4])
        y += 24
    # the lamp plate: a riveted iron plate behind the lamps (the lamps hang on it), centred on screen y 180 when the gate stands on y 320
    py0 = GATE_H - 320 + 120
    for yy in range(py0, py0 + 120):
        for x in range(4, GATE_W - 4):
            put(im, x, yy, IRON[1] if (x + yy) % 7 else IRON[2])
        put(im, 4, yy, INK); put(im, GATE_W - 5, yy, INK); put(im, 5, yy, IRON[3])
    for x in range(4, GATE_W - 4):
        put(im, x, py0, INK); put(im, x, py0 + 1, IRON[3]); put(im, x, py0 + 119, INK)
    for (x, yy) in [(6, py0 + 3), (GATE_W - 7, py0 + 3), (6, py0 + 116), (GATE_W - 7, py0 + 116)]:
        put(im, x, yy, IRON[4])
    return im


def lamps() -> tuple[Image.Image, Image.Image]:
    """A gate lamp, 12 x 14 body in a dark iron housing (cap, frame, bars) in a 16 x 18 canvas with its glow: dark = cold iron and dark
    glass (lum ~0.05); lit = a warm amber flame with a pale core (lum ~0.85) and a 1-2 px dithered glow. Never gold, never crimson."""
    def body(lit: bool) -> Image.Image:
        im = new(16, 18)
        rect(im, 6, 0, 10, 1, IRON[1])            # the hook
        rect(im, 4, 1, 12, 3, INK)                # the cap
        rect(im, 5, 1, 11, 2, IRON[2])
        rect(im, 2, 3, 14, 16, INK)               # the housing
        rect(im, 2, 16, 14, 17, INK)
        if lit:
            rect(im, 3, 4, 13, 15, Y[8])
            rect(im, 4, 5, 12, 14, Y[9])
            rect(im, 5, 7, 11, 13, Y[11])
            rect(im, 6, 8, 10, 12, Y[12])
        else:
            rect(im, 3, 4, 13, 15, G[2])
            rect(im, 4, 5, 12, 14, G[1])
            put(im, 4, 5, G[4]); put(im, 5, 5, G[3])  # a cold glint
        for x in (7, 8):
            for y in range(4, 15):
                put(im, x, y, INK if not lit else IRON[1])  # the cage's middle bar
        rect(im, 3, 9, 13, 10, IRON[2] if not lit else IRON[1])
        put(im, 2, 4, IRON[3]); put(im, 2, 5, IRON[3])  # lit rim of the housing (from the left)
        return im
    dark = body(False)
    lit = body(True)
    # the NEXT lamp (T 13:40: at the room's start nothing on the gate counted): the dark glass, its housing's rim warmed and a faint ember
    nxt = body(False)
    for (x, y) in [(2, 3), (13, 3), (2, 15), (13, 15), (2, 9), (13, 9)]:
        put(nxt, x, y, Y[7])
    rect(nxt, 6, 10, 10, 13, Y[6])
    put(nxt, 7, 11, Y[8]); put(nxt, 8, 11, Y[8])
    nxt.save(OUT / "lamp_next.png")
    glow = new(16, 18)
    for (x, y) in [(1, 6), (1, 9), (1, 12), (14, 7), (14, 10), (14, 13), (0, 9), (15, 10), (4, 17), (11, 17)]:
        put(glow, x, y, Y[7])
    glow.alpha_composite(lit)
    return dark, glow


# ------------------------------------------------------------------ the plates' pictograms (burnt into the board, 14 x 14)

PICTOS: dict[str, list[str]] = {
    "walk": ["..............", "......##......", "......##......", ".....####.....", "....#.##.#....", "......##......", "......##......",
             ".....#..#.....", "....#....#....", "..............", ".#..........#.", "##..........##", ".#..........#.", ".............."],
    "jump": ["......##......", "......##......", ".....####.....", "....#.##.#....", "......##......", ".....#..#.....", "....#....#....",
             "..............", "......#.......", ".....###......", "....#.#.#.....", "......#.......", "......#.......", "#############."],
    "high_jump": ["......##......", "......##......", "....######....", "......##......", ".....#..#.....", "..............", ".....#.#......",
                  "....#####.....", "...#.#.#.#....", ".....#.#......", ".....#.#......", ".....#.#......", "..............", "#############."],
    "jump_across": ["..##..........", "..##..........", ".####.........", "..##.#........", ".#..#.........", "..........#...", ".........#....",
                    "........#.....", ".......#......", "..............", "#####....#####", "#####....#####", "..............", ".............."],
    "drop": ["......##......", "......##......", ".....####.....", "......##......", ".....#..#.....", "#############.", "..............",
             "#############.", "......#.......", "......#.......", "....#.#.#.....", ".....###......", "......#.......", ".............."],
    "attack": ["..............", "....##........", "....##........", "...####.####..", "..#.##........", "....##........", "...#..#.......",
               "..#....#......", "..............", "..........#...", ".........##...", "........###...", ".........##...", "..........#..."],
    "combo": ["..............", "..............", ".#...#...#....", "##..##..##....", "#####.###.###.", "##..##..##....", ".#...#...#....",
              "..............", "...##.........", "...##.........", "..####.###....", "...##.........", "..#..#........", ".#....#......."],
    "air_attack": ["....##........", "....##........", "...####.####..", "....##........", "...#..#.......", "..............", "..............",
                   ".........#....", "........##....", ".......###....", "........##....", ".........#....", "..............", "#############."],
    "dash": ["..............", "..........##..", "..........##..", "#.#.#.#..####.", "..........##..", ".........#..#.", "........#....#",
             "..............", "..............", "....#.........", "....##........", "#########.....", "....##........", "....#........."],
    "parry": ["..............", "...##.........", "...##.....#...", "..####...#....", "...##.##.#....", "...##..###....", "..#..#.#......",
              ".#....#.......", "..............", "...#######....", "...#.....#....", "....#...#.....", ".....#.#......", "......#......."],
    "special": ["......#.......", "...#..#..#....", "....#.#.#.....", ".....###......", "#############", ".....###......", "....#.#.#.....",
                "...#..#..#....", "......#.......", "..............", "....##..##....", "....##..##....", "....##..##....", "....##..##...."],
    "mana": [".......#......", "......###.....", ".....#####....", "....##.####...", "....#######...", ".....#####....", "......###.....",
             "..............", "..#...#...#...", ".###.###.###..", "..#...#...#...", "..............", "..............", ".............."],
}


def picto(rows: list[str]) -> Image.Image:
    im = new(14, 14)
    for y, row in enumerate(rows[:14]):
        for x, ch in enumerate(row[:14]):
            if ch == "#":
                put(im, x, y, hx("#d9cbb0"))  # chalk (the caps' ivory) on the dark board
    return im


# ------------------------------------------------------------------ trainers drawn by hand: the mark, the block, the pit's mud, the log

def marks() -> dict[str, Image.Image]:
    """T's Marks (a floor plate where he must stand: 40 px; a pit's lip 32; a ledge's 40), 6 px tall: idle (pale stone inlay), lit (warm
    amber inlay: the next one), done (dull, spent). Keys: '<state>' (40 px) and '<state>_<w>'."""
    out = {}
    for w in (28, 32, 40, 48):
        for name, inlay in (("idle", [G[5], G[7]]), ("lit", [Y[9], Y[11]]), ("done", [G[3], G[4]])):
            im = new(w, 6)
            rect(im, 0, 0, w, 6, INK)
            rect(im, 1, 1, w - 1, 5, IRON[2])
            rect(im, 3, 2, w - 3, 4, inlay[0])
            rect(im, 3, 2, w - 3, 3, inlay[1])
            for x in (1, w - 2):
                put(im, x, 2, IRON[4])
            out[f"{name}_{w}"] = im
            if w == 40:
                out[name] = im
    return out


def block(seed: int = 3) -> Image.Image:
    """T's Block: 40 x 32, a squared limestone drill block with a lit top and left, 1 px outline."""
    r = random.Random(seed)
    im = new(40, 32)
    rect(im, 0, 0, 40, 32, INK)
    for y in range(1, 31):
        for x in range(1, 39):
            c = G[6] if y < 4 else (G[5] if x < 6 else G[4])
            if y >= 26:
                c = G[3]
            if r.random() < 0.05:
                c = G[3] if c != G[3] else G[2]
            put(im, x, y, c)
    for x in range(1, 39):
        put(im, x, 1, G[8])
    for y in range(1, 26):
        put(im, 1, y, G[7])
    for x in range(4, 36):
        put(im, x, 14, G[3])
    return im


def mud(w: int = 200, h: int = 14, seed: int = 9) -> Image.Image:
    """The pit's floor: wet dark earth with a dull cool sheen (never bright), its top a soft lip."""
    r = random.Random(seed)
    im = new(w, h)
    for x in range(w):
        top = 2 + (1 if r.random() < 0.3 else 0)
        for y in range(top, h):
            c = G[1] if y > 5 else G[2]
            if y == top:
                c = Y[3] if r.random() < 0.35 else G[3]
            elif r.random() < 0.04:
                c = H[2]
            put(im, x, y, c)
        put(im, x, top - 1, INK) if top > 0 else None
    return im


def scaffold_post() -> Image.Image:
    """A timber post (6 px wide, 32 px tall, tiles vertically) under a one-way plank: dark outline, lit left edge, grain, an iron pin."""
    r = random.Random(17)
    im = new(6, 32)
    for y in range(32):
        put(im, 0, y, INK)
        put(im, 1, y, TIMBER[3])
        put(im, 2, y, TIMBER[2])
        put(im, 3, y, TIMBER[2] if r.random() > 0.15 else TIMBER[1])
        put(im, 4, y, TIMBER[1])
        put(im, 5, y, INK)
    for x in range(1, 5):
        put(im, x, 12, IRON[2])
    put(im, 2, 12, IRON[4])
    return im


def log() -> Image.Image:
    """T's Log: 40 x 16, a rough split log with bark and a pale cut end on the left (it rolls along the floor; the roll reads by its rocking)."""
    r = random.Random(23)
    im = new(40, 16)
    rect(im, 0, 1, 40, 15, INK)
    for y in range(2, 14):
        for x in range(1, 39):
            c = TIMBER[2] if y < 5 else (TIMBER[1] if y > 10 else TIMBER[2])
            if y == 2:
                c = TIMBER[3]
            if r.random() < 0.12:
                c = TIMBER[1]
            put(im, x, y, c)
    rect(im, 1, 2, 7, 14, G[8])  # the cut end
    rect(im, 2, 3, 6, 13, G[9])
    put(im, 4, 8, G[6]); put(im, 3, 6, G[7]); put(im, 5, 10, G[7])
    return im


def pit_back(seed: int = 41) -> Image.Image:
    """The pit's far side in shadow (the lead 12:15: the checker read as a missing texture): a 64 x 48 tile (it repeats across, never
    down): its top 3 rows the far lip catching the low light, then cut stone in deep shadow (tones 1-3, blocks lit on top-left, mortar),
    shading darker toward the mud. No checker, no 1-px noise."""
    r = random.Random(seed)
    W, Hh = 64, 48
    im = new(W, Hh)
    for x in range(W):
        put(im, x, 0, G[6])
        put(im, x, 1, G[5])
        put(im, x, 2, G[3])
    y = 3
    row = 0
    while y < Hh:
        h = 9 if row % 2 == 0 else 8
        x = -(row * 13 % 24)
        while x < W:
            w = r.choice([18, 22, 26])
            base = 3 if y < 20 else (2 if y < 34 else 1)
            for xx in range(max(0, x), min(W, x + w)):
                for yy in range(y, min(Hh, y + h)):
                    c = G[base]
                    if yy == y:
                        c = G[1]  # mortar
                    elif yy == y + 1 or xx == x + 1:
                        c = G[min(base + 1, 4)]  # the block's lit top-left
                    elif xx == x + w - 1 or yy == y + h - 1:
                        c = G[max(base - 1, 0)]
                    put(im, xx, yy, c)
            if 0 <= x < W:
                for yy in range(y, min(Hh, y + h)):
                    put(im, x, yy, G[1])
            x += w
        y += h
        row += 1
    return im


def rope_v() -> Image.Image:
    """A hanging rope going up out of the view (2 x 32, tiles down): it hangs from something above the frame (the readers 13:30: bags and
    sacks 'dangle from nothing')."""
    im = new(2, 32)
    for y in range(32):
        put(im, 0, y, G[7] if (y // 3) % 2 else G[6])
        put(im, 1, y, G[3])
    return im


def arrow_down() -> Image.Image:
    """The 'go here' chevron over the NEXT mark (amber, a dark outline: the readers 13:30: 'orange strips unexplained')."""
    rows = ["#########", "#aaaaaaa#", ".#aaaaa#.", "..#aaa#..", "...#a#...", "....#...."]
    im = new(9, 6)
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch == "#":
                put(im, x, y, INK)
            elif ch == "a":
                put(im, x, y, Y[9] if y < 2 else Y[10])
    return im


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    for i in range(6):
        pave(100 + i).save(OUT / f"pave_{i}.png")
    for i in range(4):
        face(200 + i).save(OUT / f"face_{i}.png")
    gate().save(OUT / "gate.png")
    d, l = lamps()
    d.save(OUT / "lamp_dark.png")
    l.save(OUT / "lamp_lit.png")
    for k, rows in PICTOS.items():
        picto(rows).save(OUT / f"picto_{k}.png")
    for k, im in marks().items():
        im.save(OUT / f"mark_{k}.png")
    block().save(OUT / "block.png")
    scaffold_post().save(OUT / "scaffold_post.png")
    log().save(OUT / "log.png")
    pit_back().save(OUT / "pit_back.png")
    rope_v().save(OUT / "rope_v.png")
    arrow_down().save(OUT / "arrow_next.png")
    mud().save(OUT / "mud.png")
    print("kit_draw: wrote", len(list(OUT.glob("*.png"))), "pngs in", OUT)
    return 0


if __name__ == "__main__":
    sys.exit(main())
