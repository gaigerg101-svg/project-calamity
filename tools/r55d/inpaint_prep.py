#!/usr/bin/env python3
"""Run 55 lane D: cut an inpaint window out of an in-game 1x still and its mask (white = repaint) for a world-art patch, so PixelLab's
inpaint_image continues OUR OWN surroundings into the patch (no seam), then cut the repainted patch back out as a prop PNG (alpha 0/255).
  python tools/r55d/inpaint_prep.py cut  <still.png> <cam_left> <cam_top> <win x0,y0,w,h (world)> <mask x0,y0,w,h (world)> <out_dir>
  python tools/r55d/inpaint_prep.py back <repainted.png> <out_dir> <prop.png>      (the masked rect of the repainted window -> prop.png)
"""
import json
import sys
from pathlib import Path

from PIL import Image


def cut(still: str, cl: float, ct: float, win: list[int], mask: list[int], out: str) -> None:
    im = Image.open(still).convert("RGBA")
    x0, y0, w, h = win
    sx, sy = int(x0 - cl), int(y0 - ct)
    crop = im.crop((sx, sy, sx + w, sy + h))
    m = Image.new("RGB", (w, h), (0, 0, 0))
    mx, my, mw, mh = mask
    m.paste((255, 255, 255), (mx - x0, my - y0, mx - x0 + mw, my - y0 + mh))
    o = Path(out)
    o.mkdir(parents=True, exist_ok=True)
    crop.save(o / "window.png")
    m.save(o / "mask.png")
    (o / "window.json").write_text(json.dumps({"win": win, "mask": mask, "still": still, "cam": [cl, ct]}), encoding="utf-8")
    print("window", crop.size, "mask", mask)


def back(rep: str, out: str, prop: str) -> None:
    meta = json.loads((Path(out) / "window.json").read_text(encoding="utf-8"))
    x0, y0, _w, _h = meta["win"]
    mx, my, mw, mh = meta["mask"]
    im = Image.open(rep).convert("RGBA")
    p = im.crop((mx - x0, my - y0, mx - x0 + mw, my - y0 + mh))
    px = p.load()
    for y in range(p.size[1]):
        for x in range(p.size[0]):
            r, g, b, a = px[x, y]
            px[x, y] = (r, g, b, 255 if a >= 128 else 0)
    p.save(prop)
    print("prop", p.size, "at world", mx, my)


if __name__ == "__main__":
    if sys.argv[1] == "cut":
        cut(sys.argv[2], float(sys.argv[3]), float(sys.argv[4]), [int(v) for v in sys.argv[5].split(",")], [int(v) for v in sys.argv[6].split(",")], sys.argv[7])
    else:
        back(sys.argv[2], sys.argv[3], sys.argv[4])
