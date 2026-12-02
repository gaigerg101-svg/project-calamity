#!/usr/bin/env python3
"""Run 64 W (P8, the gauntlet waves): K's fighting meter (tools/r38/e_wl_room.tscn: dodges, real damage, sword unless --weapon=, the shipped rows)
on one or more of the Wasteland's three sealed arenas (WORLD > R63 WASTELAND), as tools/r63w/gauntlet_fight.ps1 with the run-64 env. Silent, headless,
one Godot at a time through godot_slot.
  python tools/r64w/gauntlet_fight.py [picket] [lorry] [valve] [--weapon=ferrum|arcanum|sagitta]
Prints the meter's own lines (R63W arena close / open, R44E ROOM hits / deaths) per arena.
"""
from __future__ import annotations

import os
import re
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SPOTS = {"picket": (1900, 258, 1900, 2500), "lorry": (4230, 318, 4230, 4850), "valve": (14420, 318, 14420, 15100)}
os.environ.setdefault("CALAMITY_RUN_DIR", "r64")
os.environ.setdefault("CALAMITY_USER_TAG", "calamity-demo-3-r64w")
os.environ.setdefault("CALAMITY_GODOT_SLOT", r"Local\CalamityGodotR64W")


def main() -> int:
    ids = [a for a in sys.argv[1:] if not a.startswith("--")] or list(SPOTS)
    weapon = next((a.split("=", 1)[1] for a in sys.argv[1:] if a.startswith("--weapon=")), "ferrum")
    for gid in ids:
        x, y, xlo, xhi = SPOTS[gid]
        t0 = time.time()
        print("== %s %s weapon=%s" % (gid, time.strftime("%H:%M:%S"), weapon), flush=True)
        cmd = [sys.executable, str(ROOT / "tools" / "godot_slot.py"), "--timeout", "240", "--", "--headless", "--fixed-fps", "60", "--disable-vsync",
               "--audio-driver", "Dummy", "--path", str(ROOT), "res://tools/r38/e_wl_room.tscn", "--", "--scene=res://rooms/wasteland/place44.tscn",
               "--rooms=res://data/wasteland/rooms44.json", "--retry=1", "--runs=1", "--secs=200", "--x=%d" % x, "--y=%d" % y, "--xlo=%d" % xlo,
               "--xhi=%d" % xhi, "--weapon=%s" % weapon, "--f2.r63_combat=on", "--f2.r63_wasteland=on"]
        r = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace", cwd=str(ROOT))
        out = re.sub(r"\x1b\[[0-9;]*m", "", r.stdout + r.stderr)
        n = 0
        for ln in out.splitlines():
            if any(k in ln for k in ("R63K", "R44E ROOM ", "R39E ROOM ", "R63W", "SCRIPT ERROR", "TIMEOUT")) and n < 30:
                print("   ", ln.strip()[:700])
                n += 1
        print("   (%.0f s wall, exit %d)" % (time.time() - t0, r.returncode), flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
