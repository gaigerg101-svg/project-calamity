#!/usr/bin/env python3
"""Run 24 lane A: lays out the weapon moment's live stills (tools/r24/a_live_moment.gd) as one pick sheet per weapon:
rows K (OFF: the plain card) / A / B / C, columns = ticks, each a crop round the hero at 3x, plus the card strip at the top centre.
  python tools/r24/a_moment_sheet.py <stills dir> <out dir>
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

from PIL import Image, ImageDraw

CW, CH = 120, 110  # crop round his feet: 60 left/right, 92 up, 18 down
CARD = (220, 36, 420, 62)  # the card plate at the top centre
SCALE = 3
WHY = {"K": "K = OFF: the plain card only", "A": "A: the column + the burst", "B": "B: motes gather over his head into its drawing, it drops into his hand, the burst",
       "C": "C: the column + its drawing over his head dropping into his hand"}


def main() -> int:
    src, out = Path(sys.argv[1]), Path(sys.argv[2])
    out.mkdir(parents=True, exist_ok=True)
    pos: dict[tuple[str, str, int], tuple[int, int]] = {}
    for line in (src / "log.txt").read_text(encoding="utf-8", errors="replace").splitlines():
        m = re.search(r"R24A SHOT (\w+) (\w) (\d+) (-?\d+) (-?\d+)", line)
        if m:
            pos[(m[1], m[2], int(m[3]))] = (int(m[4]), int(m[5]))
    for key in ("grapple", "arcanum", "sagitta"):
        ticks = sorted({t for (k, _l, t) in pos if k == key})
        looks = ["K", "A", "B", "C"]
        cell_w, cell_h = CW * SCALE, CH * SCALE + (CARD[3] - CARD[1]) * 2
        sheet = Image.new("RGB", (len(ticks) * (cell_w + 6) + 6, len(looks) * (cell_h + 26) + 30), (20, 18, 28))
        d = ImageDraw.Draw(sheet)
        d.text((8, 8), f"weapon moment: {key}  (columns: ticks {ticks}; 3x crops; the card at 2x above each)", fill=(230, 230, 230))
        for r, look in enumerate(looks):
            y0 = 30 + r * (cell_h + 26)
            d.text((8, y0), WHY[look], fill=(230, 230, 230))
            for c, t in enumerate(ticks):
                f = src / f"m_{key}_{look}_{t:03d}.png"
                if not f.exists():
                    continue
                im = Image.open(f).convert("RGB")
                hx, hy = pos[(key, look, t)]
                crop = im.crop((hx - CW // 2, hy - 92, hx + CW // 2, hy + 18)).resize((CW * SCALE, CH * SCALE), Image.NEAREST)
                card = im.crop(CARD).resize(((CARD[2] - CARD[0]) * 2, (CARD[3] - CARD[1]) * 2), Image.NEAREST)
                x0 = 6 + c * (cell_w + 6)
                sheet.paste(card.crop((0, 0, min(cell_w, card.width), card.height)), (x0, y0 + 14))
                sheet.paste(crop, (x0, y0 + 14 + card.height))
                d.text((x0 + 4, y0 + 16 + card.height), f"t{t}", fill=(255, 255, 255))
        p = out / f"moment_{key}.png"
        sheet.save(p)
        print("wrote", p, sheet.size)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
