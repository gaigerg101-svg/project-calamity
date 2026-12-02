"""Run 63 H: a strip of an IN-GAME per-tick film (a folder of NNNN.png, e.g. tools/r58b/film_b.tscn's), every N-th tick, 10 a row, the tick under each.

    python tools/r63h/png_strip.py <dir> <out.png> [--every=2] [--crop=x,y,w,h] [--max=80]
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageDraw


def main() -> int:
    if len(sys.argv) < 3:
        print(__doc__)
        return 2
    src, dst = Path(sys.argv[1]), Path(sys.argv[2])
    every, crop, mx = 2, None, 80
    for a in sys.argv[3:]:
        k, _, v = a.partition("=")
        if k == "--every":
            every = int(v)
        elif k == "--crop":
            crop = tuple(int(x) for x in v.split(","))
        elif k == "--max":
            mx = int(v)
    files = sorted(src.glob("*.png"))[::every][:mx]
    if not files:
        print("no frames in", src)
        return 1
    tiles = []
    for f in files:
        im = Image.open(f).convert("RGB")
        if crop:
            x, y, w, h = crop
            im = im.crop((x, y, x + w, y + h))
        tiles.append((f.stem, im))
    cols = 10
    tw, th = tiles[0][1].size
    rows = (len(tiles) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * (tw + 2), rows * (th + 12)), (20, 16, 26))
    d = ImageDraw.Draw(sheet)
    for i, (name, im) in enumerate(tiles):
        x, y = (i % cols) * (tw + 2), (i // cols) * (th + 12)
        sheet.paste(im, (x, y))
        d.text((x + 2, y + th), name, fill=(220, 220, 220))
    dst.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(dst)
    print(f"{dst}: {len(tiles)} frames {tw}x{th}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
