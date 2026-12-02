#!/usr/bin/env python3
"""log_runs: the clip sequence of a capture log (proofs/.../*_log.json): run-length encoded (tick, clip, legs clip, state) so a tape's moves can be checked without watching the video.

    python -I tools/pixellab/log_runs.py proofs/r6/hero/sword_dirs_log.json
"""
import json
import sys

d = json.load(open(sys.argv[1], encoding="utf-8"))
rows = d if isinstance(d, list) else d.get("rows", d.get("frames", d.get("log", [])))
prev = None
start = 0
out = []
for i, r in enumerate(rows):
    vis = r.get("Visual", {})
    h = r.get("Hero", {})
    key = (vis.get("anim", ""), vis.get("legs", ""), h.get("state", ""), r.get("Combat", {}).get("atk", ""))
    if key != prev:
        if prev is not None:
            out.append((start, i - 1) + prev)
        prev, start = key, i
out.append((start, len(rows) - 1) + prev)
for o in out:
    print(f"{o[0]:4d}-{o[1]:4d}  anim={o[2]:<22} legs={o[3]:<10} state={o[4]:<8} move={o[5]}")
