"""Run 47 lane A: raw takes (176x168) of the true form side by side: python tools/r47/take_sheet_true.py out.png take1 [take2 ...] [--scale=2] [--cols=9]"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
TAKES = ROOT / "assets/wip/r47a/takes"
BG = (38, 46, 74)


def main(argv: list[str]) -> int:
    pos = [a for a in argv[1:] if not a.startswith("--")]
    o = dict(a[2:].split("=", 1) for a in argv[1:] if a.startswith("--") and "=" in a)
    s = int(o.get("scale", 2))
    cols = int(o.get("cols", 9))
    tiles: list[tuple[str, Image.Image]] = []
    for t in pos[1:]:
        files = sorted((TAKES / t).glob("f*.png"), key=lambda p: int(p.stem[1:]))
        for f in files:
            tiles.append((f"{t} {f.stem}", Image.open(f).convert("RGBA")))
    w, h = tiles[0][1].size
    rows = (len(tiles) + cols - 1) // cols
    out = Image.new("RGB", (cols * w * s, rows * (h * s + 12)), BG)
    d = ImageDraw.Draw(out)
    for k, (lab, im) in enumerate(tiles):
        x, y = (k % cols) * w * s, (k // cols) * (h * s + 12)
        bg = Image.new("RGBA", im.size, BG + (255,))
        bg.alpha_composite(im)
        out.paste(bg.resize((w * s, h * s), Image.NEAREST).convert("RGB"), (x, y + 12))
        d.text((x + 2, y), lab, fill=(255, 255, 255))
    out.save(pos[0])
    print(out.size)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
