#!/usr/bin/env python3
"""Run 16 lane A: many runs of the finale by the human-like bot (tools/bots/human_bot.gd), through lane A's Godot slot.
Prints one line per run, then per style: wins, mean length, and every move's hit rate (hits / starts).

  python tools/bots/human_runs.py 5                 5 seeds x 3 styles, first try (reaction 220-300 ms)
  python tools/bots/human_runs.py 5 --knows         the same when it knows the fight (about 80 ms sharper)
  python tools/bots/human_runs.py 3 --style=parry --max=240 --out=docs/reports/run16/human_b1.json
  python tools/bots/human_runs.py 5 --first-seed=6      seeds 6-10 (a second batch, to add to the first)

Keep one call under 10 minutes (a shell call dies there): about 12 runs.
"""
from __future__ import annotations

import json
import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
os.environ.setdefault("CALAMITY_GODOT_SLOT", r"Local\CalamityGodotR17A")
from godot_slot import run_godot  # noqa: E402


def run(style: str, seed: int, knows: bool, extra: list[str]) -> dict:
    cmd = ["--headless", "--fixed-fps", "60", "--path", str(ROOT), "res://tools/bots/human_run.tscn", "--", f"--style={style}", f"--seed={seed}"] + (["--knows"] if knows else []) + extra
    r = run_godot(cmd, timeout_s=280)
    for line in r.stdout.splitlines():
        if line.startswith("HUMAN_RESULT"):
            return json.loads(line.split(" ", 1)[1])
    print(r.stdout[-1500:])
    raise SystemExit(f"no result: {style} seed {seed}")


def main() -> int:
    n = int(sys.argv[1]) if len(sys.argv) > 1 else 3
    knows = "--knows" in sys.argv
    styles = ["parry", "mobile", "ranged"]
    out = None
    first = 1
    extra: list[str] = []
    for a in sys.argv[2:]:
        if a.startswith("--style="):
            styles = [a.split("=", 1)[1]]
        elif a.startswith("--out="):
            out = ROOT / a.split("=", 1)[1]
        elif a.startswith("--first-seed="):
            first = int(a.split("=", 1)[1])
        elif a != "--knows":
            extra.append(a)
    all_runs: list[dict] = []
    for st in styles:
        wins = 0
        secs: list[float] = []
        moves: dict[str, list[int]] = {}
        for s in range(first, first + n):
            d = run(st, s, knows, extra)
            all_runs.append(d)
            wins += d["result"] == "won"
            secs.append(d["seconds"])
            for m, v in d["moves"].items():
                moves.setdefault(m, [0, 0])
                moves[m][0] += v["starts"]
                moves[m][1] += v["hits"]
            print(f"{st} seed {s}: {d['result']} {d['seconds']} s, hp {d['hero_hp']}, hits {d['hits_taken']}, parries {d['parries']}, wrong {d['wrong_reads']}, panics {d['panics']}, boss {d['boss_hp']}")
        rates = ", ".join(f"{m} {h}/{s} ({(100 * h // max(1, s))}%)" for m, (s, h) in sorted(moves.items()))
        print(f"== {st}{' (knows)' if knows else ''}: {wins}/{n} won, mean {sum(secs) / len(secs):.1f} s | {rates}")
    if out is not None:
        out.parent.mkdir(parents=True, exist_ok=True)
        out.write_text(json.dumps(all_runs, indent=1))
        print(f"wrote {out.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
