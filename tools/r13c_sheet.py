#!/usr/bin/env python3
"""Run 13 lane C: a contact sheet of captured frames, and the smash zoom's pixel check.

  python -I tools/r13c_sheet.py <frames dir> <out.png> [--every N] [--from A] [--to B] [--scale S] [--cols C]
  python -I tools/r13c_sheet.py <frames dir> --check A B [--margin M]   every frame A..B must be made of aligned 2x2 blocks (inside M px of top/bottom ignored: the letterbox)
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw


def arg(name: str, default: int) -> int:
    return int(sys.argv[sys.argv.index(name) + 1]) if name in sys.argv else default


def frames(d: Path) -> list[Path]:
    return sorted(d.glob("f*.png"))


def check(d: Path, a: int, b: int, margin: int) -> int:
    bad = 0
    for p in frames(d)[a:b + 1]:
        px = np.asarray(Image.open(p).convert("RGB")).astype(np.int16)[margin:360 - margin]
        h = px.shape[0] // 2 * 2
        px = px[:h]
        m = (px[0::2, 0::2] != px[1::2, 0::2]).any(-1) | (px[0::2, 0::2] != px[0::2, 1::2]).any(-1) | (px[0::2, 0::2] != px[1::2, 1::2]).any(-1)
        print(f"{p.name}: {int(m.sum())} of {m.size} blocks not uniform")
        bad += int(m.sum())
    print("total broken blocks", bad)
    return 0 if bad == 0 else 1


def main() -> int:
    d = Path(sys.argv[1])
    if "--check" in sys.argv:
        i = sys.argv.index("--check")
        return check(d, int(sys.argv[i + 1]), int(sys.argv[i + 2]), arg("--margin", 0))
    out = Path(sys.argv[2])
    fs = frames(d)
    a, b, every, scale, cols = arg("--from", 0), arg("--to", len(fs) - 1), arg("--every", 1), arg("--scale", 1), arg("--cols", 5)
    pick = list(range(a, min(b, len(fs) - 1) + 1, every))
    w, h = 640 * scale, 360 * scale
    rows = (len(pick) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * (w + 2), rows * (h + 14)), (20, 20, 20))
    dr = ImageDraw.Draw(sheet)
    for k, i in enumerate(pick):
        im = Image.open(fs[i]).convert("RGB").resize((w, h), Image.NEAREST)
        x, y = (k % cols) * (w + 2), (k // cols) * (h + 14)
        sheet.paste(im, (x, y + 14))
        dr.text((x + 2, y + 1), f"f{i}", fill=(255, 255, 255))
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out)
    print(out, sheet.size)
    return 0


if __name__ == "__main__":
    sys.exit(main())
