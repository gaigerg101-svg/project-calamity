#!/usr/bin/env python3
"""Run 16 lane E: the fall's numbers (GG's addendum section 7), by the human-like bot, through lane E's Godot slot.
Each run is one Fall from its checkpoint (tools/r16e/fall_run.tscn). Prints one line per run, then per style:
wins, mean length, hits by move and by source, off-screen hits and deaths (must be 0), tells under 0.4 s (must be 0),
time with no foothold or hook ring in reach, the fewest safe lanes, footholds that appeared on him (must be 0).

  python tools/r16e/fall_numbers.py 3                       3 seeds x 3 styles, first try, GG's 5 HP
  python tools/r16e/fall_numbers.py 3 --knows               the same when it knows the fight
  python tools/r16e/fall_numbers.py 2 --style=mobile --nodive --out=docs/reports/run16/fall_numbers_e1.json
  python tools/r16e/fall_numbers.py 2 --god                 full-length falls (he cannot die): the fairness counters over a whole fall

Keep one call under 10 minutes (a shell call dies there): about 9 runs.
"""
from __future__ import annotations

import json
import os
import statistics
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
os.environ.setdefault("CALAMITY_GODOT_SLOT", r"Local\CalamityGodotR16E")
from godot_slot import run_godot  # noqa: E402


def run(style: str, seed: int, extra: list[str]) -> dict:
    cmd = ["--headless", "--fixed-fps", "60", "--path", str(ROOT), "res://tools/r16e/fall_run.tscn", "--", f"--style={style}", f"--seed={seed}"] + extra
    r = run_godot(cmd, timeout_s=280)
    for line in r.stdout.splitlines():
        if line.startswith("FALL_RESULT"):
            return json.loads(line.split(" ", 1)[1])
    print(r.stdout[-1500:])
    raise SystemExit(f"no result: {style} seed {seed}")


def main() -> int:
    n = int(sys.argv[1]) if len(sys.argv) > 1 else 2
    styles = ["parry", "mobile", "ranged"]
    out = None
    extra: list[str] = []
    for a in sys.argv[2:]:
        if a.startswith("--style="):
            styles = [a.split("=", 1)[1]]
        elif a.startswith("--out="):
            out = ROOT / a.split("=", 1)[1]
        else:
            extra.append(a)
    runs: list[dict] = []
    summary: dict[str, dict] = {}
    for st in styles:
        mine: list[dict] = []
        for s in range(1, n + 1):
            d = run(st, s, extra)
            p = d["probe"]
            mine.append(d)
            print(f"{st:6s} seed {s}: {d['result']:7s} {p['fall_s']:6.1f} s  boss {d['boss_hp'][0]}/{d['boss_hp'][1]}  hits {p['hits']} {p['hits_by_move']}  "
                  f"off-screen hits {p['offscreen_hits']} deaths {p['offscreen_deaths']}  short tells {len(p['tell_fails'])}  no reach {p['no_reach_s']} s (longest {p['no_reach_longest_s']})  "
                  f"lanes min {p['lanes_min']}  on-hero spawns {p['spawn_on_hero']}  feet y {p['feet_screen_y']}", flush=True)
        runs += mine
        moves: dict[str, list[int]] = {}
        src: dict[str, int] = {}
        for d in mine:
            for m, v in d["moves"].items():
                moves.setdefault(m, [0, 0])
                moves[m][0] += v["starts"]
                moves[m][1] += v["hits"]
            for k, v in d["probe"]["hits_by_source"].items():
                src[k] = src.get(k, 0) + v
        won = [d for d in mine if d["result"] == "won"]
        summary[st] = {
            "runs": len(mine), "wins": len(won), "win_rate": round(len(won) / max(1, len(mine)), 2),
            "fall_s_won_mean": round(statistics.mean([d["probe"]["fall_s"] for d in won]), 1) if won else None,
            "hits_mean": round(statistics.mean([d["probe"]["hits"] for d in mine]), 1),
            "move_hit_rate": {m: [v[1], v[0], round(v[1] / max(1, v[0]), 2)] for m, v in sorted(moves.items())},
            "hits_by_source": src,
            "offscreen_hits": sum(d["probe"]["offscreen_hits"] for d in mine),
            "offscreen_deaths": sum(d["probe"]["offscreen_deaths"] for d in mine),
            "short_tells": sum(len(d["probe"]["tell_fails"]) for d in mine),
            "no_reach_share_mean": round(statistics.mean([d["probe"]["no_reach_share"] for d in mine]), 3),
            "no_reach_longest_s": max(d["probe"]["no_reach_longest_s"] for d in mine),
            "lanes_min": min(d["probe"]["lanes_min"] for d in mine),
            "no_lane_ticks": sum(d["probe"]["no_lane_ticks"] for d in mine),
            "spawn_on_hero": sum(d["probe"]["spawn_on_hero"] for d in mine),
            "feet_screen_y_mean": round(statistics.mean([d["probe"]["feet_screen_y"] for d in mine]), 1),
        }
        print(f"== {st}: {json.dumps(summary[st])}", flush=True)
    if out is not None:
        out.parent.mkdir(parents=True, exist_ok=True)
        out.write_text(json.dumps({"args": sys.argv[1:], "summary": summary, "runs": runs}, indent=1), encoding="utf-8")
        print("wrote", out)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
