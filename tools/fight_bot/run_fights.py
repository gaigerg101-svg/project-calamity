#!/usr/bin/env python3
r"""Night 02 B5 (lane B): runs the decent-player bot (tests/bot/fight_bot.gd) through both boss fights, several seeds each, and writes
the numbers to proofs/n2/b5/fight_length.json (a test tool, not a capture: headless, no frames).

  CALAMITY_GODOT_SLOT=Local-CalamityGodotLaneB python tools/fight_bot/run_fights.py --seeds 1-6 [--boss golem] [--hp 300] [--out x.json]

Each run is one Godot process through tools/godot_slot.py (hard timeout, --fixed-fps 60 so a 2-minute fight takes seconds).
Prints a table (seconds from the moment the boss wakes: to the plea for the Golem, to 0 HP for Desire) and the verdict against the
brief's band (45 s .. 120 s).
"""
from __future__ import annotations

import argparse
import json
import statistics
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(ROOT / "tools"))
from godot_slot import run_godot  # noqa: E402

GODOT = r"C:\Godot\Godot.exe"
BAND = (45.0, 120.0)


def run_one(boss: str, seed: int, hp: float, max_s: float, timeout: float, god: bool = False, style: str = "hug") -> dict:
    args = ["--headless", "--fixed-fps", "60", "--path", str(ROOT), "res://tools/fight_bot/fight_run.tscn", "--",
            f"--boss={boss}", f"--seed={seed}", f"--max={max_s}"]
    if hp > 0:
        args.append(f"--hp={hp}")
    if god:
        args.append("--god")
    args.append(f"--style={style}")
    r = run_godot(args, exe=GODOT, cwd=ROOT, timeout_s=timeout)
    if r.timed_out:
        return {"boss": boss, "seed": seed, "error": "TIMEOUT, Godot was killed"}
    for ln in r.stdout.splitlines():
        if ln.startswith("FIGHT_RESULT "):
            return json.loads(ln[len("FIGHT_RESULT "):])
    errs = [ln for ln in r.stdout.splitlines() if "ERROR" in ln or "SCRIPT" in ln][:6]
    return {"boss": boss, "seed": seed, "error": "no result line", "log": errs}


def key_time(res: dict) -> float:
    if res.get("error"):
        return -1.0
    if res["boss"] == "golem":
        return res["to_plea_s"]
    return res["to_end_s"]


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--seeds", default="1-5")
    ap.add_argument("--boss", default="desire", choices=["desire"])  # Run 28 B: the Golem is gone (GG 16 Nov)
    ap.add_argument("--hp", type=float, default=-1.0, help="override the boss HP (F2 row) for this run")
    ap.add_argument("--style", default="hug", choices=["hug", "mid"], help="golem: hug = stay in the sword's reach (fastest), mid = wait at range and punish")
    ap.add_argument("--god", action="store_true", help="measuring mode: the hero's hit points refill after every blow (hits still counted)")
    ap.add_argument("--max", type=float, default=200.0, help="game seconds before a run counts as timed out")
    ap.add_argument("--timeout", type=float, default=240.0, help="wall seconds for one Godot run")
    ap.add_argument("--out", default="proofs/n2/b5/fight_length.json")
    a = ap.parse_args()
    lo, _, hi = a.seeds.partition("-")
    seeds = list(range(int(lo), int(hi or lo) + 1))
    bosses = [a.boss]
    results: list[dict] = []
    for boss in bosses:
        for s in seeds:
            res = run_one(boss, s, a.hp, a.max, a.timeout, a.god, a.style)
            results.append(res)
            if res.get("error"):
                print(f"{boss:6s} seed {s}: {res['error']} {res.get('log', '')}")
                continue
            print(f"{boss:6s} seed {s}: key {key_time(res):6.1f} s  end {res['to_end_s']:6.1f} s  hits {res['hits_taken']}  died {res['died']}"
                  f"  parries {res['parries_landed']}/{res['parries_tried']}  jumps {res['jumps']}  boss hp {res['boss_hp_end']}/{res['boss_hp_max']}"
                  f"{'  TIMED OUT' if res['timed_out'] else ''}")
            if boss == "desire" and "shield_breaks" in res:
                print(f"         shield breaks {res['shield_breaks']} (blocked {res['shield_blocks']})  phase 2 at {res['phase2_at_s']} s  hooks {res['hooks']}  "
                      f"air swings {res['air_swings']}  staggers {res['staggers']}  attacks {res['boss_attacks']}")
    summary: dict[str, dict] = {}
    for boss in bosses:
        rs = [r for r in results if r["boss"] == boss and not r.get("error")]
        ts = [key_time(r) for r in rs if not r["timed_out"] and key_time(r) >= 0]
        summary[boss] = {
            "runs": len(rs),
            "key_event": "the plea" if boss == "golem" else "0 HP",
            "min_s": round(min(ts), 1) if ts else None,
            "median_s": round(statistics.median(ts), 1) if ts else None,
            "max_s": round(max(ts), 1) if ts else None,
            "hits_per_min": round(statistics.mean(r["hits_taken"] / max(r["to_end_s"] if r["to_end_s"] > 0 else r["died_at_s"], 1.0) * 60.0 for r in rs), 1) if rs else None,
            "hits_taken_mean": round(statistics.mean(r["hits_taken"] for r in rs), 1) if rs else None,
            "deaths": sum(1 for r in rs if r["died"]),
            "timeouts": sum(1 for r in rs if r["timed_out"]),
            "in_band": bool(ts) and all(BAND[0] <= t <= BAND[1] for t in ts) and len(ts) == len(rs),
        }
    out = ROOT / a.out
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps({"band_s": list(BAND), "hp_override": a.hp, "god": a.god, "summary": summary, "runs": results}, indent=1), encoding="utf-8")
    print(json.dumps(summary, indent=1))
    print(f"written {out}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
