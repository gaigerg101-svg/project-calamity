#!/usr/bin/env python3
"""Run 59 lane Y: three sRGB stills per tutorial room (ticks 30 / 90 / 150) + the band-only still + piece rects (tools/r59y/shots.gd).

  python tools/r59y/shots.py --row=1 --out=proofs/r59/y/after [--rooms=0,4] [--timeout=280]

Windowed (it renders), through tools/godot_slot.py (its own user://: GG's saves untouched). Prints the R59Y lines and the SCRIPT ERROR count.
"""
import os, subprocess, sys
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
os.environ.setdefault("CALAMITY_RUN_DIR", "r59")
os.environ.setdefault("CALAMITY_USER_TAG", ROOT.name)
os.environ.setdefault("CALAMITY_GODOT_SLOT", r"Local\CalamityGodotR59Y")
args = sys.argv[1:]
timeout = 280
out = "proofs/r59/y/shots"
user = []
for a in args:
    if a.startswith("--timeout="):
        timeout = int(a.split("=", 1)[1])
    elif a.startswith("--out="):
        out = a.split("=", 1)[1]
    else:
        user.append(a)
outp = (ROOT / out).resolve()
outp.mkdir(parents=True, exist_ok=True)
cmd = [sys.executable, str(ROOT / "tools/godot_slot.py"), "--timeout", str(timeout), "--", "--path", str(ROOT), "res://tools/r59y/shots.tscn", "--", f"--out={outp.as_posix()}"] + user
r = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace")
log = outp / "shots.log"
log.write_text(r.stdout + r.stderr, encoding="utf-8")
errs = sum(1 for l in (r.stdout + r.stderr).splitlines() if "SCRIPT ERROR" in l)
for l in (r.stdout + r.stderr).splitlines():
    if l.startswith("R59Y_SHOTS") or "SCRIPT ERROR" in l:
        print(l)
print(f"script errors: {errs}  log: {log}  exit {r.returncode}")
sys.exit(r.returncode)
