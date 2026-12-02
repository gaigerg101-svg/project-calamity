#!/usr/bin/env python3
"""Run 21 lane B: before / after pairs (side by side, 1x each, labels under): the reference is the last build GG saw (Run 20's final walk,
main's proofs/r20/walk_final_ce6dacb7), the after a still from this lane's walk.

    python tools/r21/b_before_after.py <name> <before.png[:tile]> <after.png>     tile = column,row of a 640x360 sheet (r20 stills_00.png)
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]


def load(spec: str) -> Image.Image:
    if spec.count(":") >= 2:  # C:/...:c,r
        path, tile = spec.rsplit(":", 1)
        im = Image.open(path).convert("RGB")
        c, r = (int(v) for v in tile.split(","))
        return im.crop((c * 640, r * 360, c * 640 + 640, r * 360 + 360))
    return Image.open(spec).convert("RGB").resize((640, 360), Image.NEAREST)


def main() -> None:
    name, before, after = sys.argv[1], sys.argv[2], sys.argv[3]
    b, a = load(before), load(after)
    out = Image.new("RGB", (640 * 2 + 8, 360 + 16), (0, 0, 0))
    out.paste(b, (0, 0))
    out.paste(a, (648, 0))
    d = ImageDraw.Draw(out)
    d.text((4, 362), "BEFORE (Run 20, last build GG saw)", fill=(200, 200, 200))
    d.text((652, 362), "AFTER (Run 21 B)", fill=(200, 200, 200))
    p = ROOT / "proofs" / "r21" / "b" / f"{name}_before_after.png"
    p.parent.mkdir(parents=True, exist_ok=True)
    out.save(p)
    print(p)


if __name__ == "__main__":
    main()
