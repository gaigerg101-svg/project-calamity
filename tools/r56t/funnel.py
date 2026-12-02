#!/usr/bin/env python3
"""Run 56 lane T: the novice walk's meter (ANSWERS 7b) as one table, from a walk_log.json's r56t.funnel (row ON: H1-H3, Y1-Y8_attack; row OFF:
R56Novice's old_<step> rows for today's yard). Ticks are 60 Hz physics frames.

  python tools/r56t/funnel.py <walk_log.json> [<baseline walk_log.json>]
Columns: cap (the tick its cap first showed, or - for a lesson whose cap never had to show), cap->right (ticks from the cap to his first press of
its key), fails, idle max (the longest stretch in its screen with no progress), LOST (idle > 300), seconds (from the previous lesson's end to
its own end), and the seconds since the last NEW input's cap (the bar: >= 20 s between new inputs).
"""
from __future__ import annotations

import json
import sys

NEW_INPUT = {"H1", "H2", "H3", "Y3", "Y5", "Y7"}  # MOVE, JUMP, LOOK, HOLD JUMP, ATTACK, AIR ATTACK (the late caps repeat an input he has)


def rows(path: str) -> list[tuple[str, dict]]:
    with open(path, encoding="utf-8") as f:
        d = json.load(f)
    fun = (d.get("r56t") or {}).get("funnel") or {}
    items = list(fun.items())

    def end(v: dict) -> int:
        return int(v.get("passed", v.get("done", v.get("try", 0))) or 0)
    items.sort(key=lambda kv: end(kv[1]) or 10 ** 9)
    return items


def table(path: str) -> str:
    out = ["| lesson | cap | cap->right | fails | idle max | LOST | s (lesson) | s since last new input |", "|---|---|---|---|---|---|---|---|"]
    prev_end = None
    last_new = None
    for k, v in rows(path):
        end = int(v.get("passed", v.get("done", 0)) or 0)
        cap = v.get("cap")
        secs = f"{(end - prev_end) / 60.0:.1f}" if prev_end and end else "-"
        since = "-"
        if k in NEW_INPUT and cap is not None:
            since = f"{(int(cap) - last_new) / 60.0:.1f}" if last_new is not None else "first"
            last_new = int(cap)
        out.append(f"| {k} | {cap if cap is not None else '-'} | {v.get('cap_to_right', '-')} | {v.get('fails', 0)} | {v.get('idle_max', '-')} | "
                   f"{'LOST' if v.get('lost') else 'no'} | {secs} | {since} |")
        if end:
            prev_end = end
    return "\n".join(out)


def main() -> int:
    for p in sys.argv[1:]:
        print(f"### {p}\n{table(p)}\n")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
