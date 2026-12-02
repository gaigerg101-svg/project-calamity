#!/usr/bin/env python3
"""Run 55 lane D (the lead, 02:15): the room balance at REAL damage, the shipped defaults (R55 ATTACK SETS + ENEMY ANIM + NEW ENEMIES ON) beside all three OFF,
the same bot both sides (tools/r38/e_room.tscn for the Snow, tools/r38/e_wl_room.tscn for place44; person style, warm, 3 runs).
  python tools/r55d/balance_rooms.py <room> [<room> ...]      rooms: s1 s2 s3 s5 s6 w1 w2 w3 w4
Writes proofs/r55/d/bal/<room>_<on|off>.txt and prints one line per side: "<room> <side> mean=<x> hits=[..] hurt_by={..}".
"""
import os
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
os.environ.setdefault("CALAMITY_RUN_DIR", "r55")
os.environ.setdefault("CALAMITY_USER_TAG", "calamity-demo-3-r55d")
os.environ.setdefault("CALAMITY_GODOT_SLOT", r"Local\CalamityGodotR55D")
ROOMS = {
    "s1": ["res://tools/r38/e_room.tscn", "--scene=trail", "--sub=s1", "--x=200", "--y=320"],
    "s2": ["res://tools/r38/e_room.tscn", "--scene=trail", "--sub=s2", "--x=5840", "--y=-40"],
    "s3": ["res://tools/r38/e_room.tscn", "--scene=falls", "--sub=s3", "--x=200", "--y=320"],
    "s5": ["res://tools/r38/e_room.tscn", "--scene=ridge", "--sub=s5", "--x=1300", "--y=320"],
    "s6": ["res://tools/r38/e_room.tscn", "--scene=mountain", "--sub=s6", "--x=200", "--y=-760"],
    "w1": ["res://tools/r38/e_wl_room.tscn", "--scene=w44", "--sub=w1", "--x=96", "--y=320", "--retry=1"],
    "w2": ["res://tools/r38/e_wl_room.tscn", "--scene=w44", "--sub=w2", "--x=3290", "--y=320", "--retry=1"],
    "w3": ["res://tools/r38/e_wl_room.tscn", "--scene=w44", "--sub=w3", "--x=7940", "--y=320", "--retry=1"],
    "w4": ["res://tools/r38/e_wl_room.tscn", "--scene=w44", "--sub=w4", "--x=15170", "--y=320", "--retry=1"],
}
SIDES = {"on": ["--f2.r55_attack_sets=true", "--f2.r55_enemy_anim=true", "--f2.r55_new_enemies=true"],  # true / false: tools/r38/e_room.gd reads only "true" (an "on" was OFF)
         "off": ["--f2.r55_attack_sets=false", "--f2.r55_enemy_anim=false", "--f2.r55_new_enemies=false"]}


def main() -> int:
    runs = int(os.environ.get("R55D_RUNS", "3"))
    for room in sys.argv[1:]:
        spec = ROOMS[room]
        sides = [x for x in os.environ.get("R55D_SIDES", "off,on").split(",") if x]
        for side in sides:
            out = ROOT / "proofs" / "r55" / "d" / "bal" / f"{room}_{side}.txt"
            cmd = [sys.executable, str(ROOT / "tools" / "godot_slot.py"), "--timeout", "560", "--", "--headless", "--fixed-fps", "60", "--path", str(ROOT), spec[0], "--"] + spec[1:] + \
                [f"--runs={runs}", "--secs=180", "--warm=1"] + SIDES[side]
            r = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, timeout=600)
            out.write_text(r.stdout + r.stderr, encoding="utf-8")
            m = [ln for ln in r.stdout.splitlines() if ln.startswith("R39E ROOMS") or ln.startswith("R44E ROOMS")]
            line = m[-1] if m else "no result"
            mean = re.search(r"mean_hits=([0-9.]+)", line)
            hits = re.search(r"hits=(\[[^\]]*\])", line)
            hb = re.search(r"hurt_by=(\{.*\})", line)
            print(f"{room} {side} mean={mean.group(1) if mean else '?'} hits={hits.group(1) if hits else '?'} hurt_by={hb.group(1) if hb else '-'}", flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
