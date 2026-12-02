#!/usr/bin/env python3
"""Run 14 lane B: the one capture command for the critic.

  python tools/r14/capture_b.py --out <dir> [--only laser,kit,trans]

Regenerates, on the current commit (the git hash is stamped on every sheet):
  <out>/laser_frames.png        frames -2..3 of the bow laser and the mage beam in the Pitch room, the sunset and the Chamber (frame 0 = the first frame)
  <out>/kit_<piece>.png         one 12 fps strip (every 5th tick, 2x) per camera kit piece
  <out>/trans_<n>.png           the 12 fps strip of each of the five finale transitions
  <out>/summary.txt             the laser pixel check, and every strip frame where the hero was out of the picture
Three windowed Godot runs through tools/godot_slot.py (about 3-4 minutes together), each with its own user:// (the slot's rule). Exit 1 when the laser check
fails or a Godot run fails.
"""
from __future__ import annotations

import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PY = sys.executable


def run(cmd: list[str]) -> subprocess.CompletedProcess:
    return subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, errors="replace")


def main() -> int:
    a = sys.argv[1:]
    out = Path(a[a.index("--out") + 1]).resolve() if "--out" in a else ROOT / "proofs" / "r14" / "b" / "critic"
    only = a[a.index("--only") + 1].split(",") if "--only" in a else ["laser", "kit", "trans"]
    out.mkdir(parents=True, exist_ok=True)
    h = run(["git", "rev-parse", "--short", "HEAD"]).stdout.strip()
    dirty = "+dirty" if run(["git", "status", "--porcelain", "--untracked-files=no"]).stdout.strip() else ""
    stamp = f"{h}{dirty}"
    frames = Path(tempfile.mkdtemp(prefix="r14b_frames_"))
    summary: list[str] = [f"capture_b on {stamp}"]
    bad = 0
    for shot in only:
        r = run([PY, "tools/godot_slot.py", "--timeout", "330", "--", "--path", ".", "--resolution", "640x360", "--windowed", "--audio-driver", "Dummy",
                 "res://tools/r14/b_shots.tscn", "--", f"--shot={shot}", f"--out={frames.as_posix()}"])
        lines = [l for l in r.stdout.splitlines() if l.startswith("[r14b]")]
        errs = sorted({l for l in r.stdout.splitlines() if "SCRIPT ERROR" in l or "Parse Error" in l})
        summary += [f"--- {shot} (exit {r.returncode})"] + lines + [f"ERR {e}" for e in errs[:12]]
        if r.returncode != 0:
            bad += 1
    if "laser" in only:
        dirs = [str(frames / f"laser_{room}_{w}") for room in ("pitch", "sunset", "chamber") for w in ("sagitta", "arcanum")]
        run([PY, "-I", "tools/r14/b_rows.py", str(out / "laser_frames.png"), "--title", f"{stamp}  laser frames -2..3 (frame 0 = the first frame of the shot)",
             "--first-label", "-2", "--max", "6"] + dirs)
        c = run([PY, "-I", "tools/r14/b_laser_check.py", str(frames)])
        summary += ["--- laser check (the scene away from the beam must not be darker on frame 0 than on frame -1)"] + c.stdout.splitlines()
        if c.returncode != 0:
            bad += 1
    for d in sorted(frames.iterdir()):
        if d.name.startswith("kit_"):
            run([PY, "-I", "tools/r14/b_sheet.py", str(d), str(out / f"{d.name}.png"), "--scale", "2", "--cols", "6", "--step", "5", "--title", f"{stamp}  {d.name}  (12 fps: every 5th tick, 2x)"])
        elif d.name.startswith("t") and d.name[1].isdigit():
            run([PY, "-I", "tools/r14/b_sheet.py", str(d), str(out / f"trans_{d.name}.png"), "--scale", "2", "--cols", "6", "--step", "5", "--title", f"{stamp}  transition {d.name}  (12 fps: every 5th tick, 2x)"])
    (out / "summary.txt").write_text("\n".join(summary) + "\n", encoding="utf-8")
    print("\n".join(l for l in summary if "HERO OUT" in l or "FAIL" in l or l.startswith("---") or "strip" in l or "ERR" in l))
    print("sheets in", out)
    shutil.rmtree(frames, ignore_errors=True)
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
