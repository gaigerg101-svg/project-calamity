#!/usr/bin/env python3
"""Run 19 lane A: the balance batches (brief: the screen-reading bot, 5 HP, first try; 35-60% per phase, every style 20-70%).

Each call runs as many (phase, style, seed) jobs as fit in --budget seconds of wall time (default 270: the capture rule's 5 minutes),
appends one JSON line per run to --out, and skips jobs already in it, so calling it again continues the batch.
  python tools/r19/balance.py --phase 1 --seeds 10 --out proofs/r19/balance/p1_<tag>.jsonl
  python tools/r19/balance.py --report proofs/r19/balance/p1_<tag>.jsonl
Real damage (DAMAGE x1), no god mode, no --knows."""
from __future__ import annotations

import argparse
import json
import os
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
os.environ.setdefault("CALAMITY_GODOT_SLOT", r"Local\CalamityGodotR19A")
from godot_slot import run_godot  # noqa: E402

STAGE = {1: "chamber", 2: "ledge", 3: "fall"}


def report(path: Path) -> None:
    rows = [json.loads(x) for x in path.read_text().splitlines() if x.strip()]
    by: dict[str, list[dict]] = {}
    moves: dict[str, list[int]] = {}
    for r in rows:
        by.setdefault(r["style"], []).append(r)
        for m, v in r.get("moves", {}).items():
            moves.setdefault(m, [0, 0])
            moves[m][0] += v["starts"]
            moves[m][1] += v["hits"]
    tw = sum(1 for r in rows if r["result"] == "won")
    print(f"{path.name}: {tw}/{len(rows)} won ({100 * tw // max(1, len(rows))}%)")
    for st, rs in sorted(by.items()):
        w = sum(1 for r in rs if r["result"] == "won")
        secs = sum(r["seconds"] for r in rs) / max(1, len(rs))
        print(f"  {st}: {w}/{len(rs)} ({100 * w // max(1, len(rs))}%), mean {secs:.0f} s")
    print("  hit rate per move (hits / starts): " + ", ".join(f"{m} {h}/{s} ({100 * h // max(1, s)}%)" for m, (s, h) in sorted(moves.items())))


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--phase", type=int, default=1)
    ap.add_argument("--seeds", type=int, default=10)
    ap.add_argument("--first-seed", type=int, default=1)
    ap.add_argument("--styles", default="parry,mobile,ranged")
    ap.add_argument("--out", default="")
    ap.add_argument("--budget", type=float, default=270.0)
    ap.add_argument("--max", type=float, default=240.0, help="game seconds a run may last")
    ap.add_argument("--report", default="")
    a = ap.parse_args()
    if a.report:
        report(ROOT / a.report)
        return 0
    out = ROOT / a.out
    out.parent.mkdir(parents=True, exist_ok=True)
    done = set()
    if out.exists():
        for x in out.read_text().splitlines():
            if x.strip():
                r = json.loads(x)
                done.add((r["style"], r["seed"]))
    t0 = time.time()
    jobs = [(st, s) for s in range(a.first_seed, a.first_seed + a.seeds) for st in a.styles.split(",")]
    left = [j for j in jobs if j not in done]
    for st, s in left:
        spent = time.time() - t0
        if spent > a.budget - 40:
            break
        cmd = ["--headless", "--fixed-fps", "60", "--path", str(ROOT), "res://tools/bots/human_run.tscn", "--", f"--style={st}", f"--seed={s}",
               f"--from={a.phase}", f"--stage={STAGE[a.phase]}", "--hp=5", f"--max={a.max}"]
        r = run_godot(cmd, timeout_s=max(30, int(a.budget - spent - 5)))
        got = None
        for line in r.stdout.splitlines():
            if line.startswith("HUMAN_RESULT"):
                got = json.loads(line.split(" ", 1)[1])
        if got is None:
            print(f"{st} seed {s}: no result (timed out {r.timed_out})")
            break
        got["style"] = st
        got["seed"] = s
        with out.open("a") as f:
            f.write(json.dumps(got) + "\n")
        print(f"{st} seed {s}: {got['result']} {got['seconds']} s, hp {got.get('hero_hp')}, boss {got.get('boss_hp')}")
    rest = len([j for j in jobs if j not in done]) - len(left) + len(left)
    n_done = sum(1 for x in out.read_text().splitlines() if x.strip()) if out.exists() else 0
    print(f"BALANCE_PROGRESS {n_done}/{len(jobs)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
