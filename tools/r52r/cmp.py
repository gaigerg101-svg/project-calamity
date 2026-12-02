"""Run 52 R: old clip above, new clip below, chosen drawings at a scale: python tools/r52r/cmp.py old.png new.png out.png scale i j k ... [--cell=256]"""
from __future__ import annotations

import sys

from PIL import Image

W, H = 256, 176


def main() -> None:
    old, new, out, scale = sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4])
    idx = [int(v) for v in sys.argv[5:] if not v.startswith("--")]
    box = (10, 40, 256, 160)
    cw, ch = (box[2] - box[0]) * scale, (box[3] - box[1]) * scale
    s = Image.new("RGBA", (cw * len(idx), ch * 2 + 6), (40, 44, 56, 255))
    for r, path in enumerate((old, new)):
        im = Image.open(path).convert("RGBA")
        for k, i in enumerate(idx):
            c = im.crop((i * W, 0, i * W + W, H)).crop(box)
            s.alpha_composite(c.resize((cw, ch), Image.NEAREST), (k * cw, r * (ch + 6)))
    s.save(out)


if __name__ == "__main__":
    main()
