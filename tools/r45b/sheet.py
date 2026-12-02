"""Run 45 lane B: a contact sheet of a folder of 640x360 stills: each cropped to a window round the boss, 3x (nearest), a tick label under each.

python tools/r45b/sheet.py <dir> <out.png> [--crop x0,y0,x1,y1] [--cols 4] [--scale 3] [--grey]
--grey = the colour removed (the silhouette test: a 3x sheet where the move still reads with no colour).
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageDraw


def main(a: list[str]) -> None:
    src, out = Path(a[0]), Path(a[1])
    opt = {a[i]: a[i + 1] for i in range(2, len(a) - 1) if a[i].startswith("--")}
    crop = tuple(int(v) for v in opt.get("--crop", "0,0,640,360").split(","))
    cols = int(opt.get("--cols", 4))
    sc = int(opt.get("--scale", 3))
    grey = "--grey" in a
    files = sorted(src.glob("*.png"))
    if "--only" in opt:  # --only m016,m024,...: just these stills, in this order
        files = [src / (s + ".png") for s in opt["--only"].split(",")]
    if "--range" in opt:  # --range m016:m080: the stills whose names sort between these
        lo, hi = opt["--range"].split(":")
        files = [p for p in files if lo <= p.stem <= hi]
    if not files:
        print("no stills in", src)
        return
    w, h = (crop[2] - crop[0]) * sc, (crop[3] - crop[1]) * sc
    rows = (len(files) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * w, rows * (h + 14)), (12, 10, 20))
    d = ImageDraw.Draw(sheet)
    for i, f in enumerate(files):
        im = Image.open(f).convert("RGB").crop(crop).resize((w, h), Image.NEAREST)
        if grey:
            im = im.convert("L").convert("RGB")
        x, y = (i % cols) * w, (i // cols) * (h + 14)
        sheet.paste(im, (x, y))
        d.text((x + 4, y + h + 1), f.stem, fill=(220, 220, 220))
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out)
    print(out, sheet.size, len(files), "stills")


if __name__ == "__main__":
    main(sys.argv[1:])
