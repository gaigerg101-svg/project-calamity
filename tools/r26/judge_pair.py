"""Run 26 (the lead): the blind judge's pair. Copies one room's sheet from two GG frames sets as A.png / B.png in two orders, with no names.

  python tools/r26/judge_pair.py --x=<frames dir> --y=<frames dir> --room=<id|moments> [--tag=<label>]

Writes proofs/r26/judge/<NN>_<room>[_<tag>]/order1/{A,B}.png (A = x) and order2/{A,B}.png (A = y), and key.json (which is which: the lead's
only; the judge is never shown it). Prints the two folders to hand to two fresh judges (docs/goal26/JUDGE_BRIEF.md).
"""
from __future__ import annotations

import argparse
import json
import shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--x", required=True)
    ap.add_argument("--y", required=True)
    ap.add_argument("--room", required=True)
    ap.add_argument("--tag", default="")
    a = ap.parse_args()
    import os
    base = ROOT / "proofs" / os.environ.get("CALAMITY_RUN_DIR", "r26") / "judge"  # Run 28: proofs/r28/judge with CALAMITY_RUN_DIR=r28
    base.mkdir(parents=True, exist_ok=True)
    n = len([p for p in base.iterdir() if p.is_dir()]) + 1
    d = base / f"{n:02d}_{a.room}{('_' + a.tag) if a.tag else ''}"
    sx = Path(a.x) / "sheets" / f"{a.room}.png"
    sy = Path(a.y) / "sheets" / f"{a.room}.png"
    for p in (sx, sy):
        if not p.exists():
            print("MISSING", p)
            return 1
    for order, (pa, pb) in (("order1", (sx, sy)), ("order2", (sy, sx))):
        (d / order).mkdir(parents=True, exist_ok=True)
        shutil.copyfile(pa, d / order / "A.png")
        shutil.copyfile(pb, d / order / "B.png")
    (d / "key.json").write_text(json.dumps({"order1": {"A": str(a.x), "B": str(a.y)}, "order2": {"A": str(a.y), "B": str(a.x)}}, indent=1))
    print(d / "order1")
    print(d / "order2")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
