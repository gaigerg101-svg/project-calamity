#!/usr/bin/env python3
"""Run 61 lane B, N11: ONE command for the probe (tools/r61b/n11_probe.tscn) through godot_slot, headless, fixed 60 fps, its own user://.
   python tools/r61b/n11_probe.py --class=sword|magic|bow [--mode=rooms|jumps] [--n=200] [--beat=snow_s1] [--seed=1] [--fix=0|1] [--timeout=590]
Prints the probe's R61B N11 lines (MISS / BARE / SUM). Exit 0 = no miss and no bare-hands attack with mana enough."""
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
    timeout = 590.0
    for a in sys.argv[1:]:
        if a.startswith("--timeout="):
            timeout = float(a.split("=", 1)[1])
    args = ["--headless", "--path", str(ROOT), "--fixed-fps", "60", "--audio-driver", "Dummy", "res://tools/r61b/n11_probe.tscn", "--"] + passthru
    r = run_godot(args, timeout_s=timeout)
    keep = ("R61B N11", "SCRIPT ERROR", "ERROR:", "at: ")
    for line in r.stdout.splitlines():
        if line.startswith(keep) or "SCRIPT ERROR" in line:
            print(line)
    if r.timed_out:
        print("R61B N11 GODOT TIMEOUT")
        return 124
    return r.returncode


if __name__ == "__main__":
    sys.exit(main())
