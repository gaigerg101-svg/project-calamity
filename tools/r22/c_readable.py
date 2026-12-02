#!/usr/bin/env python3
"""Run 21 lane A (P1): the hero's readability probe in the 8 places (tools/r22/c_readable.gd), one windowed run through godot_slot
(5-min cap), numbers first. Prints one line per place and writes proofs/r21/a_readable/<label>.json.

  python tools/r21/a_readable.py --label=before [--stills] [--only=hall,fall] [--f2=row=value ...]

Lane B can use it for the opening: --only=sky_drift,sky_attack,sky_parry.
Score = (edge gap + body gap) / 2 in sRGB luminance (0..255); the bar is the Hall's Run 20 score.
"""
from __future__ import annotations

import json
import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from godot_slot import run_godot  # noqa: E402

GODOT = r"C:\Godot\Godot.exe"
OUT = ROOT / "proofs" / os.environ.get("CALAMITY_RUN_DIR", "r22") / "c" / "readable"  # follows the run (Run 23: proofs/r23/c/readable)


def main() -> int:
    args = [a for a in sys.argv[1:]]
    label = next((a.split("=", 1)[1] for a in args if a.startswith("--label=")), "now")
    OUT.mkdir(parents=True, exist_ok=True)
    out = OUT / f"{label}.json"
    user = [f"--out={out}"]
    if "--stills" in args:
        user.append(f"--stills={OUT / ('stills_' + label)}")
    user += [a for a in args if a.startswith("--f2=") or a.startswith("--only=")]
    cmd = ["--path", str(ROOT), "--resolution", "640x360", "--windowed", "--audio-driver", "Dummy",
           "res://tools/r22/c_readable.tscn", "--"] + user
    g = run_godot(cmd, exe=GODOT, timeout_s=290)
    print("rc", g.returncode)
    for ln in g.stdout.splitlines():
        if "R22C" in ln or "ERROR" in ln or "SCRIPT" in ln:
            print(ln[:220])
    if not out.exists():
        print("no result", out)
        return 1
    res = json.loads(out.read_text(encoding="utf-8"))
    bar = res.get("hall", {}).get("score")
    for k, v in res.items():
        print(f"{k:11s} score {v.get('score', -1):6} edge {v.get('edge', -1):6} body {v.get('body', -1):6} heroL {v.get('hero_l', -1):6} ringL {v.get('ring_l', -1):6} px {v.get('px', 0)}")
    print("hall bar (Run 20, Run 21 A's probe): 40.9")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
