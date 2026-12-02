#!/usr/bin/env python3
"""stills: a labelled contact sheet of chosen frames from a capture (proof images, not game assets). Integer nearest scale only.

  python tools/arcs/stills.py --frames proofs/r5/arcs/cap_x_frames --list 53,55,57,59 --crop 150,215,150,110 --scale 3 --cols 4 --out proofs/r5/arcs/x_stills.png
PNG index = tape frame (capture offset 0, checked on a real capture: the arc shows on the whoosh frame).
"""
from __future__ import annotations
import argparse
from pathlib import Path
from PIL import Image, ImageDraw


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--frames", required=True)
    ap.add_argument("--list", required=True, help="comma separated tape frames")
    ap.add_argument("--crop", default="0,0,640,360", help="x,y,w,h in game pixels")
    ap.add_argument("--scale", type=int, default=3)
    ap.add_argument("--cols", type=int, default=4)
    ap.add_argument("--out", required=True)
    a = ap.parse_args()
    pngs = sorted(Path(a.frames).glob("f*.png"))
    x, y, w, h = (int(v) for v in a.crop.split(","))
    fl = [int(v) for v in a.list.split(",")]
    cw, ch = w * a.scale, h * a.scale
    rows = (len(fl) + a.cols - 1) // a.cols
    sheet = Image.new("RGBA", (cw * a.cols, ch * rows), (22, 20, 30, 255))
    d = ImageDraw.Draw(sheet)
    for i, f in enumerate(fl):
        im = Image.open(pngs[min(f, len(pngs) - 1)]).convert("RGBA").crop((x, y, x + w, y + h))
        im = im.resize((cw, ch), Image.NEAREST)
        ox, oy = (i % a.cols) * cw, (i // a.cols) * ch
        sheet.paste(im, (ox, oy))
        d.text((ox + 6, oy + 4), f"f{f}", fill=(255, 255, 255, 255))
        d.rectangle((ox, oy, ox + cw - 1, oy + ch - 1), outline=(60, 56, 80, 255))
    Path(a.out).parent.mkdir(parents=True, exist_ok=True)
    sheet.save(a.out)
    print(a.out, sheet.size)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
