#!/usr/bin/env python3
"""Run 58 T: the tutorial's four checks, one command each (docs/goal58/TUTORIAL_DESIGN.md v3 section 5).

  python tools/r58t/check.py a [--rooms=0-13] [--bots=rt,tap,mash,ma] [--secs=40] [--break=N] [--timeout=590]
        every lazy bot at every room's entry for --secs; GREEN when no bot that must be stopped opened a gate (exit 0), RED (exit 1)
  python tools/r58t/check.py b [--class=sword]   the novice bot, first frame to the last gate (timeline, restarts, HP at the exit)
  python tools/r58t/check.py c [--from=0 --to=5] [--window=1]   the skilled bot (--window=1: watch it play in a window at real speed)
  python tools/r58t/check.py d                    one still per lesson at tick 30 for the blind readers

Godot only through tools/godot_slot.py (its own user://; GG's saves untouched), headless, --fixed-fps 60 (as fast as the machine runs).
The env defaults to lane T's slot (CALAMITY_RUN_DIR=r58, CALAMITY_USER_TAG=calamity-demo-3-r58t, CALAMITY_GODOT_SLOT=Local\\CalamityGodotR58T).
Output: proofs/r58/t/check_<x>.json and the printed lines.
"""
from __future__ import annotations

import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
os.environ.setdefault("CALAMITY_RUN_DIR", "r58")
os.environ.setdefault("CALAMITY_USER_TAG", ROOT.name)
os.environ.setdefault("CALAMITY_GODOT_SLOT", r"Local\CalamityGodotR58T")
SCENES = {"a": "res://tools/r58t/check_a.tscn", "b": "res://tools/r58t/check_b.tscn", "c": "res://tools/r58t/check_b.tscn", "d": "res://tools/r58t/check_d.tscn"}


def main() -> int:
    if len(sys.argv) < 2 or sys.argv[1] not in SCENES:
        print(__doc__)
        return 2
    which = sys.argv[1]
    rest = [a for a in sys.argv[2:] if not a.startswith("--timeout=")]
    timeout = 590
    for a in sys.argv[2:]:
        if a.startswith("--timeout="):
            timeout = int(a.split("=", 1)[1])
    out_dir = ROOT / "proofs" / "r58" / "t"
    out_dir.mkdir(parents=True, exist_ok=True)
    out = out_dir / f"check_{which}.json"
    user = [f"--out={out.as_posix()}"] + rest
    if which == "c":
        user.append("--skilled=1")
    window = "--window=1" in rest or which == "d"  # d renders stills: a real window
    user = [u for u in user if u != "--window=1"]
    head = [] if window else ["--headless", "--fixed-fps", "60"]  # --window=1: a real window at real speed (to watch it play)
    cmd = [sys.executable, str(ROOT / "tools" / "godot_slot.py"), "--timeout", str(timeout), "--"] + head + ["--path", str(ROOT), SCENES[which], "--"] + user
    r = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace")
    log = out_dir / f"check_{which}.log"
    log.write_text(r.stdout + r.stderr, encoding="utf-8")
    for line in (r.stdout + r.stderr).splitlines():
        if line.startswith(("ROOM ", "CHECK_", "R58T ", "SCRIPT ERROR", "TRACE")) or "SCRIPT ERROR" in line:
            print(line)
    print(f"log: {log}")
    return r.returncode


if __name__ == "__main__":
    sys.exit(main())
