"""Run 48 lane A: a 1x strip (a grid, one cell every `every` ticks, tick labels) of a folder of 640x360 captures c_NNNN.png, cropped to a box.
  python tools/r48a/strip_dir.py <dir> <label> <out.png> [--every=2] [--box=285,186,455,280] [--cols=11]"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]


def main(argv: list[str]) -> int:
    pos = [a for a in argv[1:] if not a.startswith("--")]
    o = dict(a[2:].split("=", 1) for a in argv[1:] if a.startswith("--") and "=" in a)
    d, label, out = ROOT / pos[0], pos[1], ROOT / pos[2]
    every = int(o.get("every", "2"))
    box = tuple(int(v) for v in o.get("box", "285,186,455,280").split(","))
    cols = int(o.get("cols", "11"))
    frames = sorted(d.glob("c_*.png"))
    idx = list(range(0, len(frames), every))
    bw, bh = box[2] - box[0], box[3] - box[1]
    rows = (len(idx) + cols - 1) // cols
    img = Image.new("RGBA", (cols * (bw + 2), 16 + rows * (bh + 10)), (16, 16, 24, 255))
    dr = ImageDraw.Draw(img)
    dr.text((2, 2), label, fill=(240, 240, 250, 255))
    for k, t in enumerate(idx):
        x = (k % cols) * (bw + 2)
        y = 16 + (k // cols) * (bh + 10)
        dr.text((x + 2, y), f"t{t}", fill=(170, 170, 190, 255))
        img.paste(Image.open(frames[t]).convert("RGBA").crop(box), (x, y + 10))
    img.save(out)
    print(out, img.size)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
