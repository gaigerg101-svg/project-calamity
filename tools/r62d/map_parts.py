"""Run 62 D: the map's emblems and boss icons: a picked candidate set on a dark round plate, alpha 0/255, no gold.

python tools/r62d/map_parts.py grid <kind>            -> proofs/r62/d/cands/grid_<kind>.png (every candidate on its plate, 2x, numbered)
python tools/r62d/map_parts.py build <kind>=<index> ...  -> art/ui/r62/map/<file>.png (the plated pick) and the 1x / 3x sheet on map C

Plates: an area emblem is 40x40 (ink outline #0b0912, a 1 px rim, a dark plate, the 32 px icon on top);
a boss icon is 32x32 (the same with a crimson rim, the 28 px head on top). M's code draws the states over them.
"""
from __future__ import annotations

import colorsys
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
CANDS = ROOT / "proofs/r62/d/cands"
OUT = ROOT / "art/ui/r62/map"
SHEETS = ROOT / "proofs/r62/d"
MAP_BG = OUT / "map_bg.png"

INK = (0x0B, 0x09, 0x12, 255)
PLATE = (0x2E, 0x27, 0x42, 255)  # dusk (night hid the dark icons)
RIM_AREA = (0x76, 0x6C, 0x98, 255)  # lavender
RIM_BOSS = (0x9A, 0x1D, 0x3C, 255)  # ferrum_2: crimson = a fight
AREAS = ["home", "forest", "deep", "snow", "wasteland", "cairnspire"]
BOSSES = {"serpent": "deep", "rimefang": "snow", "procession": "wasteland", "headmaster": "cairnspire"}
CENTRES = {"home": (60, 225), "forest": (190, 215), "deep": (290, 235), "snow": (380, 195),
           "wasteland": (510, 235), "cairnspire": (600, 80)}
BOSS_DY = -38


def is_gold(c: tuple[int, int, int, int]) -> bool:
    h, s, v = colorsys.rgb_to_hsv(c[0] / 255.0, c[1] / 255.0, c[2] / 255.0)
    return c[3] > 0 and 38.0 / 360.0 <= h <= 65.0 / 360.0 and s > 0.35 and v > 0.80


def hard_alpha(im: Image.Image) -> Image.Image:
    im = im.convert("RGBA")
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            px[x, y] = (r, g, b, 255) if a >= 128 else (0, 0, 0, 0)
    return im


def de_gold(im: Image.Image) -> tuple[Image.Image, int]:
    """Any gold pixel becomes the amber ichor_2 (#e08a14) or its shade: gold means parry only."""
    px = im.load()
    n = 0
    for y in range(im.height):
        for x in range(im.width):
            c = px[x, y]
            if is_gold(c):
                px[x, y] = (0xE0, 0x8A, 0x14, 255) if c[0] + c[1] + c[2] < 640 else (0xFF, 0x7A, 0x66, 255)
                n += 1
    return im, n


def plate(size: int, rim: tuple[int, int, int, int]) -> Image.Image:
    im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse((0, 0, size - 1, size - 1), fill=INK)
    d.ellipse((1, 1, size - 2, size - 2), fill=rim)
    d.ellipse((2, 2, size - 3, size - 3), fill=PLATE)
    return hard_alpha(im)


# A dark icon on a dark plate vanishes at 1x: lift the value of every icon pixel (hue and saturation kept), the ink stays ink.
LIFT = {"home": 1.55, "forest": 1.45, "deep": 1.0, "snow": 1.0, "wasteland": 1.6, "cairnspire": 1.35,
        "serpent": 1.35, "rimefang": 1.0, "procession": 1.15, "headmaster": 1.1}


def lift(im: Image.Image, k: float) -> Image.Image:
    if k == 1.0:
        return im
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            h, s, v = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
            if v < 0.09:  # the ink outline
                continue
            v2 = min(1.0, v * k) if v < 0.7 else v
            rr, gg, bb = colorsys.hsv_to_rgb(h, s, v2)
            px[x, y] = (int(rr * 255 + 0.5), int(gg * 255 + 0.5), int(bb * 255 + 0.5), 255)
    return im


def plated(kind: str, idx: int) -> tuple[Image.Image, int]:
    boss = kind in BOSSES
    size = 32 if boss else 40
    icon = hard_alpha(Image.open(CANDS / kind / ("c%02d.png" % idx)))
    icon = lift(icon, LIFT.get(kind, 1.0))
    icon, ngold = de_gold(icon)
    bb = icon.getbbox()
    base = plate(size, RIM_BOSS if boss else RIM_AREA)
    if bb is None:
        return base, ngold
    icon = icon.crop(bb)
    ox = (size - icon.width) // 2
    oy = (size - icon.height) // 2
    base.alpha_composite(icon, (ox, oy))
    return base, ngold


def grid(kind: str) -> None:
    tiles = []
    for i in range(64):
        p = CANDS / kind / ("c%02d.png" % i)
        if p.exists():
            tiles.append((i, plated(kind, i)[0]))
    s = tiles[0][1].width
    cell = s * 2 + 14
    sheet = Image.new("RGB", (8 * cell, ((len(tiles) + 7) // 8) * cell), (40, 36, 52))
    d = ImageDraw.Draw(sheet)
    for n, (i, t) in enumerate(tiles):
        x = (n % 8) * cell
        y = (n // 8) * cell
        big = t.resize((s * 2, s * 2), Image.NEAREST)
        sheet.paste(big, (x + 2, y + 12), big)
        d.text((x + 2, y), str(i), fill=(255, 255, 0))
    sheet.save(CANDS / ("grid_%s.png" % kind))
    print(CANDS / ("grid_%s.png" % kind))


def place_on_map(parts: dict[str, Image.Image]) -> Image.Image:
    bg = Image.open(MAP_BG).convert("RGBA")
    for k, im in parts.items():
        if k in BOSSES:
            cx, cy = CENTRES[BOSSES[k]]
            cy += BOSS_DY
        else:
            cx, cy = CENTRES[k]
        bg.alpha_composite(im, (cx - im.width // 2, cy - im.height // 2))
    return bg


def build(picks: list[str]) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    parts: dict[str, Image.Image] = {}
    for p in picks:
        k, i = p.split("=")
        im, ng = plated(k, int(i))
        name = ("boss_%s.png" % k) if k in BOSSES else ("emblem_%s.png" % k)
        im.save(OUT / name)
        parts[k] = im
        print("%s <- %s c%02d (gold pixels recoloured: %d)" % (OUT / name, k, int(i), ng))
    on = place_on_map(parts).convert("RGB")
    on.save(SHEETS / "map_parts_1x.png")
    on.resize((1920, 1080), Image.NEAREST).save(SHEETS / "map_parts_3x.png")
    print(SHEETS / "map_parts_1x.png")


if __name__ == "__main__":
    if sys.argv[1] == "grid":
        for k in sys.argv[2:]:
            grid(k)
    elif sys.argv[1] == "build":
        build(sys.argv[2:])
