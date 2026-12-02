"""Run 20 C: a before/after sheet: two rows of evenly picked frames (before on top), each labelled.
python tools/r20/anim_before_after.py out.png "label" before_glob after_glob [--n 8] [--scale 0.4]
"""
from __future__ import annotations

import glob
import sys
from pathlib import Path

from PIL import Image, ImageDraw


def pick(pat: str, n: int) -> list[str]:
    fs = sorted(glob.glob(pat))
    if len(fs) <= n:
        return fs
    return [fs[round(i * (len(fs) - 1) / (n - 1))] for i in range(n)]


def main(a: list[str]) -> None:
    out, label, bg, ag = a[0], a[1], a[2], a[3]
    n, scale = 8, 0.4
    if "--n" in a:
        n = int(a[a.index("--n") + 1])
    if "--scale" in a:
        scale = float(a[a.index("--scale") + 1])
    rows = [("BEFORE", pick(bg, n)), ("AFTER", pick(ag, n))]
    w, h = int(640 * scale), int(360 * scale)
    sheet = Image.new("RGB", (n * (w + 2) + 70, 2 * (h + 14) + 20), (20, 20, 28))
    d = ImageDraw.Draw(sheet)
    d.text((4, 2), label, fill=(240, 240, 240))
    for r, (name, fs) in enumerate(rows):
        y = 20 + r * (h + 14)
        d.text((4, y + h // 2), name, fill=(220, 200, 120))
        for c, f in enumerate(fs):
            im = Image.open(f).convert("RGB").resize((w, h), Image.BOX)
            sheet.paste(im, (70 + c * (w + 2), y))
            d.text((70 + c * (w + 2) + 2, y + h + 1), Path(f).stem, fill=(150, 150, 170))
    Path(out).parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out)
    print(out)


if __name__ == "__main__":
    main(sys.argv[1:])
