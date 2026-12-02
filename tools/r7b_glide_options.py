#!/usr/bin/env python3
"""r7b_glide_options: Run 07 lane B. proofs/r7/b/glide_options.png: the glide-look candidates (pixelfx effects) next to the hero's falling drawing, at 3x, behind him, four moments of each.

    python -I tools/r7b_glide_options.py
"""
from __future__ import annotations

import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
WIP = ROOT / "assets" / "wip" / "fx"
APP = ROOT / "assets" / "approved" / "fx"
OUT = ROOT / "proofs" / "r7" / "b" / "glide_options.png"
CANDS = [
    ("calamity/dash-wind, rotated 90 deg (steel + white)", WIP / "glide_opt_wind" / "glide_opt_wind", (0, -28), [1, 3, 5, 7]),
    ("holy/feather-burst (ivory + gold)", APP / "holy_feather_burst" / "holy_feather_burst", (0, -24), [6, 16, 26, 36]),
    ("nature/leaf-storm (steel + white)", WIP / "glide_opt_leaves" / "glide_opt_leaves", (0, 0), [6, 24, 42, 60]),
]
S = 3


def font(n: int):
    try:
        return ImageFont.load_default(size=n)
    except TypeError:
        return ImageFont.load_default()


def main() -> None:
    hero = Image.open(ROOT / "assets" / "approved" / "hero_pl" / "jump_fall.png").convert("RGBA").crop((0, 0, 64, 64))
    f = font(13)
    CW, CH = 200, 190
    img = Image.new("RGBA", (4 * CW * 1 + 8, len(CANDS) * (CH + 24) + 6), (44, 42, 60, 255))
    d = ImageDraw.Draw(img)
    for r, (label, base, off, frames) in enumerate(CANDS):
        sheet = Image.open(str(base) + ".png").convert("RGBA")
        js = json.loads(Path(str(base) + ".json").read_text(encoding="utf-8"))
        piv = js["meta"]["pixelfx"]["pivot"]
        y0 = r * (CH + 24) + 4
        d.text((6, y0), label, fill=(255, 220, 120), font=f)
        for c, fi in enumerate(frames):
            fi = min(fi, len(js["frames"]) - 1)
            fr = js["frames"][fi]["frame"]
            cell = sheet.crop((fr["x"], fr["y"], fr["x"] + fr["w"], fr["y"] + fr["h"]))
            tile = Image.new("RGBA", (CW // S, CH // S), (0, 0, 0, 0))
            fx, fy = 32, 52  # the hero's feet inside the tile
            # the hero origin = feet; the effect's pivot sits at feet + offset
            tile.alpha_composite(cell, (fx + off[0] - piv[0], fy + off[1] - piv[1]))
            tile.alpha_composite(hero, (fx - 32, fy - 59))  # the body in front of the effect
            big = tile.resize((CW // S * S, CH // S * S), Image.NEAREST)
            img.alpha_composite(big, (c * CW + 4, y0 + 18))
            d.text((c * CW + 8, y0 + 20), f"frame {fi}", fill=(200, 200, 230), font=f)
    img.convert("RGB").save(OUT)
    print(OUT, img.size)


if __name__ == "__main__":
    main()
