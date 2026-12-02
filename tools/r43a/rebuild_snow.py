#!/usr/bin/env python3
"""Run 43 A: rebuild the Snow's play pictures that lane A owns, in the one order that reproduces Run 42 byte for byte when SNOW_R43_VARY=0 and the rock pass is skipped:
  trail:  snow_play trail
  ridge:  snow_play ridge -> ridge_rock -> s4_props -> [orig_ridge refreshed] -> rock2 ridge
  mountain: rock2 mountain (its strata pictures are the originals in art/wip/r43a/orig_mountain)
  python tools/r43a/rebuild_snow.py [--no-rock] [--only=trail|ridge|mountain]"""
import os
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PY = sys.executable


def run(args, env_extra=None):
    env = dict(os.environ)
    env.update(env_extra or {})
    r = subprocess.run([PY] + args, cwd=ROOT, env=env, capture_output=True, text=True)
    print((r.stdout.strip().splitlines() or [""])[-1][:160])
    if r.returncode != 0:
        print(r.stderr[-800:])
        sys.exit(r.returncode)


def main() -> int:
    only = next((a[7:] for a in sys.argv[1:] if a.startswith("--only=")), "")
    rock = "--no-rock" not in sys.argv
    if only in ("", "trail"):
        run(["tools/r37a/snow_play.py", "trail"], {"SNOW_DATA_NAME": "trail_r38"})
    if only in ("", "ridge"):
        run(["tools/r37a/snow_play.py", "ridge"], {"SNOW_DATA_NAME": "ridge_r38"})
        run(["tools/r41a/ridge_rock.py"])
        run(["tools/r40b/s4_props.py"])
        orig = ROOT / "art" / "wip" / "r43a" / "orig_ridge"
        if orig.exists():
            shutil.rmtree(orig)
        if rock:
            run(["tools/r43a/rock2.py", "ridge", "--vein_gap=520", "--mean=3.5"])
    if only in ("", "mountain") and rock:
        run(["tools/r43a/rock2.py", "mountain", "--vein_gap=480", "--mean=3.5"])
    return 0


if __name__ == "__main__":
    sys.exit(main())
