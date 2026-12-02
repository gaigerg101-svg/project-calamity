#!/usr/bin/env python3
"""Run 56 lane B: OFF | ON pairs from tools/r56b/space_shots.gd's in-game frames, one row per camera left, at 1x (+ a greyscale copy).

    python tools/r56b/onoff_sheet.py <shots_dir> <space> <out.png> [--lefts=0,320,640]
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageDraw


def main() -> int:
    d, space, out = Path(sys.argv[1]), sys.argv[2], Path(sys.argv[3])
    lefts = None
    for a in sys.argv[4:]:
        if a.startswith("--lefts="):
            lefts = [int(v) for v in a.split("=", 1)[1].split(",")]
    if lefts is None:
        lefts = sorted({int(p.stem.split("_")[-1]) for p in d.glob(f"{space}_on_*.png")})
    sheet = Image.new("RGB", (1288, 368 * len(lefts)), (0, 0, 0))
    dr = ImageDraw.Draw(sheet)
    for i, l in enumerate(lefts):
        for j, m in enumerate(("off", "on")):
            p = d / f"{space}_{m}_{l}.png"
            if p.exists():
                sheet.paste(Image.open(p).convert("RGB"), (648 * j, 368 * i))
            dr.rectangle((648 * j + 2, 368 * i + 2, 648 * j + 118, 368 * i + 14), fill=(0, 0, 0))
            dr.text((648 * j + 4, 368 * i + 3), f"{m.upper()} in game, cam {l}", fill=(255, 255, 255))
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out)
    sheet.convert("L").save(str(out).replace("_1x", "_grey_1x"))
    print(out, sheet.size)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
