"""Run 45 lane B: stills of the OLD (Run 44) and the NEW boss side by side at 1x, labelled; the lead's "beside the last build" rule.

python tools/r45b/before_after.py <old_dir> <new_dir> <out.png> <crop x0,y0,x1,y1> <name_old:name_new[:label]> ...
Each pair is two stills (names without .png) cropped to the same window; the old on the left, the new on the right, pixel-exact (no scaling), a label under each pair.
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageDraw


def main(a: list[str]) -> None:
    old, new, out = Path(a[0]), Path(a[1]), Path(a[2])
    crop = tuple(int(v) for v in a[3].split(","))
    pairs = [p.split(":") for p in a[4:]]
    w, h = crop[2] - crop[0], crop[3] - crop[1]
    cols = 2 if len(pairs) > 3 else 1
    rows = (len(pairs) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * (w * 2 + 6), rows * (h + 16)), (12, 10, 20))
    d = ImageDraw.Draw(sheet)
    for i, p in enumerate(pairs):
        x0, y0 = (i % cols) * (w * 2 + 6), (i // cols) * (h + 16)
        for k, (folder, name) in enumerate(((old, p[0]), (new, p[1]))):
            im = Image.open(folder / f"{name}.png").convert("RGB").crop(crop)
            sheet.paste(im, (x0 + k * w, y0))
        label = p[2] if len(p) > 2 else f"{p[0]} | {p[1]}"
        d.text((x0 + 4, y0 + h + 2), "OLD (Run 44)  |  NEW   " + label, fill=(220, 220, 220))
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out)
    print(out, sheet.size)


if __name__ == "__main__":
    main(sys.argv[1:])
