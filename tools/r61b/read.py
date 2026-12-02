#!/usr/bin/env python3
"""Run 61 lane B: ONE command for a boss reading at real damage (headless, fixed 60 fps, its own user://, joypads dropped).
   python tools/r61b/read.py forest --fights=12 --feel=0|1 [--xp=N] [--hero_hp=N] [--weapon=...] [--seed=1] [--timeout=590]
Prints the stage's R61B lines (ARRIVAL first, FIGHT per fight, READ last)."""
from __future__ import annotations

import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
os.environ.setdefault("CALAMITY_RUN_DIR", "r61")
os.environ.setdefault("CALAMITY_USER_TAG", "calamity-demo-3-r61b")
os.environ.setdefault("CALAMITY_GODOT_SLOT", r"Local\CalamityGodotR61B")
from godot_slot import run_godot  # noqa: E402

STAGES = {"forest": "res://tools/r61b/forest_read.tscn",
          "rimefang": "res://tools/r46f/r46f_fight.tscn"}  # pass --bot=person --arena=49 --xp=N --f2.r61_feel=on|off (Run 50's person bot by path)


def main() -> int:
    if len(sys.argv) < 2 or sys.argv[1] not in STAGES:
        print(__doc__)
        return 2
    stage = STAGES[sys.argv[1]]
    passthru = [a for a in sys.argv[2:] if not a.startswith("--timeout=")]
    timeout = 590.0
    for a in sys.argv[2:]:
        if a.startswith("--timeout="):
            timeout = float(a.split("=", 1)[1])
    r = run_godot(["--headless", "--path", str(ROOT), "--fixed-fps", "60", "--audio-driver", "Dummy", stage, "--"] + passthru, timeout_s=timeout)
    for line in r.stdout.splitlines():
        if line.startswith("R61B") or line.startswith("R46F FIGHT") or line.startswith("R46F SUMMARY") or "SCRIPT ERROR" in line:
            print(line)
    return 124 if r.timed_out else r.returncode


if __name__ == "__main__":
    sys.exit(main())
