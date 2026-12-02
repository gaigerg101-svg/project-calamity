"""Run 47 lane M: export r15 key drawings as pin PNGs for a pixminimax segment.
  python tools/r47m/pins.py <take> <first_idx> <last_idx>    -> assets/bosses/desire_r47/src/<phase>/_takes/<take>/pin_first.png, pin_last.png
Run from the repo; PHASE env (fall|cloister) picks the folder (default fall)."""
from __future__ import annotations
import os, sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
import atlas

ROOT = atlas.ROOT


def take_dir(take: str) -> Path:
    return ROOT / "assets/wip/r47m/takes" / take


if __name__ == "__main__":
    take, a, b = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
    d = take_dir(take)
    d.mkdir(parents=True, exist_ok=True)
    atlas.cell(a).save(d / "pin_first.png")
    atlas.cell(b).save(d / "pin_last.png")
    print(d)
