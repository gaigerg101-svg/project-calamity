#!/usr/bin/env python3
"""Run 17 C (the lead, walk_pre13: the procedural clouds read as a banded texture): the Fall's cloud layers CONVERTED from mock-up 05's torn
grey-violet masses (its right half), through bg_convert: the cloud is cut out of its darker sky by value (a soft threshold, then a 4x4 dither:
alpha 0/255), pushed to violet, lighter tops kept, low contrast. Two layers (c0 far, c1 near), three variants each; layer c2 is left empty.
    python tools/r17c/fall_clouds_conv.py [out_dir]
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageFilter

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bg_convert as bc  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
MOCK = Path("C:/Users/gaige/calamity-demo-3/docs/art_ref/finale_mockups")
OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "art/arenas/fall/clouds"
W, H = 1280, 240
BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
## crops clear of 05's floating debris (its balustrade at x 880-1040 y 20-140, the slab at x 920+ y 420+)
CROPS = {0: [(560, 150, 1068, 330), (520, 170, 1000, 340), (600, 140, 1068, 300)], 1: [(560, 330, 920, 560), (500, 360, 900, 560), (600, 320, 910, 520)]}


def layer(crop: tuple[int, int, int, int], gain: float, cut: float) -> Image.Image:
    m = Image.open(MOCK / "05_phase3_fall_66.png").convert("RGB").crop(crop)
    src = m.filter(ImageFilter.MedianFilter(5)).resize((W, H), Image.BOX)  # no mirror (it made a Rorschach); the median drops the rain
    soft = src.filter(ImageFilter.GaussianBlur(2))
    sp = soft.load()
    out = Image.new("RGBA", (W, H))
    p = src.load()
    op = out.load()
    for y in range(H):
        for x in range(W):
            l = bc.luma(sp[x, y])
            edge = min(y, H - 1 - y, x, W - 1 - x) / 28.0  # the tile's edges thin out in the dither: no straight seam where tiles meet
            t = (l - cut) / 40.0 * min(1.0, edge)
            if t <= 0 or BAYER[(y % 4) * 4 + (x % 4)] / 16.0 > t * 2.0:
                continue
            r, g, b = p[x, y]
            op[x, y] = (min(255, int(r * 0.92 + 4)), int(g * 0.86), min(255, int(b * 1.1 + 8)), 255)  # toward violet
    pal = [c for c in bc.bg_palette(118.0) if c[2] >= c[0]]  # cool colours only: 05's orange horizon glow read as embers in the fight
    return bc.convert(out, out.size, gain=gain, sat=1.15, dither=8, pal=pal, clean=True)


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for li, crops in CROPS.items():
        for v, c in enumerate(crops):
            layer(c, 0.72 if li == 0 else 0.86, 92.0 if li == 0 else 100.0).save(OUT / f"c{li}_{v}.png")
    for v in range(3):
        Image.new("RGBA", (W, H), (0, 0, 0, 0)).save(OUT / f"c2_{v}.png")
    print("clouds ->", OUT)


if __name__ == "__main__":
    main()
