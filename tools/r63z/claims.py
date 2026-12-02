#!/usr/bin/env python3
"""Run 63 lane Z: the last fight's three claims from a reading's JSONL (tools/r63z/last_reading.py), the lead's call 6:
  (1) first-try wins of the whole fight 6-12 of 24; (2) a win's fight time (the Hall + the Cloister + the Fall, no cutscenes) 100-180 s with
  every form >= 20 %; (3) 0 deaths without the killing move's tell (the killing hit's move and the ticks from its start; a hit the bot could
  not pin on a move it saw start is "other": listed, never hidden).

  python tools/r63z/claims.py proofs/r63/z/<reading>.jsonl
"""
from __future__ import annotations

import json
import sys
from collections import Counter
from pathlib import Path


def main() -> int:
    rows = [json.loads(ln) for ln in Path(sys.argv[1]).read_text(encoding="utf-8").splitlines() if ln.strip()]
    n = len(rows)
    a = rows[0] if rows else {}
    print(f"ARRIVAL level {a.get('level')}, max HP {a.get('hero_max_hp')}, door HP {a.get('door_hp')}, kit {a.get('kit')}, weapons (sword, magic, bow) {a.get('weapons')}, r63_combat {a.get('r63_combat')}")
    wins = [r for r in rows if r.get("result") == "won"]
    print(f"(1) WINS {len(wins)} of {n} (band 6-12 of 24)")
    for r in wins:
        ph = r.get("phase_s", {})
        fight = sum(float(ph.get(k, 0.0)) for k in ("chamber", "ledge", "fall"))
        shares = {k: round(100.0 * float(ph.get(k, 0.0)) / max(1e-6, fight)) for k in ("chamber", "ledge", "fall")}
        print(f"(2)   {r.get('style')} seed {r.get('seed')}: fight {fight:.1f} s, shares % {shares}, min {min(shares.values())} %, hits {r.get('hits_taken')}")
    by_phase: Counter = Counter()
    killers: Counter = Counter()
    untold = 0
    for r in rows:
        if r.get("result") != "died":
            continue
        by_phase[r.get("died_in", "?")] += 1
        hl = r.get("hurt_log", [])
        last = hl[-1] if hl else [0, "none", 0, "", 0]
        mv, since = str(last[1]), int(last[2])
        killers[mv] += 1
        if mv in ("other", "none"):
            untold += 1
            print(f"(3)   UNPINNED death: {r.get('style')} seed {r.get('seed')} in {r.get('died_in')}: last hit {last}")
    print(f"      deaths by form {dict(by_phase)}; killing moves {killers.most_common()}; deaths the bot could not pin on a move it saw: {untold}")
    hits: Counter = Counter()
    for r in rows:
        for h in r.get("hurt_log", []):
            hits[str(h[1])] += 1
    total = sum(hits.values())
    print("      hits by move (share of all hits): " + ", ".join(f"{m} {c} ({100 * c // max(1, total)} %)" for m, c in hits.most_common()))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
