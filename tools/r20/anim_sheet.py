"""Run 20 C: contact sheet of frame folders (rows), each frame at a scale, on a mid-dark backdrop.

python tools/r20/anim_sheet.py out.png --scale 3 --label A dirA/*.png --label B dirB/*.png
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageDraw


def main(argv: list[str]) -> None:
    out = Path(argv[0])
    scale = 3
    rows: list[tuple[str, list[Path]]] = []
    i = 1
    while i < len(argv):
        a = argv[i]
        if a == "--scale":
            scale = int(argv[i + 1]); i += 2; continue
        if a == "--label":
            rows.append((argv[i + 1], [])); i += 2; continue
        rows[-1][1].append(Path(a)); i += 1
    ims = [[Image.open(p).convert("RGBA") for p in ps] for _, ps in rows]
    cw = max(im.width for r in ims for im in r)
    ch = max(im.height for r in ims for im in r)
    cols = max(len(r) for r in ims)
    lab = 90
    sheet = Image.new("RGBA", (lab + cols * cw * scale, len(rows) * ch * scale), (38, 36, 54, 255))
    d = ImageDraw.Draw(sheet)
    for r, (name, _) in enumerate(rows):
        d.text((4, r * ch * scale + 4), name, fill=(230, 230, 230, 255))
        for c, im in enumerate(ims[r]):
            big = im.resize((im.width * scale, im.height * scale), Image.NEAREST)
            x0 = lab + c * cw * scale
            y0 = r * ch * scale
            d.rectangle([x0, y0, x0 + cw * scale - 1, y0 + ch * scale - 1], outline=(60, 58, 80, 255))
            sheet.alpha_composite(big, (x0, y0))
            d.text((x0 + 3, y0 + ch * scale - 12), str(c), fill=(150, 150, 170, 255))
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out)
    print(out, sheet.size)


if __name__ == "__main__":
    main(sys.argv[1:])
