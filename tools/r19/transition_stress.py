#!/usr/bin/env python3
"""Run 19 lane A: the transition stress test, all three transitions (30 runs each), through the lane's Godot slot.
Writes proofs/r19/stress/<transition>.json and prints one summary line each. Exit 1 if any run failed.

  python tools/r19/transition_stress.py                 hall, cloister, fall at 30 runs
  python tools/r19/transition_stress.py hall --runs=6   one transition, fewer runs
Each Godot call is capped at 290 s (the capture rule: 5 minutes of wall time).
"""
from __future__ import annotations

import json
import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
os.environ.setdefault("CALAMITY_GODOT_SLOT", r"Local\CalamityGodotR19A")
from godot_slot import run_godot  # noqa: E402


def main() -> int:
    which = [a for a in sys.argv[1:] if not a.startswith("--")] or ["hall", "cloister", "fall"]
    extra = [a for a in sys.argv[1:] if a.startswith("--")]
    bad = 0
    for t in which:
        r = run_godot(["--headless", "--fixed-fps", "60", "--path", str(ROOT), "res://tools/r19/transition_stress.tscn", "--", f"--transition={t}"] + extra, timeout_s=290)
        got = None
        for line in r.stdout.splitlines():
            if line.startswith("STRESS_RUN") and '"ok":false' in line.replace(" ", ""):
                print(line)
            if line.startswith("STRESS_RESULT"):
                got = json.loads(line.split(" ", 1)[1])
        if got is None:
            print(r.stdout[-2500:])
            print(f"{t}: NO RESULT (timed out: {r.timed_out})")
            bad += 1
            continue
        print(f"{t}: {got['runs'] - got['fails']}/{got['runs']} ok, lead max {got['lead_f_max']} ticks, median {got['lead_f_median']}, {got['wall_s']} s")
        bad += got["fails"]
    return 1 if bad else 0


if __name__ == "__main__":
    raise SystemExit(main())
