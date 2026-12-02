"""Run 51 R: a bridge's chain on one film at the game's offsets (the from drawing, the bridge drawings, the <to> drawings after it).
  python tools/r51r/film.py <bridge> <out.png> [from_clip:frame]"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bridge51 as B  # noqa: E402


def main() -> None:
    name, out = sys.argv[1], Path(sys.argv[2])
    fr, poses, rigs, spec = B.build(name)
    fc = sys.argv[3] if len(sys.argv) > 3 else f"{spec['from_cells'][0][0]}:{spec['from_cells'][0][1]}"
    src = B.load(fc.split(":")[0])[0][int(fc.split(":")[1])]
    to, _ = B.load(spec["to"])
    n = len(fr)
    offs = [(0, 0)] + list(spec["offsets"])
    cells = [src] + fr + [to[n], to[min(n + 1, len(to) - 1)]]
    labels = [fc] + [f"x d{i}" for i in range(n)] + [f"{spec['to']} d{n}", f"{spec['to']} d{n + 1}"]
    PW, PH = 330, 230
    pan = np.full((PH, PW * len(cells), 4), (96, 100, 110, 255), np.uint8)
    for i, c in enumerate(cells):
        ox, oy = offs[i] if i < len(offs) else offs[-1]
        x0, y0 = i * PW + 20 + ox, 30 + oy
        h, w = c.shape[:2]
        m = c[..., 3] > 0
        pan[y0:y0 + h, x0:x0 + w][m] = c[m]
        pan[30 + 146, i * PW:(i + 1) * PW] = (140, 90, 90, 255)
    im = Image.fromarray(pan)
    from PIL import ImageDraw
    d = ImageDraw.Draw(im)
    for i, lb in enumerate(labels):
        d.text((i * PW + 4, 4), lb, fill=(255, 255, 255, 255))
    im.save(out)
    print(out, im.size)


if __name__ == "__main__":
    main()
