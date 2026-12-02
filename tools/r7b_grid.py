#!/usr/bin/env python3
"""r7b_grid: Run 07 lane B. Every drawing of a clip at 6x with a pixel grid (lines every 8 px, numbered), to read a hand point off by eye.

    python -I tools/r7b_grid.py clip out.png [--cols 4] [--scale 6]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
STRIPS = ROOT / "assets" / "approved" / "hero_pl"
CLIPS = ROOT / "data" / "anim" / "hero_pl"


def main() -> int:
    a = sys.argv[1:]
    clip, out = a[0], a[1]
    cols = int(a[a.index("--cols") + 1]) if "--cols" in a else 4
    sc = int(a[a.index("--scale") + 1]) if "--scale" in a else 6
    js = json.loads((CLIPS / f"{clip}.json").read_text(encoding="utf-8"))
    st = Image.open(STRIPS / f"{clip}.png").convert("RGBA")
    n = len(js["holds"])
    cw, ch = js["cell"]
    try:
        f = ImageFont.load_default(size=11)
    except TypeError:
        f = ImageFont.load_default()
    rows = (n + cols - 1) // cols
    pad = 16
    W, H = cols * (cw * sc + pad), rows * (ch * sc + pad + 12)
    img = Image.new("RGBA", (W, H), (44, 42, 60, 255))
    d = ImageDraw.Draw(img)
    for i in range(n):
        x0, y0 = (i % cols) * (cw * sc + pad) + pad // 2, (i // cols) * (ch * sc + pad + 12) + 12
        cell = st.crop((i * cw, 0, (i + 1) * cw, ch)).resize((cw * sc, ch * sc), Image.NEAREST)
        img.alpha_composite(cell, (x0, y0))
        d.text((x0, y0 - 12), f"d{i}", fill=(255, 220, 120), font=f)
        for g in range(0, cw, 8):
            d.line([(x0 + g * sc, y0), (x0 + g * sc, y0 + ch * sc)], fill=(90, 90, 120), width=1)
            d.text((x0 + g * sc + 1, y0 + 1), str(g), fill=(150, 150, 180), font=f)
        for g in range(0, ch, 8):
            d.line([(x0, y0 + g * sc), (x0 + cw * sc, y0 + g * sc)], fill=(90, 90, 120), width=1)
            d.text((x0 + 1, y0 + g * sc + 1), str(g), fill=(150, 150, 180), font=f)
    img.convert("RGB").save(out)
    print(out, img.size)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
