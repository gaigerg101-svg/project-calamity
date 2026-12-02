#!/usr/bin/env python3
"""Run 59 Y, N15: film Seren's clips in game per tick (tools/r59y/seren_film.gd). python tools/r59y/seren_film.py [--out=proofs/r59/y/seren_film]"""
import os, subprocess, sys
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
os.environ.setdefault("CALAMITY_RUN_DIR", "r59")
os.environ.setdefault("CALAMITY_USER_TAG", ROOT.name)
os.environ.setdefault("CALAMITY_GODOT_SLOT", r"Local\CalamityGodotR59Y")
out = "proofs/r59/y/seren_film"
for a in sys.argv[1:]:
    if a.startswith("--out="):
        out = a.split("=", 1)[1]
outp = (ROOT / out).resolve(); outp.mkdir(parents=True, exist_ok=True)
cmd = [sys.executable, str(ROOT / "tools/godot_slot.py"), "--timeout", "240", "--", "--fixed-fps", "60", "--path", str(ROOT), "res://tools/r59y/seren_film.tscn", "--", f"--out={outp.as_posix()}"]
r = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace")
(outp / "film.log").write_text(r.stdout + r.stderr, encoding="utf-8")
for l in (r.stdout + r.stderr).splitlines():
    if l.startswith("R59Y_FILM") or "SCRIPT ERROR" in l:
        print(l)
print("exit", r.returncode)
