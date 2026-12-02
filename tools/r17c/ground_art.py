#!/usr/bin/env python3
"""Run 17 lane C: the Bottom (the ending's ground, FINALE_WORLD.md C4) from GG's mock-up 06: the ribcage arches marching off, the amber
Ichor lake with the figures under its surface, the dawn sky (pink-gold, a low sun), the broken statue head on the shore, mist on the water,
the stony shore he lands on. One picture behind the ground, 1184 x 662 at x 2460, y 843 (06's shore line on the ground line y 1376).
Palette: the dawn ramps (never parry gold: nothing over yard_10's value), the lake in ichor_1 / umbra_2 / umbra_3 at most.

    python tools/r17c/ground_art.py [out.png]
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageFilter

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bg_convert as bc  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
MOCK = Path("C:/Users/gaige/calamity-demo-3/docs/art_ref/finale_mockups")
OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "art/arenas/fall/ground/bottom.png"
SIZE = (1184, 662)


AMBER = ["#1d1b29", "#3b221f", "#6b4230", "#8a4410", "#9c6a42", "#c97f6e", "#dc9a64"]  ## the lake: dark water to the sunlit amber
DUSK = ["#1d1b29", "#31244f", "#5b3d6e", "#774a78", "#94587a", "#b0687a", "#c97f6e"]  ## the sky's reflection on it: violet to rose
BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]


def _ramp(hexes: list[str]) -> list[tuple[tuple[int, int, int], float]]:
    out = []
    for h in hexes:
        c = (int(h[1:3], 16), int(h[3:5], 16), int(h[5:7], 16))
        out.append((c, bc.luma(c)))
    return sorted(out, key=lambda e: e[1])


def lake_pixels(src: Image.Image) -> Image.Image:
    """Session 4 (the lead: "blocky rectangular streaks, posterised bands"): the lake drawn as water, not snapped: each pixel's value is
    dithered between the TWO nearest steps of one ramp (4x4 ordered: smooth tone, no flat bands), the ramp chosen by its hue (amber
    water or the violet-rose reflection of the sky), and every row is shifted sideways by a small ripple so it reads as moving water."""
    import math
    am, du = _ramp(AMBER), _ramp(DUSK)
    w, h = src.size
    sp = src.load()
    out = Image.new("RGBA", (w, h))
    op = out.load()
    for y in range(h):
        shift0 = round(3 * math.sin(y * 0.9) + 2 * math.sin(y * 0.37))
        for x in range(w):
            shift = 0 if (x >= STATUE_X - 24 and LAKE_Y0 + y > 430) else shift0  # no ripple pulls the statue's stone into the water
            r, g, b = sp[min(w - 1, max(0, x + shift)), y][:3]
            ramp = du if b > g + 6 else am
            l = bc.luma((r, g, b)) * 0.86
            c = ramp[0][0]
            for i in range(len(ramp) - 1):
                lo, hi = ramp[i], ramp[i + 1]
                if l <= hi[1] or i == len(ramp) - 2:
                    t = max(0.0, min(1.0, (l - lo[1]) / max(1.0, hi[1] - lo[1])))
                    c = hi[0] if BAYER[(y % 4) * 4 + (x % 4)] / 16.0 < t else lo[0]
                    break
            op[x, y] = (c[0], c[1], c[2], 255)
    return out


LAKE_Y0, LAKE_Y1 = 396, 560
STATUE_X = 800


def main() -> None:
    m = Image.open(MOCK / "06_the_bottom_dawn.png").convert("RGB")
    # the bottom-left "Edit" and bottom-right share buttons sit on the shore (y > 480): paint the shore under them from its own rows
    src = m.copy()
    shore = m.crop((160, 500, 900, 597))
    src.paste(shore.crop((0, 0, 150, 97)), (10, 500))
    src.paste(m.crop((825, 500, 945, 597)), (945, 500))  # the shore just west of the button, so no lighter patch
    pal = bc.bg_palette(176.0, allow=("ichor_1", "umbra_2", "umbra_3"))
    big = src.resize(SIZE, Image.BICUBIC)
    # the lead: the lake read as posterised bands. Under the horizon (06 y 360 -> 399 here) the picture is softened first and dithered
    # harder, so the amber water steps through its tones in an ordered pattern instead of flat stripes.
    lake = big.crop((0, LAKE_Y0, SIZE[0], LAKE_Y1)).filter(ImageFilter.GaussianBlur(1.6))
    big.paste(lake.crop((0, 0, STATUE_X, lake.height)), (0, LAKE_Y0))  # the statue's head (east of STATUE_X low down) stays sharp
    img = bc.convert(big, SIZE, gain=0.95, sat=1.1, dither=12, pal=pal)
    water = lake_pixels(lake)
    # only the water: a pixel of the lake band whose source is not amber or sky-pink (the shore's rocks, the ribs' feet) keeps the plain snap
    lp = lake.load()
    wp = water.load()
    ip = img.load()
    for y in range(water.height):
        for x in range(water.width):
            r, g, b = lp[x, y][:3]
            if x >= STATUE_X and LAKE_Y0 + y > 430:
                if r > b + 30 and r > g + 20:
                    ip[x, LAKE_Y0 + y] = wp[x, y]  # 06's statue head lies in the shallows: only clearly amber water round it, never its stone
                continue
            if r > b + 10 or (r > 140 and r > b and b > g + 6):  # amber water or its rose reflection; never the grey-violet stone (the statue head)
                ip[x, LAKE_Y0 + y] = wp[x, y]
    OUT.parent.mkdir(parents=True, exist_ok=True)
    img.save(OUT)
    print(OUT, img.size)


if __name__ == "__main__":
    main()
