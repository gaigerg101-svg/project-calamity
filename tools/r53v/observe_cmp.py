#!/usr/bin/env python3
"""Run 53 lane V: an observer walk's per-room worst frame vs the step-0 baseline (tools/r53/room_base.json; REDTEAM 8: a room fails only worse than
max(1.15 x base, base + 40 ms) on 2 of 2 walks). python tools/r53v/observe_cmp.py <audit.jsonl> [<audit.jsonl> ...]"""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
base = json.loads((ROOT / "tools/r53/room_base.json").read_text(encoding="utf-8"))
for p in sys.argv[1:]:
    worst: dict = {}
    for ln in Path(p).read_text(encoding="utf-8", errors="replace").splitlines():
        try:
            r = json.loads(ln)
        except json.JSONDecodeError:
            continue
        if r.get("k") == "hitch":
            room = r.get("room", "?")
            worst[room] = max(worst.get(room, 0.0), float(r.get("ms", 0)))
    print(p)
    for room, ms in sorted(worst.items()):
        b = base.get(room)
        bar = max(1.15 * b, b + 40.0) if b else None
        mark = "" if b is None else ("  OVER" if ms > bar else "  ok")
        print(f"  {room:14s} worst {ms:7.1f} ms   base {b if b is not None else '-'}   bar {bar if bar is not None else '-'}{mark}")
