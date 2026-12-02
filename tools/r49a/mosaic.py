"""Run 49 lane A: join the 640 x 360 tiles of tools/r49a/den_stills.gd into one picture (tiles.json says where each goes), and optionally put two rooms side by side at ONE scale.

  python tools/r49a/mosaic.py <tiles dir> <out.png>
  python tools/r49a/mosaic.py --beside <den dir> <shaft dir> <out.png> [scale]   (scale 1.0 = 1 px per game px; default 0.5)
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw


def join(d: Path) -> Image.Image:
    meta = json.loads((d / "tiles.json").read_text(encoding="utf-8"))
    rx, ry, rw, rh = [int(v) for v in meta["rect"]]
    im = Image.new("RGB", (rw, rh), (0, 0, 0))
    for t in meta["tiles"]:
        tile = Image.open(d / t["file"]).convert("RGB")
        if tile.size != (640, 360):
            tile = tile.crop((0, 0, 640, 360))
        im.paste(tile, (int(t["x"]) - rx, int(t["y"]) - ry))
    return im


def main() -> int:
    if sys.argv[1] == "--beside":
        a, b, out = join(Path(sys.argv[2])), join(Path(sys.argv[3])), Path(sys.argv[4])
        s = float(sys.argv[5]) if len(sys.argv) > 5 else 0.5
        a2 = a.resize((int(a.width * s), int(a.height * s)), Image.LANCZOS)
        b2 = b.resize((int(b.width * s), int(b.height * s)), Image.LANCZOS)
        gap = 24
        sheet = Image.new("RGB", (a2.width + b2.width + gap * 3, max(a2.height, b2.height) + 40), (14, 14, 20))
        dr = ImageDraw.Draw(sheet)
        sheet.paste(b2, (gap, 32))
        sheet.paste(a2, (gap * 2 + b2.width, 32))
        dr.text((gap, 10), "R46 FROZEN SHAFT %dx%d" % (b.width, b.height), fill=(220, 220, 240))
        dr.text((gap * 2 + b2.width, 10), "R49 DEN %dx%d (same scale %.2f)" % (a.width, a.height, s), fill=(220, 220, 240))
        sheet.save(out)
        print("wrote", out, sheet.size)
        return 0
    im = join(Path(sys.argv[1]))
    im.save(sys.argv[2])
    print("wrote", sys.argv[2], im.size)
    return 0


if __name__ == "__main__":
    sys.exit(main())
