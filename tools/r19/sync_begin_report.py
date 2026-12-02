#!/usr/bin/env python3
"""Run 19 lane C: reads a BEGIN run's real-audio sync log (proofs/r19/music/sync_log_begin.json, copied from the run's user://
r19_sync_log.json) and prints, per kind, the error against the beat (or the named hit), and the named moments at their song times
beside MUSIC_PLAN_REFINED.md's.

  python tools/r19/sync_begin_report.py [log.json]
"""
from __future__ import annotations

import json
import sys
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PLAN = {"window_break": "the transformation 1:42.76-1:49.21 (near-silence on the next downbeat)",
        "transform_slam": "phase 2 slams in on a downbeat at 1:49.21",
        "edge": "the edge section 3:14.65",
        "choice": "the choice 3:43.15 (loops)",
        "final_impact": "the impact 3:49.22",
        "impact (hit)": "the hit at 3:50.09"}


def mmss(s: float) -> str:
    return "%d:%05.2f" % (int(s // 60), s % 60)


def main() -> None:
    p = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "proofs/r19/music/sync_log_begin.json"
    d = json.loads(p.read_text(encoding="utf-8"))
    by = defaultdict(list)
    for e in d["events"]:
        by[e["kind"]].append(e)
    print("kind        n   median|ms|  max|ms|  within 1 frame  never early")
    for k in ("beat", "jump_from", "cut", "named", "hit", "flow"):
        v = by.get(k, [])
        if not v:
            continue
        a = sorted(abs(e["err_ms"]) for e in v)
        print("%-10s %3d   %8.1f  %8.1f   %5.0f%%        %s" % (k, len(v), a[len(a) // 2], a[-1], 100 * sum(1 for x in a if x <= 1000 / 60) / len(a),
                                                          all(e["err_ms"] >= -0.5 for e in v)))
    print("\nnamed moments (song time, error):")
    for e in d["events"]:
        if e["kind"] == "named":
            print("  %-15s %s  %+.1f ms   plan: %s" % (e["what"], mmss(e["pos_s"]), e["err_ms"], PLAN.get(e["what"], "")))
        elif e["kind"] == "hit":
            print("  %-15s %s  %+.1f ms   plan: %s" % ("impact (hit)", mmss(e["pos_s"]), e["err_ms"], PLAN["impact (hit)"]))
        elif e["kind"] == "flow" and e["what"] in ("edge", "choice"):
            print("  %-15s %s  %+.1f ms   plan: %s" % (e["what"], mmss(e["pos_s"]), e["err_ms"], PLAN[e["what"]]))
        elif e["kind"] == "jump_from" and e["what"] == "p2":
            print("  %-15s %s  (a jump out of p2: the slam restarts p2 at 1:49.21; the edge crack jumps to 3:14.65)" % ("p2 jump", mmss(e["pos_s"])))


if __name__ == "__main__":
    main()
