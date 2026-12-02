"""Run 63 A: a boss move's 12 fps crops from two boss_film.gd runs (OFF and ON), OFF above ON, one strip per move at 1x.

python tools/r63a/film_pair.py <off dir> <on dir> <move> <out png> [cols=9] [x0 x1 (crop of each frame)]
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageDraw


def frames(d: Path, move: str) -> list[Image.Image]:
    return [Image.open(p).convert("RGB") for p in sorted(d.glob(f"{move}_[0-9][0-9].png"))]


def main() -> None:
    off, on, move, out = Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3], Path(sys.argv[4])
    cols = int(sys.argv[5]) if len(sys.argv) > 5 else 9
    a, b = frames(off, move), frames(on, move)
    n = min(len(a), len(b))
    if len(sys.argv) > 7:
        x0, x1 = int(sys.argv[6]), int(sys.argv[7])
        a = [im.crop((x0, 0, x1, im.height)) for im in a]
        b = [im.crop((x0, 0, x1, im.height)) for im in b]
    w, h = a[0].size
    rows = (n + cols - 1) // cols
    s = Image.new("RGB", (cols * (w + 2), 2 * rows * (h + 2) + 24), (11, 9, 18))
    d = ImageDraw.Draw(s)
    for i in range(n):
        x = (i % cols) * (w + 2)
        r = i // cols
        s.paste(a[i], (x, r * 2 * (h + 2)))
        s.paste(b[i], (x, (r * 2 + 1) * (h + 2)))
    d.text((4, s.height - 18), f"{move}: OFF (today) above ON, every 5 ticks (12 fps), 1x", fill=(248, 242, 224))
    s.save(out)
    print("wrote", out, s.size, n)


if __name__ == "__main__":
    main()
