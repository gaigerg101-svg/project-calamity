#!/usr/bin/env python3
"""Run 62 lane H: before / after per clip on one sheet (the per-tick in-game sheets of strip62h.py, before above after), 1x and 3x.
python tools/r62h/pair62h.py <before dir> <after dir> <out dir> clip [clip ...]"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw


def main() -> int:
    b, a, o = Path(sys.argv[1]), Path(sys.argv[2]), Path(sys.argv[3])
    o.mkdir(parents=True, exist_ok=True)
    for nm in sys.argv[4:]:
        ib = Image.open(b / f"{nm}_1x.png").convert("RGB")
        ia = Image.open(a / f"{nm}_1x.png").convert("RGB")
        w = max(ib.width, ia.width)
        s = Image.new("RGB", (w, ib.height + ia.height + 24), (255, 255, 255))
        d = ImageDraw.Draw(s)
        d.text((2, 0), "BEFORE (main db31de137, in game, per tick)", fill=(0, 0, 0))
        s.paste(ib, (0, 11))
        d.text((2, ib.height + 12), "AFTER (r62h, in game, per tick)", fill=(0, 0, 0))
        s.paste(ia, (0, ib.height + 23))
        s.save(o / f"{nm}_before_after_1x.png")
        s.resize((s.width * 3, s.height * 3), Image.NEAREST).save(o / f"{nm}_before_after_3x.png")
    return 0


if __name__ == "__main__":
    sys.exit(main())
