#!/usr/bin/env python3
"""r13_sheet: a labelled contact sheet of a folder of 3x stills, or of every drawing of a clip strip at 3x.

    python -I tools/pixellab/r13_sheet.py stills <dir> <out.png> [prefix] [cols]
    python -I tools/pixellab/r13_sheet.py strip <clip> <out.png> [cols]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]


def sheet(tiles: list[tuple[str, Image.Image]], out: str, cols: int) -> None:
    w, h = tiles[0][1].size
    rows = (len(tiles) + cols - 1) // cols
    s = Image.new("RGB", (cols * w, rows * (h + 14)), (14, 14, 22))
    d = ImageDraw.Draw(s)
    for i, (name, t) in enumerate(tiles):
        x, y = (i % cols) * w, (i // cols) * (h + 14)
        d.text((x + 2, y + 1), name, fill=(255, 235, 120))
        s.paste(t, (x, y + 14))
    s.save(out)
    print(out, s.size, len(tiles))


def main() -> int:
    mode = sys.argv[1]
    if mode == "stills":
        files = sorted(p for p in Path(sys.argv[2]).glob("*.png") if len(sys.argv) < 5 or sys.argv[4] in p.name)
        cols = int(sys.argv[5]) if len(sys.argv) > 5 else 4
        sheet([(p.stem, Image.open(p).convert("RGB")) for p in files], sys.argv[3], cols)
        return 0
    clip = sys.argv[2]
    info = json.loads((ROOT / "data/anim/hero_pl" / f"{clip}.json").read_text(encoding="utf-8"))
    strip = Image.open(ROOT / "assets/approved/hero_pl" / f"{clip}.png").convert("RGBA")
    cw, ch = info["cell"]
    tiles = []
    for i in range(strip.width // cw):
        bg = Image.new("RGBA", (cw, ch), (56, 54, 70, 255))
        bg.alpha_composite(strip.crop((i * cw, 0, (i + 1) * cw, ch)))
        tiles.append((f"{i}", bg.resize((cw * 3, ch * 3), Image.NEAREST).convert("RGB")))
    sheet(tiles, sys.argv[3], int(sys.argv[4]) if len(sys.argv) > 4 else 8)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
