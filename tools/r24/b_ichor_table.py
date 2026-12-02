#!/usr/bin/env python3
"""Run 24 lane B (B5): the chain's Ichor and level curve from the data (data/trials.json waves x data/enemies/*.json ichor_drop, the Mote
Swarm = 6 moths; data/levels.json thresholds). Prints one row per room: its Ichor, the running total, the level on leaving it. Run 0 waves
(no elite). Usage: python tools/r24/b_ichor_table.py [--md]"""
from __future__ import annotations

import glob
import json
import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def main() -> int:
    drops = {os.path.basename(f)[:-5]: int(json.load(open(f)).get("ichor_drop", 0)) for f in glob.glob(str(ROOT / "data/enemies/*.json"))}
    levels = json.load(open(ROOT / "data/levels.json"))["levels"]
    trials = json.load(open(ROOT / "data/trials.json"))
    def level(xp: int) -> int:
        lv = 1
        for r in levels:
            if xp >= r["xp"]:
                lv = max(lv, r["level"])
        return lv
    total = 0
    rows = []
    for r in trials["rooms"]:
        n = 0
        for w in r.get("waves", []):
            for s in w.get("spawn", []):
                n += 6 * drops["mote_moth"] if s[0] == "mote_swarm" else drops.get(s[0], 0) * (3 if len(s) > 3 and s[3] == "elite" else 1)
        total += n
        rows.append((r["id"], n, total, level(total)))
    md = "--md" in sys.argv
    if md:
        print("| room | Ichor | total | level after |\n|---|---|---|---|")
    for rid, n, t, lv in rows:
        print(f"| {rid} | {n} | {t} | {lv} |" if md else f"{rid:10s} {n:4d} {t:5d}  level {lv}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
