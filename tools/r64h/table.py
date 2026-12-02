"""Run 64 H: one line per reading from the per-fight lines: wins, each win's seconds, deaths by move, contact touches a fight, the boss's max HP.

    python tools/r64h/table.py <tag> [<tag> ...]      (logs: proofs/r64/h/balance/<tag>_s*.log)
"""
from __future__ import annotations

import glob
import json
import re
import statistics
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def main() -> int:
    for tag in sys.argv[1:]:
        fights = []
        for f in sorted(glob.glob(str(ROOT / "proofs" / "r64" / "h" / "balance" / f"{tag}_s*.log"))):
            for m in re.finditer(r"(?:R57|R60B) BOSS \d+ (\{.*\})", Path(f).read_text(encoding="utf-8", errors="replace")):
                try:
                    fights.append(json.loads(m.group(1)))
                except json.JSONDecodeError:
                    pass
        wins = [r for r in fights if r.get("result") == "won"]
        secs = sorted(float(r.get("seconds", 0)) for r in wins)
        deaths: dict = {}
        for r in fights:
            d = r.get("death") or {}
            if d:
                deaths[d.get("move", "?")] = deaths.get(d.get("move", "?"), 0) + 1
        touches = [int((r.get("r64_contact") or {}).get("touches", 0)) for r in fights]
        contact_hits = sum(int((r.get("hurt_by") or {}).get("contact", 0)) for r in fights)
        hits = sum(int(r.get("hits_taken", 0)) for r in fights)
        mx = sorted({int((r.get("r64_contact") or {}).get("boss_max_hp", -1)) for r in fights})
        on = sorted({bool((r.get("r64_contact") or {}).get("on", False)) for r in fights})
        print(f"R64H {tag}: wins {len(wins)}/{len(fights)} | win s {secs} (median {statistics.median(secs) if secs else '-'}) | deaths {deaths} | "
              f"contact hits {contact_hits} of {hits} | touches/fight {touches} | boss max HP {mx} | contact {on}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
