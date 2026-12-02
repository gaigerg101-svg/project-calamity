#!/usr/bin/env python3
"""Run 58 lane Y: a blind-judge set (the ridge's bar: two fresh judges, hidden order, old vs new at 1x on the same stills).

    python tools/r58y/judge_pairs.py <off_dir> <on_dir> <out_dir> [--spots=0,2,4,5,7,9] [--seed=58]

Writes <out_dir>/pair_<k>.png (two 640x360 stills side by side, a 4 px gap, NO labels; which side is new is decided by the seed) and
<out_dir>/_key.json (pair -> which side is the new one: for the lead only, never shown to a judge), plus <out_dir>/QUESTION.txt.
"""
from __future__ import annotations

import json
import random
import sys
from pathlib import Path

from PIL import Image

QUESTION = """Each picture shows two screens of the same place in a 2D game, side by side (left | right), at their real pixel size.
For each picture, answer in one line: which side (left or right) looks painted with more care and reads better as a place, and which side
lets you see the small figure standing on the ground more easily (left, right, or same). Then one short reason in your own words."""


def main() -> int:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    opts = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    off_dir, on_dir, out = Path(args[0]), Path(args[1]), Path(args[2])
    spots = [int(s) for s in opts.get("spots", "0,2,4,5,7,9").split(",")]
    r = random.Random(int(opts.get("seed", "58")))
    out.mkdir(parents=True, exist_ok=True)
    key = {}
    for k, s in enumerate(spots):
        a = Image.open(off_dir / f"off_{s}.png").convert("RGB")
        b = Image.open(on_dir / f"on_{s}.png").convert("RGB")
        new_left = r.random() < 0.5
        left, right = (b, a) if new_left else (a, b)
        im = Image.new("RGB", (1284, 360), (0, 0, 0))
        im.paste(left, (0, 0))
        im.paste(right, (644, 0))
        im.save(out / f"pair_{k}.png")
        key[f"pair_{k}"] = "left" if new_left else "right"
    (out / "_key.json").write_text(json.dumps(key, indent=1))
    (out / "QUESTION.txt").write_text(QUESTION)
    print("judge_pairs:", len(spots), "pairs ->", out)
    return 0


if __name__ == "__main__":
    sys.exit(main())
