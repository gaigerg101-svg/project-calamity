#!/usr/bin/env python3
"""Run 58 F (the lead, 14:04): NO WALK PLAYS INTO THE FINALE. One command: a capture-free walk from JUMP TO SAPHEART with no stop_at
(it wins the Forest's boss, the climb out or the card, then reaches the Hall's gate) must END on its first `finale:*` context: nothing
after it in the timeline, the stop note present, result PASS (the Hall's gate is not a fail).

  python tools/r58f/finale_stop_check.py [--start=sapheart] [--timeout=420]      exit 0 = PASS, 1 = FAIL

Seen red before the R58F hunk in tools/bots/walkthrough.gd (no second red run: a red run plays Desire's fight): the lead's Forest-boss
lane-check walk at 11:55 (finale:chamber 72.6 s -> t1 / ledge / t2 / fall / choose / ending) and lane F's capture-free segment from
FOREST_EDGE at 13:51 (finale:chamber 116.0 s -> ... -> ending 202.7 s). The walk folder is deleted after the check.
"""
from __future__ import annotations

import json
import os
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    start = args.get("start", "sapheart")
    head = subprocess.run(["git", "rev-parse", "--short=8", "HEAD"], cwd=ROOT, capture_output=True, text=True).stdout.strip()
    out = ROOT / "proofs" / os.environ.get("CALAMITY_RUN_DIR", "r58") / f"walk_finalecheck_{head}"
    r = subprocess.run([sys.executable, str(ROOT / "tools" / "bots" / "walkthrough.py"), "--build=finalecheck", f"--start={start}", "--nocap=1", "--lean=1",
                        "--class=sword", "--max=400", f"--timeout={args.get('timeout', '420')}"], cwd=ROOT, capture_output=True, text=True)
    log = out / "walk_log.json"
    if not log.exists():
        print("FAIL: no walk log", r.stdout[-400:])
        return 1
    j = json.loads(log.read_text(encoding="utf-8"))
    shutil.rmtree(out, ignore_errors=True)
    enters = [(e["t"], str(e["what"])[6:]) for e in j.get("timeline", []) if str(e.get("what", "")).startswith("enter ")]
    first = next((i for i, (_, c) in enumerate(enters) if c.startswith("finale:")), -1)
    stop = any("no --allow_finale" in str(e.get("what", "")) or "the BEGIN walk stops here" in str(e.get("what", "")) for e in j.get("timeline", []))
    after = enters[first + 1:] if first >= 0 else []
    print(f"walk {j.get('result')} {j.get('seconds')} s; finale entered at {enters[first][0] if first >= 0 else '-'} s as {enters[first][1] if first >= 0 else '-'}; contexts after it: {[c for _, c in after]}; stop note: {stop}")
    ok = first >= 0 and not after and stop and j.get("result") == "PASS"
    print("PASS" if ok else "FAIL")
    return 0 if ok else 1


if __name__ == "__main__":
    raise SystemExit(main())
