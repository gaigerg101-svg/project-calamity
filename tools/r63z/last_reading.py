#!/usr/bin/env python3
"""Run 63 lane Z: the WHOLE last fight read at real damage (Z1's claim, the lead's call 6): tools/bots/human_run.tscn from the Hall to the Fall's
end (--stage=fall) at the arrival level, the row ON, from a door HP. One line per fight AS IT ENDS (a crash or a time-out is a row, never an
abort), every row appended to a JSONL, then the summary: first-try wins, fight seconds, the phase shares, deaths by phase and by move.

  python tools/r63z/last_reading.py --door=5 --seeds=1-4 [--styles=parry,mobile,ranged] [--level=7] [--max=300] [--out=proofs/r63/z/x.jsonl] [--f2.<row>=<v> ...]

Keep one call under 10 minutes of wall time (about 8 fights); call it again with the next seeds and the same --out to add to the file.
"""
from __future__ import annotations

import json
import os
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
os.environ.setdefault("CALAMITY_GODOT_SLOT", r"Local\CalamityGodotR63ZR")
from godot_slot import run_godot  # noqa: E402


def seeds_of(s: str) -> list[int]:
    if "-" in s:
        a, b = s.split("-", 1)
        return list(range(int(a), int(b) + 1))
    return [int(x) for x in s.split(",")]


def summary(rows: list[dict]) -> str:
    n = len(rows)
    wins = [r for r in rows if r.get("result") == "won"]
    died = [r for r in rows if r.get("result") == "died"]
    by_phase: dict[str, int] = {}
    for r in died:
        by_phase[r.get("died_in", "?")] = by_phase.get(r.get("died_in", "?"), 0) + 1
    secs = [float(r.get("fight_s", r.get("seconds", 0.0))) for r in wins]
    hall = sum(1 for r in rows if r.get("result") == "won" or r.get("died_in", "") not in ("chamber", ""))
    cl = sum(1 for r in rows if r.get("result") == "won" or r.get("died_in", "") in ("fall", "freeze"))
    out = [f"READING {n} fights: {len(wins)} won, {len(died)} died, {n - len(wins) - len(died)} other; deaths by phase {by_phase}; past the Hall {hall}, past the Cloister {cl}"]
    if secs:
        out.append(f"  wins: fight seconds min {min(secs):.0f} mean {sum(secs) / len(secs):.0f} max {max(secs):.0f}")
    for st in sorted({r.get("style", "?") for r in rows}):
        rs = [r for r in rows if r.get("style") == st]
        out.append(f"  {st}: {sum(1 for r in rs if r.get('result') == 'won')} / {len(rs)} won; died in " +
                   ", ".join(f"{r.get('died_in', '')}@{r.get('seconds', 0)}s boss {r.get('boss_hp', '')}" for r in rs if r.get("result") != "won"))
    return "\n".join(out)


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a and not a.startswith("--f2."))
    f2 = [a for a in sys.argv[1:] if a.startswith("--f2.")]
    door = int(args.get("door", "5"))
    level = int(args.get("level", "7"))
    styles = args.get("styles", "parry,mobile,ranged").split(",")
    seeds = seeds_of(args.get("seeds", "1-3"))
    mx = args.get("max", "300")
    out = ROOT / args.get("out", f"proofs/r63/z/reading_door{door}.jsonl")
    out.parent.mkdir(parents=True, exist_ok=True)
    print(f"ARRIVAL level {level}, door HP {door}, the row r63_last_fight ON, the forced kit (unlock_rest + three weapons); styles {styles}, seeds {seeds}, {f2}", flush=True)
    for st in styles:
        for s in seeds:
            t0 = time.time()
            cmd = ["--headless", "--fixed-fps", "60", "--audio-driver", "Dummy", "--path", str(ROOT), "res://tools/bots/human_run.tscn", "--",
                   f"--style={st}", f"--seed={s}", f"--level={level}", f"--door_hp={door}", "--stage=fall", f"--max={mx}"] + f2
            r = run_godot(cmd, timeout_s=280)
            row: dict = {"style": st, "seed": s, "result": "no_result", "wall_s": round(time.time() - t0, 1), "timed_out": r.timed_out}
            for line in r.stdout.splitlines():
                if line.startswith("HUMAN_RESULT"):
                    row.update(json.loads(line.split(" ", 1)[1]))
                    row["style"] = st
            errs = [ln for ln in r.stdout.splitlines() if "SCRIPT ERROR" in ln]
            row["script_errors"] = len(errs)
            ph = row.get("phase_s", {})
            row["fight_s"] = round(sum(float(ph.get(k, 0.0)) for k in ("chamber", "ledge", "fall")), 1) if isinstance(ph, dict) else 0.0
            with out.open("a", encoding="utf-8") as fh:
                fh.write(json.dumps(row) + "\n")
            print(f"{st} seed {s}: {row.get('result')} {row.get('seconds', '?')} s (fight {row['fight_s']} s; phases {ph}), died in '{row.get('died_in', '')}', "
                  f"hits {row.get('hits_taken', '?')}, boss {row.get('boss_hp', '?')}, wall {row['wall_s']} s, script errors {len(errs)}", flush=True)
    rows = [json.loads(ln) for ln in out.read_text(encoding="utf-8").splitlines() if ln.strip()]
    print(summary(rows), flush=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
