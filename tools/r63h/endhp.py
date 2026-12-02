"""Run 63 H: the winners' END HP of a 24-fight reading (the lead, 02:10: lane Z's door HP), from the per-seed logs.

    python tools/r63h/endhp.py <tag> [--dir=proofs/r63/b/balance] [--stage=r60b|r57]

Prints one line: "R63H ENDHP <tag> wins=<n> end_hp=<sorted list> median=<m> dist={hp: count}". Reads "hero_hp_left" from each won fight's line
(R60B BOSS / R57 BOSS); a log written before that field existed prints "?" for each win.
"""
from __future__ import annotations

import collections
import glob
import json
import re
import statistics
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def main() -> int:
    if len(sys.argv) < 2:
        print(__doc__)
        return 2
    tag = sys.argv[1]
    d = ROOT / "proofs" / "r63" / "b" / "balance"
    pat = r"R60B BOSS \d+ (\{.*\})"
    for a in sys.argv[2:]:
        if a.startswith("--dir="):
            d = ROOT / a.split("=", 1)[1]
        elif a == "--stage=r57":
            pat = r"R57 BOSS \d+ (\{.*\})"
    hps: list = []
    for f in sorted(glob.glob(str(d / f"{tag}_s*.log"))):
        s = Path(f).read_text(encoding="utf-8", errors="replace")
        for m in re.finditer(pat, s):
            try:
                r = json.loads(m.group(1))
            except json.JSONDecodeError:
                continue
            if r.get("result") == "won":
                hps.append(r.get("hero_hp_left", "?"))
    nums = sorted(h for h in hps if isinstance(h, int))
    med = statistics.median(nums) if nums else "?"
    print(f"R63H ENDHP {tag} wins={len(hps)} end_hp={sorted(hps, key=str)} median={med} dist={dict(sorted(collections.Counter(hps).items(), key=str))}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
