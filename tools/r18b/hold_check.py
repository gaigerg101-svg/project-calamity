#!/usr/bin/env python3
"""Run 18 lane B: per Desire clip, the longest run of one drawing (ticks) and the longest-held drawing; flags runs over 12 (the brief: no
drawing held over 12 ticks unless authored) and wind-ups whose key silhouette is held under 8 (phase 3: every pose >= 8 ticks readable).
  python -I tools/r18b/hold_check.py clip [clip ...] | --fall"""
import json
import sys
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
a = json.loads((ROOT / "assets/bosses/desire_r15/desire.json").read_text())["animations"]
clips = sys.argv[1:]
if clips == ["--fall"]:
    f = json.loads((ROOT / "data/bosses/desire_moves.json").read_text(encoding="utf-8"))["fall_r17"]
    clips = sorted({c for c in json.dumps(f["clips"]).replace('"', " ").replace(",", " ").split() if c in a})
for c in clips:
    t = a[c]["tick_to_frame"]
    runs, cur, n = [], t[0], 0
    for x in t:
        if x == cur:
            n += 1
        else:
            runs.append((n, cur)); cur, n = x, 1
    runs.append((n, cur))
    mx = max(runs)
    flag = (" OVER12" if mx[0] > 12 else "") + (" KEY<8" if c.endswith("windup") and mx[0] < 8 else "")
    print(f"{c:22s} ticks {len(t):3d} drawings {len(set(t)):2d} longest {mx[0]:3d}{flag}")
