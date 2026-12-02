#!/usr/bin/env python3
"""Run 16 lane A: strips of REAL play (the human bot, no god mode), for the critic.

It runs one human-bot run in a window with Godot's movie writer (lossless PNG frames, 640x360, no video kept), with the run's per-tick log,
then cuts 12 fps strips with tools/bots/move_strip.py:
  <out>_dodge_12fps_1x.png   the first stretch of `--stretch` ticks in which two or more moves started and he was not hit
  <out>_<move>_12fps_1x.png  for each id in --moves (e.g. starve,last_gift): from that move's first start to the end of its run

  python tools/bots/play_strip.py --style=parry --seed=1 --knows --max=75 --out=proofs/r16/a/play_parry --moves=starve,last_gift --stamp=abc1234
"""
from __future__ import annotations

import argparse
import json
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
os.environ.setdefault("CALAMITY_GODOT_SLOT", r"Local\CalamityGodotR16A")
from godot_slot import run_godot  # noqa: E402


def strip(frames: Path, log: Path, a: int, b: int, out: str, stamp: str, step: int = 5) -> None:
    cmd = [sys.executable, str(ROOT / "tools/bots/move_strip.py"), "--frames", str(frames), "--log", str(log), "--from", str(a), "--to", str(b),
           "--tick0", str(a), "--follow", "--crop", "0,120,420,200", "--cols", "6", "--step", str(step), "--out", out, "--stamp", stamp]
    r = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True)
    print(r.stdout.strip().splitlines()[0] if r.stdout.strip() else r.stderr[-300:])


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--style", default="parry")
    ap.add_argument("--seed", type=int, default=1)
    ap.add_argument("--knows", action="store_true")
    ap.add_argument("--max", type=int, default=60)
    ap.add_argument("--out", required=True)
    ap.add_argument("--moves", default="")
    ap.add_argument("--stretch", type=int, default=200)
    ap.add_argument("--stamp", default="")
    ap.add_argument("--extra", default="")
    a = ap.parse_args()
    tmp = Path(tempfile.mkdtemp(prefix="play_"))
    log = tmp / "log.json"
    args = ["--path", str(ROOT), "--write-movie", str(tmp / "f.png"), "--fixed-fps", "60", "--resolution", "640x360", "--windowed", "--audio-driver", "Dummy",
            "res://tools/bots/human_run.tscn", "--", f"--style={a.style}", f"--seed={a.seed}", f"--max={a.max}", f"--log={log.as_posix()}"]
    if a.knows:
        args.append("--knows")
    if a.extra:
        args += a.extra.split()
    g = run_godot(args, timeout_s=420)
    for line in g.stdout.splitlines():
        if line.startswith("HUMAN_RESULT"):
            d = json.loads(line.split(" ", 1)[1])
            print(f"{a.style} seed {a.seed}: {d['result']} {d['seconds']} s, hits {d['hits_taken']}, parries {d['parries']}")
    if not log.exists():
        print(g.stdout[-1200:])
        raise SystemExit("no log")
    rows = json.load(open(log))["rows"]
    out = a.out
    # the dodge stretch: two or more move starts, no hit
    starts = [i for i in range(1, len(rows)) if rows[i]["Desire"]["move"] not in ("", "veil", "turn", "evade_hop", "stage_break") and rows[i]["Desire"]["move"] != rows[i - 1]["Desire"]["move"]]
    best = None
    for s in starts:
        e = min(len(rows) - 1, s + a.stretch)
        if rows[e]["Hero"]["hits"] == rows[s]["Hero"]["hits"] and sum(1 for x in starts if s <= x < e) >= 2:
            best = (s, e)
            break
    if best:
        strip(tmp, log, max(0, best[0] - 10), best[1], out + "_dodge", a.stamp)
        moves = sorted({rows[i]["Desire"]["move"] for i in range(best[0], best[1])} - {""})
        print("  dodge stretch: frames", best, "moves", moves, "answers", sorted({rows[i]["Hero"]["answer"] for i in range(best[0], best[1])} - {""}))
    else:
        print("  no clean stretch found")
    for m in [x for x in a.moves.split(",") if x]:
        idx = [i for i, r in enumerate(rows) if r["Desire"]["move"].startswith(m)]
        if not idx:
            print(f"  {m}: never started in this run")
            continue
        s, e = idx[0], idx[-1]
        hit = rows[e]["Hero"]["hits"] - rows[s]["Hero"]["hits"]
        strip(tmp, log, max(0, s - 10), min(len(rows) - 1, e + 20), f"{out}_{m}", a.stamp, 6 if e - s > 300 else 5)
        print(f"  {m}: frames {s}-{e}, hits taken in it {hit}")
    shutil.rmtree(tmp, ignore_errors=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
