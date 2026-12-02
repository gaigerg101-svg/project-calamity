#!/usr/bin/env python3
"""Run 63 G: read the R63G lines of one or more walk logs (walk_stdout.txt) and print, per area, the events by kind, the last score and every
results card. The Deep bot pair: a walk that does not fight (the runner) and the same walk with CALAMITY_R63G_FIGHTER=1 (every foe within 140 px
dies through its own die(): the fighter).
  python tools/r63g/pair_read.py <label>=<walk_stdout.txt> [<label>=<walk_stdout.txt> ...]
"""
from __future__ import annotations

import re
import sys
from collections import defaultdict


def read(path: str) -> tuple[dict, list[str]]:
    areas: dict = defaultdict(lambda: {"score": 0, "kinds": defaultdict(int), "pts": defaultdict(int)})
    cards: list[str] = []
    ev = re.compile(r"R63G_EV (\S+) (.+?) (-?\d+) -> (\d+)$")
    for line in open(path, encoding="utf-8", errors="replace"):
        line = line.rstrip()
        m = ev.search(line)
        if m:
            a, what, pts, score = m.group(1), m.group(2), int(m.group(3)), int(m.group(4))
            kind = what.split(" ")[0]
            areas[a]["score"] = score
            areas[a]["kinds"][kind] += 1
            areas[a]["pts"][kind] += pts
        elif "R63_CARD" in line:
            cards.append(line[line.index("R63_CARD"):])
    return areas, cards


def main() -> int:
    for arg in sys.argv[1:]:
        label, path = arg.split("=", 1)
        areas, cards = read(path)
        print(f"== {label}: {path}")
        for a, d in areas.items():
            parts = ", ".join(f"{k} {d['kinds'][k]}x = {d['pts'][k]}" for k in sorted(d["kinds"]))
            print(f"  {a}: score {d['score']} | {parts}")
        for c in cards:
            print(f"  {c}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
