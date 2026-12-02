#!/usr/bin/env python3
"""Run 19 lane B: Desire's drawing in the fight, audited from transform_shots --logall logs (one line a tick: anim, position, drawing).
  python -I tools/r19b/fight_audit.py <log> [<log> ...]
Reports per clip the longest run of one drawing (ticks) and the position POPS (a jump over POP_PX in one tick that no blink explains),
then the worst offenders (the brief: "an audit of frame holds and position pops for every clip; fix the worst 10")."""
import re
import sys
from collections import defaultdict

POP_PX = 18.0
HOLD_MAX = 12
BLINKS = ("blink", "veil", "vanish", "appear", "tele")
LINE = re.compile(r"frame (\d+) anim (\S+) pos \(([-\d.]+), ([-\d.]+)\) drawing (\d+)")


def audit(path: str) -> tuple[dict, list]:
    holds: dict = defaultdict(int)
    pops: list = []
    last = None
    run = 0
    for ln in open(path, encoding="utf-8", errors="ignore"):
        m = LINE.search(ln)
        if not m:
            continue
        f, anim, x, y, d = int(m[1]), m[2], float(m[3]), float(m[4]), int(m[5])
        if last and last[1] == anim and last[4] == d:
            run += 1
        else:
            run = 1
        holds[anim] = max(holds[anim], run)
        if last and f == last[0] + 1:
            dx, dy = x - last[2], y - last[3]
            dist = (dx * dx + dy * dy) ** 0.5
            if dist > POP_PX and not any(b in anim or b in last[1] for b in BLINKS):
                pops.append((dist, f, last[1], anim))
        last = (f, anim, x, y, d)
    return holds, pops


def main() -> None:
    allh: dict = {}
    allp: list = []
    for p in sys.argv[1:]:
        h, pp = audit(p)
        for k, v in h.items():
            allh[k] = max(allh.get(k, 0), v)
        allp += [(d, f, a, b, p) for d, f, a, b in pp]
    print("HOLDS over %d ticks:" % HOLD_MAX)
    for k, v in sorted(allh.items(), key=lambda kv: -kv[1]):
        if v > HOLD_MAX:
            print("  %-28s %d" % (k, v))
    print("POPS over %.0f px (worst 15):" % POP_PX)
    for d, f, a, b, p in sorted(allp, reverse=True)[:15]:
        print("  %6.1f px  tick %5d  %s -> %s  (%s)" % (d, f, a, b, p.split("/")[-1]))


if __name__ == "__main__":
    main()
