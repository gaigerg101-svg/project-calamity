#!/usr/bin/env python3
"""Run 13 lane A: the finale's bot checks (docs/design/FINALE.md section 13), through the one Godot slot. Prints one line per run and the checks.
  python tools/fight_bot/finale_runs.py full 3        chamber to the ending in one go, no god mode, seeds 1..3
  python tools/fight_bot/finale_runs.py phases 3      each phase from its checkpoint, god mode, seeds 1..3
  python tools/fight_bot/finale_runs.py wrong         check 1 (no parry) and check 2 (standing still)
  python tools/fight_bot/finale_runs.py gear 3        check 6: no gear against all gear
"""
from __future__ import annotations

import json
import statistics
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from godot_slot import run_godot  # noqa: E402

ALL_GEAR = "seraph_wings,ember_greaves,gale_quill"
KEYS = ("timed_out", "died", "died_at_s", "end", "to_end_s", "hits_taken", "hero_hp", "stage_s", "verbs", "fall_melee_hits", "fall_ranged_hits", "reflects", "clashes", "on_her_hooks", "debris_hooks",
        "parries_landed", "shield_breaks", "boss_hp_end", "hero_y_max", "dashes", "jumps", "pits", "pit_log", "hurt_by", "shard_parry_presses",
        "starts", "streak_heals", "parry_opens")


def run(args: list[str], max_s: int = 500) -> dict:
    cmd = ["--headless", "--fixed-fps", "60", "--path", str(ROOT), "res://tools/fight_bot/fight_run.tscn", "--", "--boss=finale", f"--max={max_s}"] + args
    r = run_godot(cmd, timeout_s=280)
    for line in r.stdout.splitlines():
        if line.startswith("FIGHT_RESULT"):
            return json.loads(line.split(" ", 1)[1])
    print(r.stdout[-1500:])
    raise SystemExit("no result: " + " ".join(args))


def show(tag: str, d: dict) -> None:
    print(tag, {k: d.get(k) for k in KEYS})


def main() -> int:
    mode = sys.argv[1]
    n = int(sys.argv[2]) if len(sys.argv) > 2 else 1
    if mode == "full":
        for s in range(1, n + 1):
            show(f"FULL seed {s}", run([f"--seed={s}", "--from=1", "--to=3", "--choice=" + ("kill" if s % 2 else "spare")], 900))
    elif mode == "phases":
        for p in (1, 2, 3):
            lens = []
            for s in range(1, n + 1):
                d = run([f"--seed={s}", f"--from={p}", f"--to={p}", "--god"])
                show(f"PHASE {p} seed {s}", d)
                lens.append(d["to_end_s"])
            print(f"PHASE {p} length: mean {statistics.mean(lens):.1f} s, {min(lens):.1f}-{max(lens):.1f}")
    elif mode == "chamber":  # Run 15 A: the wide Chamber alone, at GG's 5 HP (no god mode), seeds 1..n
        for s in range(1, n + 1):
            show(f"CHAMBER seed {s}", run([f"--seed={s}", "--from=1", "--to=1"], 300))
    elif mode == "styles":  # Run 15 A: the Chamber with each style, seed n
        for st in ("parry", "mobile", "ranged"):
            show(f"CHAMBER {st} seed {n}", run([f"--seed={n}", "--from=1", "--to=1", f"--style={st}"], 300))
    elif mode == "full_styles":  # Run 15 A: end to end, one run per style (seed n), GG's 5 HP
        for st in ("parry", "mobile", "ranged"):
            show(f"FULL {st} seed {n}", run([f"--seed={n}", "--from=1", "--to=3", f"--style={st}", "--choice=kill"], 900))
    elif mode in ("parry", "mobile", "ranged"):  # Run 15 A: one end-to-end run of that style, seed n (one Godot run, fits a 10-minute shell)
        show(f"FULL {mode} seed {n}", run([f"--seed={n}", "--from=1", "--to=3", f"--style={mode}", "--choice=kill"], 900))
    elif mode == "wrong":
        show("NO PARRY (chamber, 120 s)", run(["--seed=2", "--from=1", "--to=1", "--god", "--no_parry"], 120))
        show("STANDING (ledge, 60 s)", run(["--seed=2", "--from=2", "--to=2", "--god", "--stand"], 60))
    elif mode == "shards":
        for s in range(1, n + 1):
            show(f"SHARDS seed {s}", run([f"--seed={s}", "--from=3", "--to=3", "--god", "--parry_shards"]))
    elif mode == "gear":
        base, full = [], []
        for s in range(1, n + 1):
            a = run([f"--seed={s}", "--from=3", "--to=3", "--god"])
            b = run([f"--seed={s}", "--from=3", "--to=3", "--god", "--gear=" + ALL_GEAR])
            base.append(a["to_end_s"])
            full.append(b["to_end_s"])
            print(f"GEAR seed {s}: none {a['to_end_s']:.1f} s, all {b['to_end_s']:.1f} s")
        m0, m1 = statistics.mean(base), statistics.mean(full)
        print(f"GEAR means: none {m0:.1f} s, all {m1:.1f} s, difference {abs(m1 - m0) / m0 * 100:.1f}%")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
