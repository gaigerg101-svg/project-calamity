"""Run 49 R: view a crop of a drawing at N x with a labelled pixel grid (for cutting parts by eye)."""
from __future__ import annotations
import sys
from pathlib import Path
from PIL import Image, ImageDraw


def main() -> None:
    src, out, x0, y0, x1, y1, k = sys.argv[1], sys.argv[2], *[int(v) for v in sys.argv[3:8]]
    im = Image.open(src).convert("RGBA").crop((x0, y0, x1, y1))
    bg = Image.new("RGBA", im.size, (96, 112, 138, 255))
    bg.alpha_composite(im)
    big = bg.resize((im.width * k, im.height * k), Image.NEAREST).convert("RGB")
    d = ImageDraw.Draw(big)
    for x in range(x0 - x0 % 10 + 10, x1, 10):
        X = (x - x0) * k
        d.line([(X, 0), (X, big.height)], fill=(255, 255, 255) if x % 50 == 0 else (190, 190, 120), width=1)
        d.text((X + 2, 2), str(x), fill=(255, 255, 0))
    for y in range(y0 - y0 % 10 + 10, y1, 10):
        Y = (y - y0) * k
        d.line([(0, Y), (big.width, Y)], fill=(255, 255, 255) if y % 50 == 0 else (190, 190, 120), width=1)
        d.text((2, Y + 2), str(y), fill=(255, 255, 0))
    big.save(out)


if __name__ == "__main__":
    main()
