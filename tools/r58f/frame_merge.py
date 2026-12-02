#!/usr/bin/env python3
"""Run 58 F: one worst-frame table over several walk segments (each a walk dir with the R58F frame log), beside a BEFORE log.

  python tools/r58f/frame_merge.py --before=<walk_log.json> <walk dir> [<walk dir> ...] [--md=<out.md>]

Per place: BEFORE room max (the cut into the next place counts to the place left, as the walk keys it) and AFTER start / room max (the
worst over the segments that visited it). Capture-free walks only (`--nocap=1`): captures add their own cost.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from frame_table import load, table  # noqa: E402


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    dirs = [Path(a) for a in sys.argv[1:] if not a.startswith("--")]
    before = load(Path(args["before"])) if args.get("before") else {}
    bperf = before.get("perf_uncapped_incl_captures", {}) or {}
    rows: dict[str, dict] = {}
    order: list[str] = []
    for d in dirs:
        j = load(d)
        t, _ = table(j, 100.0)
        for r in t:
            pl = r["place"]
            if pl not in rows:
                rows[pl] = {"start": 0.0, "max": 0.0}
                order.append(pl)
            rows[pl]["start"] = max(rows[pl]["start"], float(r.get("start") or 0.0))
            rows[pl]["max"] = max(rows[pl]["max"], float(r.get("max") or 0.0))
    lines = ["| place | BEFORE room max ms | AFTER start ms | AFTER room max ms |", "|---|---|---|---|"]
    for pl in order:
        b = bperf.get(pl, {}).get("max_ms")
        lines.append(f"| {pl} | {'' if b is None else round(float(b))} | {round(rows[pl]['start'])} | {round(rows[pl]['max'])} |")
    text = chr(10).join(lines)
    print(text)
    if args.get("md"):
        Path(args["md"]).write_text(text + chr(10), encoding="utf-8")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
