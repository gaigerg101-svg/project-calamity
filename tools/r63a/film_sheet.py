"""Run 63 A: one contact sheet per boss move from tools/r63a/boss_film.gd's crops (12 fps, 1x), frames left to right, rows of COLS.

python tools/r63a/film_sheet.py <film dir> [cols=8]  ->  <film dir>/sheet_<move>.png, one per move
"""
from __future__ import annotations

import sys
from collections import defaultdict
from pathlib import Path

from PIL import Image, ImageDraw


def main() -> None:
    d = Path(sys.argv[1])
    cols = int(sys.argv[2]) if len(sys.argv) > 2 else 8
    moves: dict[str, list[Path]] = defaultdict(list)
    for p in sorted(d.glob("*_[0-9][0-9].png")):
        moves[p.stem.rsplit("_", 1)[0]].append(p)
    for mv, ps in moves.items():
        ims = [Image.open(p).convert("RGB") for p in ps]
        w, h = ims[0].size
        rows = (len(ims) + cols - 1) // cols
        s = Image.new("RGB", (cols * (w + 2), rows * (h + 12)), (11, 9, 18))
        dr = ImageDraw.Draw(s)
        for i, im in enumerate(ims):
            x, y = (i % cols) * (w + 2), (i // cols) * (h + 12)
            s.paste(im, (x, y))
            dr.text((x + 2, y + h), f"{mv} {i} (t+{i * 5})", fill=(248, 242, 224))
        s.save(d / f"sheet_{mv}.png")
        print("wrote", d / f"sheet_{mv}.png", len(ims))


if __name__ == "__main__":
    main()
