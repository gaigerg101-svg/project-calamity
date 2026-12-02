#!/usr/bin/env python3
"""Run 56 lane T: one reader round from several lesson_strips.py outputs (one per walk: home + town, the yard), shuffled together under fresh
neutral names (grid_01.png ...), the combined key apart (KEY_not_for_readers.json / .txt beside the grids folder, never in it).

  python tools/r56t/merge_grids.py --out=<round dir> <part dir> [<part dir> ...] [--seed=56]
"""
from __future__ import annotations

import json
import random
import shutil
import sys
from pathlib import Path


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    parts = [Path(a) for a in sys.argv[1:] if not a.startswith("--")]
    out = Path(args["out"])
    grids = out / "grids"
    grids.mkdir(parents=True, exist_ok=True)
    for old in grids.glob("grid_*.png"):
        old.unlink()
    items: list[tuple[Path, dict]] = []
    for p in parts:
        key = json.loads((p / "KEY_not_for_readers.json").read_text(encoding="utf-8"))
        for k in key:
            items.append((p / "grids" / k["grid"], k))
    random.Random(int(args.get("seed", "56"))).shuffle(items)
    combined = []
    for i, (src, k) in enumerate(items, 1):
        name = f"grid_{i:02d}.png"
        shutil.copyfile(src, grids / name)
        combined.append({**k, "grid": name, "from_part": str(src.parent.parent)})
    (out / "KEY_not_for_readers.json").write_text(json.dumps(combined, indent=1), encoding="utf-8", newline="\n")
    with open(out / "KEY_not_for_readers.txt", "w", encoding="utf-8", newline="\n") as f:
        for k in combined:
            f.write(f"{k['grid']}  {k['kind']:8s} {k['id']:10s} {k.get('place', ''):6s} t0={k['t0']} ({k['t0_from']})  right input: {k['input']}\n")
    print(f"{len(combined)} grids in {grids}; key: {out / 'KEY_not_for_readers.txt'}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
