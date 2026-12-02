"""Run 52 R: a contact sheet of clip drawings: python tools/r52r/film.py <sheet.png> <out.png> [first last step cols scale]  (crop to the leopard)."""
from __future__ import annotations

import sys

from PIL import Image

W, H = 256, 176


def main() -> None:
    src, out = sys.argv[1], sys.argv[2]
    a = [int(v) for v in sys.argv[3:8]] if len(sys.argv) > 3 else [0, 23, 2, 4, 2]
    first, last, step, cols, scale = (a + [0, 23, 2, 4, 2][len(a):])[:5]
    cell = int(sys.argv[8]) if len(sys.argv) > 8 else W
    im = Image.open(src).convert("RGBA")
    idx = list(range(first, last + 1, step))
    box = (10, 30, 256, 160)
    cw, ch = (box[2] - box[0]) * scale, (box[3] - box[1]) * scale
    rows = (len(idx) + cols - 1) // cols
    s = Image.new("RGBA", (cw * cols, ch * rows), (40, 44, 56, 255))
    for k, i in enumerate(idx):
        c = im.crop((i * cell, 0, i * cell + cell, H)).crop(box)
        s.alpha_composite(c.resize((cw, ch), Image.NEAREST), ((k % cols) * cw, (k // cols) * ch))
    s.save(out)


if __name__ == "__main__":
    main()
