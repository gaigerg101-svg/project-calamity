#!/usr/bin/env python3
"""Run 48 lane F: diff two drift_probe runs (tools/r48f/drift_probe.gd). The first tick they part, which field parted first, the context, and the
hazards' lifetimes in each run (a lifetime that differs between two runs of the same code is an idle-time reader: an AnimatedSprite2D's
animation_finished, a process-time timer).
  python tools/r48f/drift_diff.py <a.jsonl> <b.jsonl>
"""
from __future__ import annotations

import json
import sys

KEYS = ["x", "y", "i", "a", "s", "st", "hz", "born", "fr", "hp"]


def load(p: str) -> list[dict]:
    out = []
    with open(p, encoding="utf-8", errors="replace") as f:
        for ln in f:
            try:
                out.append(json.loads(ln))
            except ValueError:
                pass
    return out


def main() -> int:
    a, b = load(sys.argv[1]), load(sys.argv[2])
    n = min(len(a), len(b))
    first = -1
    for k in range(n):
        diff = [key for key in KEYS if a[k].get(key) != b[k].get(key)]
        if diff:
            first = k
            print(f"first parting at tick {a[k]['t']}: {', '.join(diff)} (idle frames a {a[k]['idle']} b {b[k]['idle']})")
            for j in range(max(0, k - 4), min(n, k + 3)):
                print("  a", {key: a[j].get(key) for key in ["t", "idle"] + KEYS})
                print("  b", {key: b[j].get(key) for key in ["t", "idle"] + KEYS})
            break
    if first < 0:
        print(f"identical over {n} ticks")
    la = [life for r in a for life in r.get("fr", [])]
    lb = [life for r in b for life in r.get("fr", [])]
    print(f"hazard lifetimes a ({len(la)}): {la[:40]}")
    print(f"hazard lifetimes b ({len(lb)}): {lb[:40]}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
