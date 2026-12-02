"""Run 63 W (W4: "no 10 s without a foe or a jump"): reads a walk's walk_log.json and prints every stretch longer than --gap seconds in which the
walk bot neither waited on a foe (a ':wait' context: the walk's own mark of a fight in its way) nor started a jump / hook / dash / drop op, with the
area and the hero's x at both ends. A rough instrument (the bot's ops, not a person's), read beside the walk's stills.
  python tools/r63w/empty_stretch.py <walk folder or walk_log.json> [--gap=10] [--area=forest]
"""
from __future__ import annotations

import json
import os
import re
import sys


def main() -> int:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    gap = 10.0
    area = ""
    for a in sys.argv[1:]:
        if a.startswith("--gap="):
            gap = float(a.split("=", 1)[1])
        elif a.startswith("--area="):
            area = a.split("=", 1)[1]
    if not args:
        print(__doc__)
        return 2
    p = args[0]
    if os.path.isdir(p):
        p = os.path.join(p, "walk_log.json")
    d = json.load(open(p, encoding="utf-8"))
    events: list[tuple[float, str, int]] = []  # (t, ctx, x)
    ctx = ""
    last_x = -1
    for n in d.get("timeline", []):
        s = str(n.get("what", "")) if isinstance(n, dict) else str(n)
        t = float(n.get("t", 0.0)) if isinstance(n, dict) else 0.0
        m = re.search(r"hero=\((-?\d+),(-?\d+)\)", s)
        if m:
            last_x = int(m.group(1))
        if s.startswith("enter "):
            ctx = s[6:]
            if ctx.endswith(":wait"):
                events.append((t, ctx, last_x))
            continue
        if re.search(r'"op": "(jump|hook|dash|drop|ride|shaft)"', s):
            events.append((t, ctx, last_x))
    if area:
        events = [e for e in events if e[1].startswith(area)]
    found = 0
    for (t0, c0, x0), (t1, c1, x1) in zip(events, events[1:]):
        if t1 - t0 > gap and c0.split(":")[:2] == c1.split(":")[:2]:
            found += 1
            print("EMPTY %.1f s  %s  t %.1f-%.1f  x %d-%d" % (t1 - t0, ":".join(c0.split(":")[:3]).replace(":wait", ""), t0, t1, x0, x1))
    print("R63W EMPTY_STRETCH %s gaps>%gs=%d events=%d" % (p, gap, found, len(events)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
