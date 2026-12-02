#!/usr/bin/env python3
"""Run 22 lane C: the Trials balance bot (tools/r22/c_trials_bot.gd) on every room at REAL damage, no god mode, headless, one Godot run per room and seed.
    python tools/r22/c_bot.py [--rooms=0,1,2] [--seeds=1,2,3] [--seconds=150] [--room4] [--loadout=chain|all] [--label=x] [--f2.<row>=on|off ...]
Prints one line per run and the per-room summary; writes proofs/r22/c/bot_<label>.json. Counts as ONE bot batch (cap 3) per call.
"""
from __future__ import annotations

import json
import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from godot_slot import run_godot  # noqa: E402

GODOT = r"C:\Godot\Godot.exe"


def main() -> int:
    args = sys.argv[1:]
    val = lambda k, d: next((a.split("=", 1)[1] for a in args if a.startswith(f"--{k}=")), d)  # noqa: E731
    rooms = [int(x) for x in val("rooms", "0,1,2,3").split(",")]  # Run 24: the chain's index with --loadout=chain (0 yard, 1 gallery, 2 cistern, 3 loft, 4-5 the new rooms)
    seeds = [int(x) for x in val("seeds", "1,2,3").split(",")]
    seconds = int(val("seconds", "150"))
    label = val("label", "now")
    out_dir = ROOT / "proofs" / os.environ.get("CALAMITY_RUN_DIR", "r22") / "c"  # follows the run (Run 23: proofs/r23/c/)
    out_dir.mkdir(parents=True, exist_ok=True)
    allr = []
    for r in rooms:
        for s in seeds:
            out = out_dir / f"bot_{label}_r{r}_s{s}.json"
            if out.exists():
                out.unlink()
            cmd = ["--headless", "--path", str(ROOT), "res://tools/r22/c_trials_bot_run.tscn", "--", f"--room={r}", f"--seconds={seconds}", f"--seed={s}", f"--out={out}"]
            if "--room4" in args:
                cmd.append("--room4")
            cmd += [a for a in args if a.startswith("--f2.")]  # Run 25 C4: F2 rows for this batch (e.g. --f2.r25c_breather=off)
            if val("loadout", "chain") == "chain":  # Run 24 C: the chain's loadout at that room (--loadout=all: the old free-mode bot)
                cmd.append("--loadout=chain")
            g = run_godot(cmd, exe=GODOT, timeout_s=seconds + 120)
            for ln in g.stdout.splitlines():
                if "SCRIPT ERROR" in ln or "Parse Error" in ln:
                    print(ln[:200])
            if not out.exists():
                print(f"room {r} seed {s}: no result (rc {g.returncode})")
                continue
            res = json.loads(out.read_text(encoding="utf-8"))
            allr.append(res)
            print(f"room {r} {res['id']:8s} seed {s}: {res['result']:8s} {res['seconds']:6.1f} s  shots {res.get('ranged_shots')}  deaths {res['deaths']}  hits {res['hits_taken']}  parries {res['parries']}  dodges {res['dodges']}  kills {res['kills']}  wave {res['wave']}/{res['waves']}  peak alive {res['peak_alive']}  hurt by {res.get('hits_by')}  left {res.get('left_alive')}")
    for r in rooms:
        rs = [x for x in allr if x["room"] == r]
        if rs:
            fin = [x for x in rs if x["result"] == "finished"]
            print(f"ROOM {r}: finished {len(fin)}/{len(rs)}, mean time {sum(x['seconds'] for x in rs) / len(rs):.1f} s, mean deaths {sum(x['deaths'] for x in rs) / len(rs):.1f}, mean hits {sum(x['hits_taken'] for x in rs) / len(rs):.1f}")
            by: dict[str, int] = {}
            for x in rs:
                for k, v in (x.get("hits_by") or {}).items():
                    by[k] = by.get(k, 0) + int(v)
            print(f"ROOM {r} hits by enemy (sum of {len(rs)} seeds, total {sum(by.values())}): " + ", ".join(f"{k} {v}" for k, v in sorted(by.items(), key=lambda kv: -kv[1])))
    (out_dir / f"bot_{label}.json").write_text(json.dumps(allr, indent=1), encoding="utf-8")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
