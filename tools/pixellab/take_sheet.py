#!/usr/bin/env python3
"""take_sheet: one contact sheet of PixelLab takes (frames side by side, 3x, frame numbers) to PICK frames by eye (never by name).

    python -I tools/pixellab/take_sheet.py out.png takeA takeB ...      (takes live in assets/wip/hero_pixellab/takes/<name>/raw/f00.png ...)
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageDraw

T = Path(__file__).resolve().parent.parent.parent / "assets" / "wip" / "hero_pixellab" / "takes"


def main() -> int:
    out = Path(sys.argv[1])
    names = sys.argv[2:]
    k = 3
    rows = []
    for n in names:
        fr = [Image.open(p).convert("RGBA") for p in sorted((T / n / "raw").glob("f*.png"))]
        rows.append((n, fr))
    cw = max(f.width for _, fr in rows for f in fr)
    ch = max(f.height for _, fr in rows for f in fr)
    cols = max(len(fr) for _, fr in rows)
    sheet = Image.new("RGBA", (70 + cols * (cw * k + 4), len(rows) * (ch * k + 14)), (56, 54, 70, 255))
    d = ImageDraw.Draw(sheet)
    for r, (n, fr) in enumerate(rows):
        y = r * (ch * k + 14)
        d.text((2, y + 2), n[3:] if n.startswith("s2_") else n, fill=(255, 235, 120))
        for i, f in enumerate(fr):
            x = 70 + i * (cw * k + 4)
            d.text((x + 2, y + 2), str(i), fill=(120, 255, 160))
            bg = Image.new("RGBA", f.size, (84, 80, 100, 255))
            bg.alpha_composite(f)
            sheet.alpha_composite(bg.resize((f.width * k, f.height * k), Image.NEAREST), (x, y + 12))
    sheet.convert("RGB").save(out)
    print(out, sheet.size)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
