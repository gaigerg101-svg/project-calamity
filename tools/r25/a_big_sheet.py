#!/usr/bin/env python3
"""Run 25 lane A: lays out the big moment's live stills (tools/r25/a_live_big.gd) as pick sheets and strips.
  python tools/r25/a_big_sheet.py <stills dir> <out dir> [--strip=<kind>:<look>]
Pick sheet per kind: rows K (Run 24) / A / B / C, columns = ticks 0, 5, 15, 30, 45, 60, 90, each a crop round the hero at 3x, plus the card.
Strip (--strip=boots:C): every still of one moment (12 fps), cropped at 2x, in one row of up to 25 tiles."""
from __future__ import annotations

import re
import sys
from pathlib import Path

from PIL import Image, ImageDraw

CW, CH = 150, 120  # crop round his feet: 60 left, 90 right, 96 up, 24 down
CARD = (200, 36, 440, 60)
TICKS = [0, 5, 15, 30, 45, 60, 90]
WHY = {"K": "K = OFF: Run 24 (the weapon's column + drawing; a reward: the card only)", "A": "A: the dim, the light, two solid rings, the item flies into his hand",
       "B": "B: the dim, the light, 8 rays, the item flies into his hand", "C": "C: the dim, the light, the banded halo + rings + rays"}


def main() -> int:
    src = Path(sys.argv[1])
    out = Path(sys.argv[2])
    out.mkdir(parents=True, exist_ok=True)
    pos: dict[tuple[str, str, int], tuple[int, int]] = {}
    log = src / "shots.txt"
    if log.exists():
        for line in log.read_text().splitlines():
            m = re.match(r"R25A SHOT (\w+) (\w) (\d+) (-?\d+) (-?\d+)", line)
            if m:
                pos[(m[1], m[2], int(m[3]))] = (int(m[4]), int(m[5]))
    strips = [a.split("=", 1)[1] for a in sys.argv[3:] if a.startswith("--strip=")]
    kinds = sorted({p.name.split("_")[1] for p in src.glob("b_*_*_*.png")})
    for kind in kinds:
        looks = sorted({p.name.split("_")[2] for p in src.glob(f"b_{kind}_*_*.png")}, key=lambda s: "KABC".find(s))
        S = 3
        tile_w, tile_h = CW * S, CH * S
        card_w, card_h = (CARD[2] - CARD[0]) * 2, (CARD[3] - CARD[1]) * 2
        W = 260 + len(TICKS) * (tile_w + 6)
        H = 30 + len(looks) * (tile_h + card_h + 30)
        sheet = Image.new("RGB", (W, H), (24, 22, 30))
        d = ImageDraw.Draw(sheet)
        y = 30
        for look in looks:
            d.text((8, y + 8), WHY.get(look, look)[:40], fill=(230, 230, 230))
            d.text((8, y + 24), WHY.get(look, look)[40:80], fill=(230, 230, 230))
            d.text((8, y + 40), WHY.get(look, look)[80:], fill=(230, 230, 230))
            for i, t in enumerate(TICKS):
                p = src / f"b_{kind}_{look}_{t:03d}.png"
                if not p.exists():
                    continue
                im = Image.open(p).convert("RGB")
                hx, hy = pos.get((kind, look, t), (320, 300))
                crop = im.crop((hx - 60, hy - 96, hx - 60 + CW, hy - 96 + CH)).resize((tile_w, tile_h), Image.NEAREST)
                x = 260 + i * (tile_w + 6)
                sheet.paste(crop, (x, y))
                d.text((x + 4, y + 4), f"t{t}", fill=(255, 255, 255))
                if i == 3:
                    sheet.paste(im.crop(CARD).resize((card_w, card_h), Image.NEAREST), (x, y + tile_h + 4))
            y += tile_h + card_h + 30
        sheet.save(out / f"pick_{kind}.png")
        print("wrote", out / f"pick_{kind}.png")
    for s in strips:
        kind, look = s.split(":")
        files = sorted(src.glob(f"b_{kind}_{look}_*.png"))[:25]
        S = 2
        tiles = []
        for p in files:
            t = int(p.stem.split("_")[-1])
            im = Image.open(p).convert("RGB")
            hx, hy = pos.get((kind, look, t), (320, 300))
            tiles.append(im.crop((hx - 60, hy - 96, hx - 60 + CW, hy - 96 + CH)).resize((CW * S, CH * S), Image.NEAREST))
        cols = 7
        rows = (len(tiles) + cols - 1) // cols
        strip = Image.new("RGB", (cols * (CW * S + 4), rows * (CH * S + 4)), (24, 22, 30))
        for i, tl in enumerate(tiles):
            strip.paste(tl, ((i % cols) * (CW * S + 4), (i // cols) * (CH * S + 4)))
        strip.save(out / f"strip_{kind}_{look}.png")
        print("wrote", out / f"strip_{kind}_{look}.png")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
