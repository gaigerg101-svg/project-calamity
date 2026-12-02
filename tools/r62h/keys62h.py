#!/usr/bin/env python3
"""Run 62 lane H: one in-game crop per DRAWING change (the first tick each new sheet cell shows), before above after, from the raw per-tick films
(film62h.gd with strip62h.py --keep); 3x. python tools/r62h/keys62h.py <before raw> <after raw> <out.png> <clip> [--tight=W,H] [--scale=3]"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw


def firsts(raw: Path, clip: str) -> list[tuple[int, str, str]]:
    rows = [l.split("\t") for l in (raw / "ticks.tsv").read_text().splitlines()]
    out, last = [], None
    for r in rows:
        if r[0] != clip:
            continue
        if r[4] != last:
            out.append((int(r[1]), r[2], r[4]))
            last = r[4]
    return out


def main() -> int:
    b, a, o, clip = Path(sys.argv[1]), Path(sys.argv[2]), Path(sys.argv[3]), sys.argv[4]
    tw, th = 120, 110
    sc = 3
    for x in sys.argv:
        if x.startswith("--tight="):
            tw, th = (int(v) for v in x[8:].split(","))
        if x.startswith("--scale="):
            sc = int(x[8:])
    rows = []
    for raw in (b, a):
        ims = []
        for t, pose, cell in firsts(raw, clip):
            im = Image.open(raw / clip / ("t%03d.png" % t)).convert("RGB")
            im = im.crop((130 - tw // 2, 134 - th + 10, 130 - tw // 2 + tw, 144))
            ims.append((im, "t%d %s #%s" % (t, pose[:9], cell)))
        rows.append(ims)
    cols = max(len(r) for r in rows)
    W = cols * (tw + 2)
    H = 2 * (th + 12) + 12
    s = Image.new("RGB", (W, H), (255, 255, 255))
    d = ImageDraw.Draw(s)
    for ri, r in enumerate(rows):
        y = ri * (th + 12 + 6)
        for ci, (im, tag) in enumerate(r):
            s.paste(im, (ci * (tw + 2), y))
            d.text((ci * (tw + 2) + 1, y + th), tag, fill=(0, 0, 0))
    s.resize((W * sc, H * sc), Image.NEAREST).save(o)
    return 0


if __name__ == "__main__":
    sys.exit(main())
