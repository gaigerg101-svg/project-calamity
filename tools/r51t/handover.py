#!/usr/bin/env python3
"""Run 51 lane T: the hand-over between two links (strike end -> the next link's first tell tick), per phase, from batch jsonl files.
  python tools/r51t/handover.py <tag> [<tag> ...]
"""
from __future__ import annotations

import json
import statistics
import sys
from pathlib import Path

OUT = Path(__file__).resolve().parents[2] / "proofs" / "r51" / "t"


def main() -> int:
    for tag in sys.argv[1:]:
        hands: dict[int, list[int]] = {}
        for ln in (OUT / f"batch_{tag}.jsonl").read_text(encoding="utf-8").splitlines():
            if not ln.strip():
                continue
            for m in json.loads(ln).get("_moves", []):
                if int(m.get("hand_f", -1)) >= 0 and not m.get("after_fin", True) and "tell_t" in m:
                    hands.setdefault(int(m.get("phase", 1)), []).append(int(m["hand_f"]))
        print(tag, "; ".join(f"P{p}: n={len(v)} median {statistics.median(v):.0f} p25 {sorted(v)[len(v) // 4]} p75 {sorted(v)[3 * len(v) // 4]}"
                             for p, v in sorted(hands.items())))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
