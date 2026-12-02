#!/usr/bin/env python3
"""Run 49 F: lay lane A's den (branch r49a) over this worktree WITHOUT staging it, so the fight can be played in the den before the lead merges A.
  python tools/r49f/den_overlay.py on     copy the den's files from r49a into the working tree (never `git add` them; commit F's files by explicit path)
  python tools/r49f/den_overlay.py off    put them back (HEAD's version, or delete the file when HEAD has none); run it BEFORE `git merge main`
Only the files the fight needs: the arena, its json, the seams (snow_pass, snow_jump, arena46's R49 hunks), the JUMP TO list."""
from __future__ import annotations

import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FILES = ["data/test/jumps.json", "game/world/snow/snow_jump.gd", "game/world/snow/snow_pass.gd", "rooms/snow/boss46/arena46.gd",
         "rooms/snow/boss49/arena49.gd", "rooms/snow/boss49/arena49.gd.uid", "rooms/snow/boss49/arena49.json", "rooms/snow/boss49/arena49.tscn"]


def git(*a: str) -> subprocess.CompletedProcess:
    return subprocess.run(["git", "-C", str(ROOT), *a], capture_output=True)


def main() -> int:
    mode = sys.argv[1] if len(sys.argv) > 1 else ""
    for f in FILES:
        p = ROOT / f
        if mode == "on":
            r = git("show", f"r49a:{f}")
            if r.returncode != 0:
                print("skip (not on r49a):", f)
                continue
            p.parent.mkdir(parents=True, exist_ok=True)
            p.write_bytes(r.stdout)
            print("on  ", f)
        elif mode == "off":
            r = git("show", f"HEAD:{f}")
            if r.returncode == 0:
                p.write_bytes(r.stdout)
                print("off ", f, "(HEAD's)")
            elif p.exists():
                p.unlink()
                print("off ", f, "(deleted)")
        else:
            print(__doc__)
            return 64
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
