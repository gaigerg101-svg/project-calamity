#!/usr/bin/env python3
"""Run 58 lane Y: one grid of a batch's candidates (each at 1x on a dusk-grey ground, the hero's idle beside the first for scale, the
index under each) and the same grid at 3x. python tools/r58y/cands.py <dir> <name> <out_png> [--cols=8]"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]


def main() -> int:
    d, name, outp = Path(sys.argv[1]), sys.argv[2], Path(sys.argv[3])
    cols = int(next((a[7:] for a in sys.argv if a.startswith("--cols=")), "8"))
    files = sorted(d.glob(f"{name}_*.png"), key=lambda p: int(p.stem.rsplit("_", 1)[1]))
    ims = [Image.open(f).convert("RGBA") for f in files]
    cw = max(i.width for i in ims) + 6
    ch = max(i.height for i in ims) + 12
    hero = Image.open(ROOT / "proofs/r58/y/src/hero_idle_1x.png").convert("RGBA")
    rows = (len(ims) + cols - 1) // cols
    W = cols * cw + hero.width + 8
    H = max(rows * ch, hero.height + 4)
    out = Image.new("RGBA", (W, H), (78, 68, 96, 255))
    out.alpha_composite(hero, (2, H - hero.height - 2) if rows == 1 else (2, ch - 12 - hero.height + 2))
    dr = ImageDraw.Draw(out)
    for k, im in enumerate(ims):
        x = hero.width + 8 + (k % cols) * cw
        y = (k // cols) * ch
        out.alpha_composite(im, (x, y + (ch - 12 - im.height)))
        dr.text((x, y + ch - 11), str(k), fill=(240, 235, 220, 255))
    out.save(outp)
    out.resize((W * 3, H * 3), Image.NEAREST).save(outp.with_name(outp.stem.replace("_1x", "") + "_3x.png"))
    return 0


if __name__ == "__main__":
    sys.exit(main())
