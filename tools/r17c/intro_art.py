#!/usr/bin/env python3
"""Run 17 lane C: backdrops for the two spaces GG sees before the Hall (the lead's item 5), dim and low contrast behind the play layer:
  art/arenas/opening/sky.png   640 x 663: mock-up 01's academy on its spine-pillar over the sea of cloud, at night (the opening's fall
                               drifts down it as he falls)
  art/arenas/landing/far.png   960 x 360: mock-up 14's middle tiers (the statue arcade, the terraces), far away (50% parallax)
    python tools/r17c/intro_art.py
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageEnhance

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bg_convert as bc  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
MOCK = Path("C:/Users/gaige/calamity-demo-3/docs/art_ref/finale_mockups")


def night(img: Image.Image, k: float) -> Image.Image:
    """Toward a night grade: less saturation, a blue-violet cast, value scaled by k (low contrast behind the play layer)."""
    img = ImageEnhance.Color(img).enhance(0.6)
    img = ImageEnhance.Contrast(img).enhance(0.7)
    p = img.load()
    for y in range(img.height):
        for x in range(img.width):
            r, g, b = p[x, y][:3]
            p[x, y] = (int(r * k * 0.9), int(g * k * 0.88), int(b * k * 1.08))
    return img


def main() -> None:
    dim = bc.bg_palette(70.0)
    m01 = Image.open(MOCK / "01_cairnspire_establishing.png").convert("RGB").crop((330, 0, 1000, 700))
    sky = night(m01.resize((640, 628), Image.BOX), 0.55)
    full = Image.new("RGB", (640, 663), (16, 13, 24))
    full.paste(sky, (0, 0))
    full.paste(sky.crop((0, 593, 640, 628)).transpose(Image.FLIP_TOP_BOTTOM), (0, 628))
    out = ROOT / "art/arenas/opening/sky.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    bc.convert(full, full.size, gain=1.0, sat=0.9, dither=10, pal=dim).save(out)
    print(out)
    m14 = Image.open(MOCK / "14_cutaway_pixel_top.png").convert("RGB").crop((0, 150, 513, 340))
    far = night(m14.resize((960, 356), Image.BICUBIC), 0.42)  # pass 2: at 0.58 the purple arcade was as bright as the fighters
    plate = Image.new("RGB", (960, 360), (11, 9, 18))
    plate.paste(far, (0, 0))
    out = ROOT / "art/arenas/landing/far.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    bc.convert(plate, plate.size, gain=1.0, sat=0.55, dither=8, pal=bc.bg_palette(48.0)).save(out)
    print(out)


if __name__ == "__main__":
    main()
