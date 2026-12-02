#!/usr/bin/env python3
"""Run 25 lane A: the Hall at the chain's arrival level, the screen bot at real damage, with and without the six BEGIN rewards.
  python tools/r25/a_hall_batch.py <seeds> [--rewards] [--level=9] [--out=proofs/r25/a/hall_rewards.json]
One arm per call (a shell call dies at 10 minutes): 3 seeds x 3 styles is about 9 runs."""
from __future__ import annotations

import json
import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
os.environ.setdefault("CALAMITY_GODOT_SLOT", r"Local\CalamityGodotR25A")
from godot_slot import run_godot  # noqa: E402


def main() -> int:
    n = int(sys.argv[1]) if len(sys.argv) > 1 else 3
    rewards = "--rewards" in sys.argv
    level = 9
    out = None
    for a in sys.argv[2:]:
        if a.startswith("--level="):
            level = int(a.split("=", 1)[1])
        elif a.startswith("--out="):
            out = ROOT / a.split("=", 1)[1]
    runs: list[dict] = []
    for st in ["parry", "mobile", "ranged"]:
        wins = 0
        secs: list[float] = []
        for s in range(1, n + 1):
            cmd = ["--headless", "--fixed-fps", "60", "--path", str(ROOT), "res://tools/r25/a_hall_run.tscn", "--", f"--style={st}", f"--seed={s}", f"--level={level}"] + (["--rewards"] if rewards else [])
            r = run_godot(cmd, timeout_s=280)
            d = None
            for line in r.stdout.splitlines():
                if line.startswith("A_HALL_REWARDS"):
                    print(line)
                if line.startswith("HUMAN_RESULT"):
                    d = json.loads(line.split(" ", 1)[1])
            if d is None:
                print(r.stdout[-1200:])
                continue
            d["style"] = st
            d["rewards"] = rewards
            runs.append(d)
            wins += d["result"] == "won"
            secs.append(d["seconds"])
            print(f"{st} seed {s}: {d['result']} {d['seconds']} s, hp {d['hero_hp']}/{d['hero_max_hp']}, hits {d['hits_taken']}, boss {d['boss_hp']}/{d['boss_max_hp']}", flush=True)
        if secs:
            print(f"== {st}: {wins}/{len(secs)} won, mean {sum(secs) / len(secs):.1f} s", flush=True)
    tw = sum(1 for d in runs if d["result"] == "won")
    print(f"== ALL ({'rewards' if rewards else 'none'}, lv {level}): {tw}/{len(runs)} won, mean {sum(d['seconds'] for d in runs) / max(1, len(runs)):.1f} s")
    if out is not None:
        out.parent.mkdir(parents=True, exist_ok=True)
        out.write_text(json.dumps(runs, indent=1))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
