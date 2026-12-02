#!/usr/bin/env python3
"""Run 17 lane C: the Cloister's (`ledge`) middle layers from mock-up 04, as low-contrast silhouettes (GG: buildings stay quiet; bone,
sky, light and weather lead). The far sky is the shared one (tools/r17c/sky_art.py).

  mid_far   1024 x 432 (30%): 04's far academy (the spired castle on its rock, the aqueduct) cut out of its sky by value, darkened
  mid_near  1280 x 496 (51%): 04's bell tower two thirds along (the Cloister's east end, the Edge side) and its west arcade, cut the same way

A cut-out keeps the pixels darker than the sky behind them (the sky's value is measured per column from the crop's top rows), then the
palette snap with a cap far under the fighters' band.

    python tools/r17c/cloister_art.py [out_dir]
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageFilter

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bg_convert as bc  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
MOCK = Path("C:/Users/gaige/calamity-demo-3/docs/art_ref/finale_mockups")
OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "art/arenas/ledge"
MID_FAR = (1024, 432)
MID_NEAR = (1280, 496)
DECK_FROM_BOTTOM = 80


def cutout(src: Image.Image, margin: float, sky_rows: int = 6, close: int = 5) -> Image.Image:
    """Alpha by value: a pixel is building if it is `margin` darker than the sky's value in its column (the sky's value is the brightest of
    a blurred copy's top `sky_rows` rows nearby)."""
    rgb = src.convert("RGB")
    blur = rgb.filter(ImageFilter.GaussianBlur(4))
    w, h = rgb.size
    bp = blur.load()
    sky = []
    for x in range(w):
        sky.append(max(bc.luma(bp[x, y]) for y in range(0, min(h, sky_rows))))
    out = rgb.convert("RGBA")
    op = out.load()
    rp = rgb.load()
    for y in range(h):
        for x in range(w):
            v = bc.luma(rp[x, y])
            op[x, y] = rp[x, y] + ((255,) if v < sky[x] - margin else (0,))
    # a morphological close then open on the alpha: holes inside a building fill, lone specks of sky-dark cloud go
    alpha = out.getchannel("A").filter(ImageFilter.MaxFilter(close)).filter(ImageFilter.MinFilter(close))
    alpha = alpha.filter(ImageFilter.MinFilter(3)).filter(ImageFilter.MaxFilter(3))
    out.putalpha(alpha.point(lambda v: 255 if v > 127 else 0))
    return out


def fill_holes(img: Image.Image, max_px: int, fill: tuple[int, int, int]) -> None:
    """Session 5: sky that shows through a building in small holes (the cut-out's speckle) becomes stone; big openings (the belfry's
    arch) stay open. A hole is a 4-connected clear region that does not touch the plate's border and is under `max_px` pixels."""
    w, h = img.size
    p = img.load()
    seen = bytearray(w * h)
    for y0 in range(h):
        for x0 in range(w):
            if seen[y0 * w + x0] or p[x0, y0][3] != 0:
                continue
            stack = [(x0, y0)]
            seen[y0 * w + x0] = 1
            comp = []
            edge = False
            while stack:
                x, y = stack.pop()
                comp.append((x, y))
                if x == 0 or y == 0 or x == w - 1 or y == h - 1:
                    edge = True
                for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                    if 0 <= nx < w and 0 <= ny < h and not seen[ny * w + nx] and p[nx, ny][3] == 0:
                        seen[ny * w + nx] = 1
                        stack.append((nx, ny))
            if not edge and len(comp) < max_px:
                hole = set(comp)
                for (x, y) in comp:
                    # the nearest stone on the same row (left, then right), else the flat fill: no flat dark patches
                    c = None
                    for d in range(1, 24):
                        for xx in (x - d, x + d):
                            if 0 <= xx < w and (xx, y) not in hole and p[xx, y][3]:
                                c = p[xx, y]
                                break
                        if c is not None:
                            break
                    p[x, y] = c if c is not None else fill + (255,)


def damage(tower: Image.Image, stage: int, ox: int, oy: int) -> Image.Image:
    """Session 5 (the lead: the Cloister's look changes with its health, 04/11's storm): s1 the tower cracks (dark seams with a dim Ichor
    core, never danger crimson); s2 the bell has fallen (the belfry opening is empty sky, a snapped rope end hangs) and the right spire is
    broken off at a slant. `ox, oy`: the tower's crop origin in the plate."""
    import random
    img = tower.copy()
    p = img.load()
    w, h = img.size
    rng = random.Random(4 + stage)
    for _ in range(4 if stage == 1 else 7):
        x = rng.randint(20, w - 30)
        y = rng.randint(60, h - 60)
        for s in range(rng.randint(30, 70)):
            if 0 <= x < w and 0 <= y < h and p[x, y][3]:
                p[x, y] = (138, 68, 16, 255) if s % 3 == 0 else (19, 18, 28, 255)
                if x + 1 < w and p[x + 1, y][3]:
                    p[x + 1, y] = (29, 27, 41, 255)
            y += 1
            if rng.random() < 0.4:
                x += rng.choice((-1, 1))
    if stage >= 2:
        # the bell is gone: its own silhouette (a bell shape, crop centre x 128, crown y 104, lip y 226, half width 18 to 40) is cleared, so
        # the belfry's arch frames empty storm; a snapped rope end hangs from the beam
        for y in range(100, 252):
            t = (y - 100) / 126.0
            half = 16 + int(26 * min(1.0, t) ** 1.6) + (6 if y > 220 else 0)
            for x in range(128 - half, 140 + half + 1):  # the bell hangs a little to the right of the arch's middle
                if 0 <= x < w:
                    p[x, y] = (0, 0, 0, 0)
        for y in range(92, 118):
            p[127, y] = (75, 67, 87, 255)
            if y > 112:
                p[126 + (y % 2), y] = (75, 67, 87, 255)
        # the right pinnacle: snapped, a ragged slanted break
        for x in range(178, w):
            cut = 52 - (x - 178) // 2 + (3 if x % 4 == 0 else 0) - (2 if x % 3 == 0 else 0)
            for y in range(0, max(0, cut)):
                p[x, y] = (0, 0, 0, 0)
    return img


def place(plate: Image.Image, piece: Image.Image, x: int, bottom: int) -> None:
    plate.alpha_composite(piece, (x, bottom - piece.height))


def save(img: Image.Image, stage: int, layer: str) -> None:
    d = OUT / f"s{stage}"
    d.mkdir(parents=True, exist_ok=True)
    img.save(d / f"{layer}.png")
    print(d / f"{layer}.png", img.size)


def main() -> None:
    m = Image.open(MOCK / "04_phase2_cloister_100.png").convert("RGB")
    dark = bc.bg_palette(70.0)
    # mid_far: the far castle and its aqueduct (04 x 430..860, y 150..330), shown at 0.9, its foot under the deck line
    far_src = m.crop((430, 120, 860, 285))  # above the walkway's statues and posts
    far_src = far_src.resize((round(far_src.width * 0.9), round(far_src.height * 0.9)), Image.BOX)
    cut = cutout(far_src, 10.0)
    snapped = bc.convert(cut, cut.size, gain=0.62, sat=0.8, dither=8, pal=dark, clean=True)
    plate = Image.new("RGBA", MID_FAR, (0, 0, 0, 0))
    floor_line = MID_FAR[1] - DECK_FROM_BOTTOM
    place(plate, snapped, 360, floor_line + 30)
    place(plate, snapped.transpose(Image.FLIP_LEFT_RIGHT).crop((0, 40, snapped.width, snapped.height)), 0, floor_line + 50)
    save(plate, 0, "mid_far")
    # mid_near: the bell tower (04 x 845..1068, y 0..330) two thirds along
    tower = m.crop((850, 6, 1068, 330))
    cut = cutout(tower, 6.0, sky_rows=3, close=9)
    # session 6 (critic B2: "the tower reads as a plain dark grey block"): one step lighter and its own range, so 04's arches, tracery,
    # pinnacles and lit windows read; still under the fighters' band cap and low contrast
    snapped = bc.convert(cut, cut.size, gain=0.78, sat=0.9, dither=8, pal=bc.bg_palette(100.0, allow=("ichor_1",)), clean=True)
    fill_holes(snapped, 600, (29, 27, 41))
    floor_line = MID_NEAR[1] - DECK_FROM_BOTTOM
    for st in (0, 1, 2):
        plate = Image.new("RGBA", MID_NEAR, (0, 0, 0, 0))
        place(plate, snapped if st == 0 else damage(snapped, st, 0, 0), 820, floor_line + 20)
        save(plate, st, "mid_near")


if __name__ == "__main__":
    main()
