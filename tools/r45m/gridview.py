"""Run 45 lane M: read pixel coordinates off a sprite. Crops a cell of an enemy sheet (or any png), scales it by an integer, draws a thin grid every 8 px (bright every 16)
and labels the axes every 8 px, so a rig's polygons and pivots can be written down from the picture.

python tools/r45m/gridview.py <sheet.png> --cell 64,64 --row 0 --col 0 [--scale 10] [--out file.png] [--box x0,y0,x1,y1]
python tools/r45m/gridview.py <frame.png> [--scale 10]
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageDraw


def main(argv: list[str]) -> None:
    src = Path(argv[0])
    opts = {a: argv[i + 1] for i, a in enumerate(argv) if a.startswith("--") and i + 1 < len(argv)}
    scale = int(opts.get("--scale", "10"))
    im = Image.open(src).convert("RGBA")
    if "--cell" in opts:
        cw, ch = (int(v) for v in opts["--cell"].split(","))
        r, c = int(opts.get("--row", "0")), int(opts.get("--col", "0"))
        im = im.crop((c * cw, r * ch, (c + 1) * cw, (r + 1) * ch))
    ox, oy = 0, 0
    if "--box" in opts:
        x0, y0, x1, y1 = (int(v) for v in opts["--box"].split(","))
        im = im.crop((x0, y0, x1, y1))
        ox, oy = x0, y0
    big = im.resize((im.width * scale, im.height * scale), Image.NEAREST)
    pad = 22
    out = Image.new("RGBA", (big.width + pad, big.height + pad), (30, 28, 44, 255))
    # a checker behind the transparent parts so the silhouette reads
    chk = Image.new("RGBA", big.size, (52, 50, 70, 255))
    d0 = ImageDraw.Draw(chk)
    for y in range(0, big.height, scale * 2):
        for x in range(0, big.width, scale * 2):
            d0.rectangle([x, y, x + scale - 1, y + scale - 1], fill=(60, 58, 80, 255))
            d0.rectangle([x + scale, y + scale, x + 2 * scale - 1, y + 2 * scale - 1], fill=(60, 58, 80, 255))
    chk.alpha_composite(big)
    out.paste(chk, (pad, pad))
    d = ImageDraw.Draw(out)
    for gx in range(0, im.width + 1, 8):
        x = pad + gx * scale
        col = (255, 220, 90, 200) if (gx + ox) % 16 == 0 else (120, 200, 255, 110)
        d.line([(x, pad), (x, out.height)], fill=col, width=1)
        d.text((x + 2, 4), str(gx + ox), fill=(255, 255, 255, 255))
    for gy in range(0, im.height + 1, 8):
        y = pad + gy * scale
        col = (255, 220, 90, 200) if (gy + oy) % 16 == 0 else (120, 200, 255, 110)
        d.line([(pad, y), (out.width, y)], fill=col, width=1)
        d.text((1, y + 2), str(gy + oy), fill=(255, 255, 255, 255))
    dst = Path(opts.get("--out", str(src.with_suffix("")) + "_grid.png"))
    out.save(dst)
    print(dst, out.size)


if __name__ == "__main__":
    main(sys.argv[1:])
