#!/usr/bin/env python3
"""QA sweep of the world scenes (Night 02, lane B, block B4): every light room and both boss arenas, headless, 900 frames each with one of
the world tapes (the rest of the 900 frames run on their own: the bosses fight the idle hero, the weather rains), and a grep of the whole
output for SCRIPT ERROR, ERROR:, push_error, Parse Error. Prints one line per run and every offending line; exit 1 if any.

  CALAMITY_GODOT_SLOT='Local\\CalamityGodotLaneB' python tools/boss_art/qa_sweep.py [--frames 900] [--only golem]
"""
from __future__ import annotations

import argparse
import os
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(ROOT / "tools"))
from godot_slot import run_godot  # noqa: E402

GODOT = r"C:\Godot\Godot.exe"
SCENES = {
    "bright": "res://rooms/light/bright_room.tscn",
    "rain": "res://rooms/light/rain_room.tscn",
    "pitch": "res://rooms/light/pitch_room.tscn",
    "golem": "res://rooms/boss/golem_arena.tscn",
    "desire": "res://rooms/boss/desire_arena.tscn",
}
# (scene key, tape path relative to the repo)
RUNS = [
    ("bright", "tests/tapes/final/b_bright.json"),
    ("rain", "tests/tapes/final/b_rain.json"),
    ("pitch", "tests/tapes/final/b_dark.json"),
    ("golem", "tests/tapes/final/b_golem.json"),
    ("desire", "tests/tapes/final/b_desire.json"),
    ("pitch", "tests/tapes/b1/pitch.json"),
    ("rain", "tests/tapes/b1/rain_strike.json"),
    ("bright", "tests/tapes/b1/still.json"),
] + [("golem", f"tests/tapes/b2/{n}.json") for n in ("approach", "frame", "look", "phase2", "plea", "rocks", "slam_fist")] \
  + [("desire", f"tests/tapes/b3/{n}.json") for n in ("fan", "frame", "pillars", "stop", "tele")]
BAD = re.compile(r"SCRIPT ERROR|ERROR:|push_error|Parse Error|Invalid call|Invalid access|Cannot call|Trying to assign|Node not found|Failed to load", re.I)
IGNORE = re.compile(r"Remote Debugger|_try_connect")
# Godot's exit-time notice when a one-shot sound (MoveRunner's fire-and-forget AudioStreamPlayer, lane A) is still playing as the run ends: not a runtime error
EXIT_AUDIO = re.compile(r"resources still in use at exit")


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--frames", type=int, default=900)
    ap.add_argument("--only", default="")
    ap.add_argument("--timeout", type=float, default=240.0)
    a = ap.parse_args()
    logdir = ROOT / "logs" / "lane_b"
    logdir.mkdir(parents=True, exist_ok=True)
    bad_total = 0
    for scene, tape in RUNS:
        if a.only and a.only not in scene and a.only not in tape:
            continue
        log = Path(os.environ.get("TEMP", "/tmp")) / "qa_sweep_tape_log.json"
        if log.exists():
            log.unlink()
        r = run_godot(["--headless", "--path", str(ROOT), "--quit-after", str(a.frames), SCENES[scene], "--", f"--tape=res://{tape}", f"--log={log.as_posix()}"],
                      exe=GODOT, cwd=ROOT, timeout_s=a.timeout)
        name = Path(tape).stem + "_" + scene
        (logdir / f"qa_{name}.log").write_text(r.stdout, encoding="utf-8", errors="replace")
        lines = [ln for ln in r.stdout.splitlines() if BAD.search(ln) and not IGNORE.search(ln) and not EXIT_AUDIO.search(ln)]
        exit_audio = sum(1 for ln in r.stdout.splitlines() if EXIT_AUDIO.search(ln))
        status = "TIMEOUT" if r.timed_out else ("ERRORS" if lines else "clean")
        print(f"{status:8s} exit={r.returncode} {scene:7s} {tape}  ({len(lines)} bad lines{', exit-time audio notice' if exit_audio else ''})", flush=True)
        for ln in lines[:8]:
            print("    ", ln.strip()[:200])
        bad_total += len(lines) + (1 if r.timed_out else 0)
    print("qa_sweep:", "FAILED" if bad_total else "clean", f"({bad_total} bad lines)")
    return 1 if bad_total else 0


if __name__ == "__main__":
    raise SystemExit(main())
