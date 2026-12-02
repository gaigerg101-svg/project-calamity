#!/usr/bin/env python3
"""Run 58 lane Y: the style frame sheet (batch 01): three candidate training places, each one whole 640x360 screen (its painted
background, the play layer's floor strip, one gate, one teaching plate, one trainer object, the hero's idle drawing at 1x), beside
the town and the old yard's far band at 1x.

    python tools/r58y/styleframe.py

Reads proofs/r58/y/raw01/{bgA,bgB,bgC}_0.png and cut{A,B,C}/ (tools/r58y/kitcut.py); writes
proofs/r58/y/batches/01_styleframe_1x.png (+ each candidate alone: 01_cand<A|B|C>_1x.png). Every picture is snapped to
art/palette.json (`extended` for the backgrounds and the kit); alpha 0 or 255.
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/r56b"))
import tone  # noqa: E402  (Run 56 lane B's palette snap, reused by path)

RAW = ROOT / "proofs/r58/y/raw01"
OUT = ROOT / "proofs/r58/y/batches"
HERO = ROOT / "proofs/r58/y/src/hero_idle_1x.png"
MAIN = Path("C:/Users/gaige/calamity-demo-3")
GROUND_Y = 312

# a 3x5 pixel font for the key names on the plates (existing key names only)
FONT = {
    "S": ["111", "100", "111", "001", "111"], "P": ["111", "101", "111", "100", "100"], "A": ["010", "101", "111", "101", "101"],
    "C": ["111", "100", "100", "100", "111"], "E": ["111", "100", "110", "100", "111"], "F": ["111", "100", "110", "100", "100"],
    "L": ["100", "100", "100", "100", "111"], "D": ["110", "101", "101", "101", "110"],
}


def snap_rgba(im: Image.Image, kind: str = "bg") -> Image.Image:
    a = np.array(im.convert("RGBA"))
    rgb = a[..., :3].reshape(-1, 3).astype(float)
    pal = tone.palette(kind)
    out = np.empty_like(rgb)
    for i in range(0, len(rgb), 20000):
        out[i:i + 20000] = tone.snap(rgb[i:i + 20000], pal)
    a[..., :3] = out.reshape(a.shape[:2] + (3,)).astype(np.uint8)
    a[..., 3] = np.where(a[..., 3] >= 128, 255, 0)
    return Image.fromarray(a)


def keycap(word: str, ink: tuple[int, int, int], face: tuple[int, int, int]) -> Image.Image:
    w = 4 * len(word) + 5
    im = Image.new("RGBA", (w, 11), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle((0, 0, w - 1, 10), fill=ink + (255,))
    d.rectangle((1, 1, w - 2, 8), fill=face + (255,))
    x = 3
    for ch in word:
        for r, row in enumerate(FONT[ch]):
            for c, bit in enumerate(row):
                if bit == "1":
                    im.putpixel((x + c, 2 + r), ink + (255,))
        x += 4
    return im


def jump_glyph(ink: tuple[int, int, int]) -> Image.Image:
    """A tiny pictogram: a figure over an up arrow (jump)."""
    rows = [
        "...1...",
        "..111..",
        ".1.1.1.",
        "...1...",
        "...1...",
        ".......",
        "..1.1..",
        ".1...1.",
    ]
    im = Image.new("RGBA", (7, len(rows)), (0, 0, 0, 0))
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch == "1":
                im.putpixel((x, y), ink + (255,))
    return im


def engrave(plate: Image.Image, word: str) -> Image.Image:
    """Cut the key and the pictogram into the plate's face (the darkest and a light tone of the plate's own colours)."""
    a = np.array(plate)
    op = a[..., 3] > 0
    lums = tone.lum(a[..., :3].astype(float))[op]
    cols = a[..., :3][op]
    ink = tuple(int(v) for v in cols[lums.argmin()])
    face = tuple(int(v) for v in cols[np.argsort(lums)[int(len(lums) * 0.85)]])
    cap = keycap(word, ink, face)
    g = jump_glyph(ink)
    out = plate.copy()
    w, h = plate.size
    cx = w // 2
    out.alpha_composite(cap, (cx - cap.width // 2, max(2, h // 5)))
    out.alpha_composite(g, (cx - g.width // 2, max(2, h // 5) + 13))
    return out


def candidate(k: str, crop: tuple[int, int], gate_x: int, plate_x: int, post_x: int, hero_x: int) -> Image.Image:
    bg = Image.open(RAW / f"bg{k}_0.png").convert("RGBA")
    bg = bg.crop((crop[0], crop[1], crop[0] + 640, crop[1] + 360))
    frame = snap_rgba(bg)
    cut = RAW / f"cut{k}"
    floor = snap_rgba(Image.open(cut / "floor.png"))
    gate, plate, post = (snap_rgba(Image.open(cut / f"obj_{i}.png")) for i in range(3))
    plate = engrave(plate, "SPACE")
    # the floor strip tiled from GROUND_Y; under it the strip's darkest row
    fa = np.array(floor)
    x = 0
    while x < 640:
        frame.alpha_composite(floor, (x, GROUND_Y))
        x += floor.width
    below = GROUND_Y + floor.height
    if below < 360:
        dark = Image.new("RGBA", (640, 360 - below), tuple(int(v) for v in fa[-1, fa.shape[1] // 2, :3]) + (255,))
        frame.alpha_composite(dark, (0, below))
    for img, cx in ((plate, plate_x), (post, post_x), (gate, gate_x)):
        frame.alpha_composite(img, (cx - img.width // 2, GROUND_Y - img.height))
    hero = Image.open(HERO).convert("RGBA")
    frame.alpha_composite(hero, (hero_x - hero.width // 2, GROUND_Y - hero.height))
    return frame


def label(im: Image.Image, text: str) -> Image.Image:
    out = Image.new("RGBA", (im.width, im.height + 14), (12, 10, 18, 255))
    out.alpha_composite(im, (0, 14))
    ImageDraw.Draw(out).text((4, 1), text, fill=(230, 225, 235, 255))
    return out


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    cands = {
        "A": candidate("A", (24, 0), 500, 120, 330, 230),
        "B": candidate("B", (24, 0), 520, 120, 330, 230),
        "C": candidate("C", (24, 0), 520, 110, 330, 230),
    }
    for k, im in cands.items():
        im.save(OUT / f"01_cand{k}_1x.png")
    town = Image.open(ROOT / "proofs/r58/y/src/town_cam0_1x.png").convert("RGBA")
    yard = Image.open(MAIN / "art/arenas/training31/far.png").convert("RGBA")
    tiles = [
        label(town, "TOWN (today, camera 0)"), label(yard, "OLD YARD far band (today)"),
        label(cands["A"], "A  THE TERRACES: practice terraces on the cliff under the academy"),
        label(cands["B"], "B  THE DRY AQUEDUCT: a drained aqueduct court on the grounds"),
        label(cands["C"], "C  THE BELL LOFT: the training loft in the academy's bell tower"),
    ]
    W = 640 * 2 + 8
    H = (374 + 8) * 3
    sheet = Image.new("RGBA", (W, H), (12, 10, 18, 255))
    pos = [(0, 0), (648, 0), (0, 382), (648, 382), (0, 764)]
    for t, p in zip(tiles, pos):
        sheet.alpha_composite(t, p)
    sheet.convert("RGB").save(OUT / "01_styleframe_1x.png")
    print(OUT / "01_styleframe_1x.png")
    return 0


if __name__ == "__main__":
    sys.exit(main())
