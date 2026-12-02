#!/usr/bin/env python3
"""Run 58 F: the story's places as a player who presses through every line meets them (tools/r58f/walk_talk.gd: the walk with TalkSpeed AUTO).

  python tools/r58f/walk_talk.py [--stop_at=story:training] [--timeout=400]   -> proofs/r58/f/walk_talk/walk_log.json; prints each place's seconds
"""
from __future__ import annotations

import json
import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
os.environ.setdefault("CALAMITY_RUN_DIR", "r58")
os.environ.setdefault("CALAMITY_USER_TAG", "calamity-demo-3-r58f")
os.environ.setdefault("CALAMITY_GODOT_SLOT", r"Local\CalamityGodotR58F")
from godot_slot import run_godot  # noqa: E402


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    out = ROOT / "proofs" / "r58" / "f" / "walk_talk"
    out.mkdir(parents=True, exist_ok=True)
    cmd = ["--path", str(ROOT), "--resolution", "640x360", "--windowed", "--audio-driver", "Dummy", "--fixed-fps", "60", "res://tools/r58f/walk_talk.tscn", "--",
           f"--out={out}", "--choice=killed", "--max=480", "--start=title", "--dmg=10", "--nocap", "--lean", "--class=sword", f"--stop_at={args.get('stop_at', 'story:training')}"]
    r = run_godot(cmd, timeout_s=int(args.get("timeout", "400")))
    print([ln for ln in r.stdout.splitlines() if ln.startswith("WALK_RESULT") or "SCRIPT ERROR" in ln][:5])
    j = json.loads((out / "walk_log.json").read_text(encoding="utf-8"))
    ent = [(e["t"], e["what"][6:]) for e in j["timeline"] if str(e["what"]).startswith("enter ")]
    for (t0, c), (t1, _) in zip(ent, ent[1:]):
        print(f"{c}: {t1 - t0:.1f} s")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
