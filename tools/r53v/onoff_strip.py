#!/usr/bin/env python3
"""Run 53 lane V: a per-tick strip of two walks of the same beat (the row OFF above, ON below), at 1x, one cell per still.
  python tools/r53v/onoff_strip.py <off stills dir> <on stills dir> --out=<png> --ticks=a:b[:step] [--crop=x,y,w,h] [--wrap=12]
The stills are walkthrough.py --still_ticks=N frames named <tick>_<ctx>.jpg; a tick missing in either walk is skipped. Each cell is labelled
with its tick; the two walks are the same deterministic bot, so a cell pair is the same moment with the row off and on."""
import re
import sys
from pathlib import Path

from PIL import Image, ImageDraw


def frames(d: Path) -> dict[int, Path]:
    out = {}
    for p in d.iterdir():
        m = re.match(r"^(\d+)_", p.name)
        if m and p.suffix.lower() in (".jpg", ".png"):
            out[int(m.group(1))] = p
    return out


def main() -> None:
    off, on = Path(sys.argv[1]), Path(sys.argv[2])
    args = dict(a.split("=", 1) for a in sys.argv[3:] if "=" in a)
    t = [int(v) for v in args["--ticks"].split(":")]
    step = t[2] if len(t) > 2 else 2
    crop = [int(v) for v in args.get("--crop", "0,0,640,360").split(",")]
    wrap = int(args.get("--wrap", "12"))
    fo, fn = frames(off), frames(on)
    ticks = [k for k in range(t[0], t[1] + 1, step) if k in fo and k in fn]
    x, y, w, h = crop
    rows = (len(ticks) + wrap - 1) // wrap
    W = Image.new("RGB", (w * min(wrap, len(ticks)), (h * 2 + 14) * rows), (0, 0, 0))
    dr = ImageDraw.Draw(W)
    for i, k in enumerate(ticks):
        cx, ry = (i % wrap) * w, (i // wrap) * (h * 2 + 14)
        for j, src in enumerate((fo[k], fn[k])):
            W.paste(Image.open(src).convert("RGB").crop((x, y, x + w, y + h)), (cx, ry + j * h))
        dr.text((cx + 2, ry + 2 * h + 1), f"t{k} off/on", fill=(255, 255, 0))
    W.save(args["--out"])
    print(args["--out"], W.size, len(ticks), "cells")


if __name__ == "__main__":
    main()
