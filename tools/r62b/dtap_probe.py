#!/usr/bin/env python3
"""Run 62 B: the double-tap hop probe (tools/r62b/dtap_probe.tscn) through godot_slot, headless, fixed 60 fps, its own user://.
   python tools/r62b/dtap_probe.py --mode=air|ground --dtap=shipped|off [--gg=<abs copy folder>] [--n=20] [--seed=1] [--timeout=300]"""
from __future__ import annotations

import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
os.environ.setdefault("CALAMITY_RUN_DIR", "r62")
os.environ.setdefault("CALAMITY_USER_TAG", "calamity-demo-3-r62b-dtap")
os.environ.setdefault("CALAMITY_GODOT_SLOT", r"Local\CalamityGodotR62B")
from godot_slot import run_godot  # noqa: E402


def main() -> int:
    passthru = [a for a in sys.argv[1:] if not a.startswith("--timeout=")]
    timeout = 300.0
    for a in sys.argv[1:]:
        if a.startswith("--timeout="):
            timeout = float(a.split("=", 1)[1])
    r = run_godot(["--headless", "--path", str(ROOT), "--fixed-fps", "60", "--audio-driver", "Dummy", "res://tools/r62b/dtap_probe.tscn", "--"] + passthru, timeout_s=timeout)
    for line in r.stdout.splitlines():
        if line.startswith("R62B DTAP") or "SCRIPT ERROR" in line:
            print(line)
    return 124 if r.timed_out else r.returncode


if __name__ == "__main__":
    sys.exit(main())
