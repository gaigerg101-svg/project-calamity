#!/usr/bin/env python3
"""Run 61 lane B, N24: the hop probe (tools/r61b/hop_probe.tscn) through godot_slot, headless, fixed 60 fps, its own user://.
   python tools/r61b/hop_probe.py [--preset=crisp|momentum|classic] [--feel=0|1] [--n=20] [--seed=1] [--timeout=300]"""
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


def main() -> int:
    passthru = [a for a in sys.argv[1:] if not a.startswith("--timeout=")]
    timeout = 300.0
    for a in sys.argv[1:]:
        if a.startswith("--timeout="):
            timeout = float(a.split("=", 1)[1])
    r = run_godot(["--headless", "--path", str(ROOT), "--fixed-fps", "60", "--audio-driver", "Dummy", "res://tools/r61b/hop_probe.tscn", "--"] + passthru, timeout_s=timeout)
    for line in r.stdout.splitlines():
        if line.startswith("R61B HOP") or "SCRIPT ERROR" in line:
            print(line)
    return 124 if r.timed_out else r.returncode


if __name__ == "__main__":
    sys.exit(main())
