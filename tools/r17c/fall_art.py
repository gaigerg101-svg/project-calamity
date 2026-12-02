#!/usr/bin/env python3
"""Run 17 lane C: the Fall's cliff strip (the dead god's spine, FINALE_WORLD.md 6.1) as pixel art, drawn to mock-ups 05 and 18:
the cliff is VERTEBRAE (bone leads), each module one vertebra jutting from the rock with a rib curving off it, ember (Ichor) cracks glowing
dim between them, and the academy's poorer layers going down as low-contrast marks on the rock (lit windows, pipes, scaffold).

  art/arenas/fall/strip/b<N>_filler_<a|b|c>.png   304 x 192  (one vertebra module; bands 1-7)
  art/arenas/fall/strip/b<N>_landmark.png          304 x 384  (bands 2-7: a taller piece with the band's mark: THE DRILL at 4)
  art/arenas/fall/strip/b1_landmark.png           1392 x 1008 (the Cloister's underside, pinned under the deck: rock, arcade footings,
                                                               the snapped tongue's rib and the spine column at its east edge)
Colours: the bone stays under lavender's value (it is beside the fighters); Ichor is ichor_1 / umbra_2 only. Alpha 0/255.

    python tools/r17c/fall_art.py [out_dir]
"""
from __future__ import annotations

import math
import random
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "art/arenas/fall/strip"
W, FH, LH = 304, 192, 384

C = {
    "ink": "#0b0912", "night": "#1a1526", "g1": "#13121c", "g2": "#1d1b29", "g3": "#292636", "g4": "#383345", "g5": "#4b4357",
    "g6": "#5f5465", "g7": "#75646f", "lav": "#766c98", "ich": "#8a4410", "um2": "#bf5700", "ld": "#3b221f", "lm": "#6b4230",
    "lt": "#9c6a42", "b8": "#5e6a90",
}


def rgb(n: str) -> tuple[int, int, int, int]:
    h = C[n].lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255)


class Cv:
    def __init__(self, w: int, h: int) -> None:
        self.im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        self.p = self.im.load()
        self.w, self.h = w, h

    def px(self, x: int, y: int, c: str) -> None:
        if 0 <= x < self.w and 0 <= y < self.h:
            self.p[x, y] = rgb(c)

    def get(self, x: int, y: int) -> int:
        return self.p[x, y][3] if 0 <= x < self.w and 0 <= y < self.h else 0


def rock(c: Cv, x1: int, rng: random.Random, y0: int = 0, y1: int | None = None) -> None:
    """The cliff's rock body from x 0 to a ragged edge near x1: dark strata, a lit east lip."""
    y1 = c.h if y1 is None else y1
    edge = x1
    for y in range(y0, y1):
        if y % 6 == 0:
            edge = max(x1 - 30, min(x1 + 10, edge + rng.randint(-4, 4)))
        for x in range(0, edge):
            band = ((y + (x // 37) * 5) // 11) % 3
            col = ("g3", "g2", "g3")[band]
            if (x * 7 + y * 3) % 23 == 0:
                col = "g4"
            c.px(x, y, col)
        c.px(edge - 1, y, "g5")
        c.px(edge - 2, y, "g4")


def crack(c: Cv, x: int, y: int, n: int, rng: random.Random) -> None:
    """An ember crack in the rock: a dark seam with a dim amber core, a few bright-ish beads (umbra_2 at most)."""
    for s in range(n):
        if c.get(x, y):
            c.px(x, y, "ich" if s % 4 else "um2")
            c.px(x + 1, y, "ld")
        y += 1
        if rng.random() < 0.4:
            x += rng.choice((-1, 1))


def vertebra(c: Cv, cx: int, cy: int, s: float, rng: random.Random, rib: bool = True) -> None:
    """One vertebra jutting east out of the rock (05): the body (a rounded block), the wings (transverse processes), the spinous process
    pointing east, and a rib curving down and east off it. Bone in shadow and lit from the upper right; under lavender's value."""
    bw, bh = int(44 * s), int(52 * s)
    for y in range(cy - bh // 2, cy + bh // 2):
        t = (y - (cy - bh // 2)) / bh
        inset = int(6 * s * abs(t - 0.5) * 2) ** 1
        for x in range(cx - bw // 2 + inset, cx + bw // 2 - inset):
            u = (x - (cx - bw // 2)) / bw
            col = "g6"
            if u > 0.8 or t < 0.12:
                col = "g7"
            if t > 0.85:
                col = "g5"
            if abs(t - 0.5) < 0.04:
                col = "g4"  # the disc between two bodies
            c.px(x, y, col)
    # the wings, up and down
    for k in (-1, 1):
        for i in range(int(20 * s)):
            y = cy + k * (bh // 2 + i // 2)
            for x in range(cx - int(6 * s) + i // 3, cx + int(10 * s) + i // 2):
                c.px(x, y, "g6" if x < cx + int(6 * s) else "g7")
    # the spinous process: a long blade pointing east and a little down
    for i in range(int(64 * s)):
        y0 = cy - int(6 * s) + i // 5
        th = max(2, int(12 * s) - i // 6)
        for y in range(y0, y0 + th):
            c.px(cx + bw // 2 + i, y, "g7" if y == y0 else ("g5" if y == y0 + th - 1 else "g6"))
    if rib:
        for i in range(int(110 * s)):
            a = i / (110 * s)
            x = cx + bw // 2 + int(30 * s) + int(70 * s * math.sin(a * 1.4))
            y = cy + int(10 * s) + int(90 * s * a)
            for t in range(int(7 * s)):
                c.px(x - t // 2, y + t, "g6" if t < 2 else "g5")


def filler(band: int, v: int) -> Image.Image:
    rng = random.Random(band * 31 + v * 7)
    c = Cv(W, FH)
    rock(c, 170 + v * 8, rng)
    vertebra(c, 150 + v * 6, FH // 2 + (v - 1) * 6, 1.0, rng)
    for _ in range(2 + band // 3):
        crack(c, rng.randint(20, 150), rng.randint(0, FH - 60), rng.randint(20, 60), rng)
    _marks(c, band, rng, FH)
    return c.im


def _marks(c: Cv, band: int, rng: random.Random, h: int) -> None:
    """The academy's layers going down, as quiet marks on the rock: lit windows (2-5), brass pipes (4), scaffold (5), nothing (6), ribs (7)."""
    if band in (2, 3, 5):
        n = {2: 4, 3: 9, 5: 3}[band]
        for _ in range(n):
            x, y = rng.randint(12, 120), rng.randint(8, h - 12)
            if c.get(x, y):
                for dy in range(3):
                    for dx in range(2):
                        c.px(x + dx, y + dy, "ich" if band != 5 else "ld")
    # (self-critique 2: the brass pipes and the scaffold grid drawn over 05's bone read as a net over the picture; band 4 keeps the drill)


def landmark(band: int) -> Image.Image:
    rng = random.Random(band * 101)
    c = Cv(W, LH)
    rock(c, 176, rng)
    if band == 6:  # the bare spine: one huge clean vertebra with a deep amber seam
        vertebra(c, 140, LH // 2, 1.7, rng)
        crack(c, 136, LH // 2 - 60, 120, rng)
    elif band == 4:  # THE DRILL bored into a vertebra, brass pipes up the spine
        vertebra(c, 150, LH // 2 + 40, 1.2, rng)
        _marks(c, 4, rng, LH)
        # the drill: a brass housing on the rock and a long bit into the bone
        for y in range(LH // 2 - 30, LH // 2 + 10):
            for x in range(60, 120):
                c.px(x, y, "lm" if (x + y) % 9 else "ld")
            c.px(60, y, "lt")
        for i in range(70):
            th = max(1, 10 - i // 7)
            for t in range(th):
                c.px(120 + i, LH // 2 - 15 + t + i // 10, "lt" if t == 0 else "lm")
        for y in range(LH // 2 - 10, LH // 2 + 4, 4):
            c.px(150, y, "um2")
    else:
        vertebra(c, 150, LH // 3, 1.0, rng)
        vertebra(c, 156, 2 * LH // 3 + 20, 1.0, rng, rib=band >= 6)
        _marks(c, band, rng, LH)
    for _ in range(3):
        crack(c, rng.randint(20, 150), rng.randint(0, LH - 80), rng.randint(30, 80), rng)
    return c.im


def band1() -> Image.Image:
    """The Cloister's underside (x 1344..2736, y 432..1440): rock under the whole deck, the arcade's footings at the top (its piers going
    down into the rock), ember veins, and the spine column at the east edge (vertebrae one under the other) with the broken rib under the
    Edge."""
    rng = random.Random(1)
    w, h = 1392, 1008
    c = Cv(w, h)
    rock(c, w - 40, rng)
    for x0 in range(0, w - 120, 64):  # the footings: piers under the arcade's arches
        for y in range(0, 90 + (x0 * 13) % 40):
            for x in range(x0 + 26, x0 + 38):
                c.px(x, y, "g4" if x < x0 + 30 else "g3")
    for _ in range(26):
        crack(c, rng.randint(10, w - 100), rng.randint(60, h - 80), rng.randint(30, 90), rng)
    for k in range(6):
        vertebra(c, w - 120, 100 + k * 170, 1.0, rng, rib=k in (0, 3))
    return c.im


MOCK = Path("C:/Users/gaige/calamity-demo-3/docs/art_ref/finale_mockups")


def _src_module(y0: int, y1: int, h: int) -> Image.Image:
    """Mock-up 05's vertebra column (GG's image, approved as a source; self-critique 1: the drawn vertebra read as a hex nut): x 120..334,
    from one disc to the next, scaled so one vertebra is `h` px, snapped to the palette (bone up to gate_08's value: it is BESIDE the
    fighters, not behind them), a ragged rock edge on the open (east) side."""
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    import bg_convert as bc
    m = Image.open(MOCK / "05_phase3_fall_66.png").convert("RGB")
    src = m.crop((120, 40 + y0, 334, 40 + y1)).resize((W, h), Image.BICUBIC)
    img = bc.convert(src, (W, h), gain=0.82, sat=0.85, dither=10, pal=bc.bg_palette(125.0, allow=("ichor_1", "umbra_2")))
    p = img.load()
    rng = random.Random(y0 * 7 + h)
    edge = W - 22
    for y in range(h):
        if y % 5 == 0:
            edge = max(W - 40, min(W - 4, edge + rng.randint(-4, 4)))
        for x in range(edge, W):
            p[x, y] = (0, 0, 0, 0)
    return img


def _overlay(base: Image.Image, band: int, seed: int) -> Image.Image:
    c = Cv(base.width, base.height)
    c.im = base
    c.p = base.load()
    rng = random.Random(seed)
    _marks(c, band, rng, base.height)
    return c.im


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    mods = [_src_module(125, 255, FH), _src_module(255, 385, FH)]
    two = _src_module(125, 385, LH)
    for band in range(1, 8):
        for v, n in enumerate("abc"):
            base = mods[v % 2].copy() if v < 2 else mods[0].transpose(Image.FLIP_TOP_BOTTOM).transpose(Image.FLIP_TOP_BOTTOM).copy()
            if v == 2:
                rng = random.Random(band)
                cv = Cv(W, FH)
                cv.im = base
                cv.p = base.load()
                for _ in range(3):
                    crack(cv, rng.randint(150, 260), rng.randint(0, FH - 60), rng.randint(20, 50), rng)
            _overlay(base, band, band * 10 + v).save(OUT / f"b{band}_filler_{n}.png")
        if band >= 2:
            lm = two.copy()
            if band == 4:
                _drill(lm)
            _overlay(lm, band, band * 77).save(OUT / f"b{band}_landmark.png")
    _band1(mods).save(OUT / "b1_landmark.png")
    print("strip ->", OUT)


def _drill(img: Image.Image) -> None:
    """Band 4's landmark: THE DRILL, a brass housing bolted to the rock and its long bit bored into the vertebra (18, 14b)."""
    c = Cv(img.width, img.height)
    c.im = img
    c.p = img.load()
    cy = img.height // 2 + 30
    for y in range(cy - 26, cy + 14):
        for x in range(20, 84):
            c.px(x, y, "lm" if (x + y) % 9 else "ld")
        c.px(20, y, "lt")
    for x in range(20, 84):
        c.px(x, cy - 26, "lt")
    for i in range(90):
        th = max(1, 12 - i // 8)
        for t in range(th):
            c.px(84 + i, cy - 12 + t + i // 12, "lt" if t == 0 else ("ld" if t == th - 1 else "lm"))
    for y in range(cy - 8, cy + 6, 3):
        c.px(176, y, "um2")


def _band1(mods: list[Image.Image]) -> Image.Image:
    """Band 1 (pinned under the Cloister, 1392 x 1008): 05's dark ember rock under the whole deck (tiled, mirrored), the arcade's footings
    at the top, and the vertebra column at the east edge (the modules stacked)."""
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    import bg_convert as bc
    w, h = 1392, 1008
    m = Image.open(MOCK / "05_phase3_fall_66.png").convert("RGB")
    rock_src = m.crop((330, 60, 440, 560))
    rock_t = bc.convert(rock_src.resize((220, h), Image.BICUBIC), (220, h), gain=0.5, sat=0.8, dither=10,
                        pal=bc.bg_palette(90.0, allow=("ichor_1", "umbra_2")))
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    for i, tx in enumerate(range(0, w - W + 40, 220)):
        out.alpha_composite(rock_t if i % 2 == 0 else rock_t.transpose(Image.FLIP_LEFT_RIGHT), (tx, 0))
    c = Cv(w, h)
    c.im = out
    c.p = out.load()
    for x0 in range(0, w - 340, 64):
        for y in range(0, 70 + (x0 * 13) % 40):
            for x in range(x0 + 26, x0 + 38):
                c.px(x, y, "g4" if x < x0 + 30 else "g3")
    for k in range(0, h, FH):
        out.alpha_composite(mods[(k // FH) % 2], (w - W, k))
    return out


if __name__ == "__main__":
    main()
