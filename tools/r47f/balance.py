"""Run 47 lane F: BALANCE, rows ON vs OFF. The screen-reading bot (tools/bots/screen_bot.gd through tools/bots/human_run.tscn) at REAL damage plays one phase of the
finale n times with the Run 47 row OFF and n times ON (same seeds, same styles); the win rate must not rise (GG, Run 21: harder by his word, never tuned back up).

  python tools/r47f/balance.py --phase=1|2|3 [--n=10] [--rows=hall] [--arms=off,on] [--max=240] [--first-seed=1] [--out=FILE.json]
  phase 1 = THE HALL (row r47f_fluid_hall), 2 = THE CLOISTER (cloister), 3 = THE FALL (fall); --rows= overrides which rows the ON arm turns on (comma list).

One run = one Godot (`--headless --fixed-fps 60`, through the slot). Seeds cycle through the three bot styles (parry, mobile, ranged) so n = 10 mixes them; the
same seed list is used for both arms. A run is capped by the slot at --timeout (280 s) and by --max game seconds. Prints one line per run, then per arm: wins, mean
seconds, hero hits taken, parries, wrong reads, and the win rate difference (ON - OFF) with a plain verdict: HARDER OR SAME (ok), EASIER (the rows made it easier:
RED unless the difference is within one run).  Keep one call under 10 minutes (a shell call dies there): about 8 runs; call it again with --first-seed=N to add more.
"""
from __future__ import annotations

import json
import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
os.environ.setdefault("CALAMITY_GODOT_SLOT", r"Local\CalamityGodotR47F")
from godot_slot import run_godot  # noqa: E402

STYLES = ["parry", "mobile", "ranged"]
BOT = "screen"  # set from --bot= (the header names the bot that played)
PHASE_ROW = {1: "hall", 2: "cloister", 3: "fall"}
STAGE = {1: "chamber", 2: "ledge", 3: "fall"}


def one(style: str, seed: int, phase: int, rows: list[str], max_s: int, on: bool, bot: str = "screen") -> dict:
    # the rows are ON by default since the lead's look: the OFF arm names them off, the ON arm names them on (never trust a default)
    cmd = ["--headless", "--fixed-fps", "60", "--path", str(ROOT), "res://tools/bots/human_run.tscn", "--", f"--style={style}", f"--seed={seed}", f"--from={phase}",
           f"--max={max_s}", f"--stage={STAGE[phase]}", f"--bot={bot}"] + [f"--f2.r47f_fluid_{r}={'on' if on else 'off'}" for r in rows]
    r = run_godot(cmd, timeout_s=280)
    for line in r.stdout.splitlines():
        if line.startswith("HUMAN_RESULT"):
            d = json.loads(line.split(" ", 1)[1])
            d["style"], d["seed"] = style, seed
            return d
    return {"result": "nores", "seconds": 0.0, "style": style, "seed": seed, "tail": r.stdout[-400:]}


def summarise(res: dict[str, list[dict]], phase: int, rows: list[str], n: int) -> list[str]:
    lines = [f"BALANCE phase {phase} ({PHASE_ROW[phase]}), rows ON = {rows}, n = {n} per arm, real damage, {BOT} bot"]
    rate: dict[str, float] = {}
    left: dict[str, float] = {}
    for arm, rs in res.items():
        done = [d for d in rs if d["result"] != "nores"]
        wins = sum(1 for d in done if d["result"] == "won")
        rate[arm] = wins / max(1, len(done))
        mean = sum(d["seconds"] for d in done) / max(1, len(done))
        hits = sum(d.get("hits_taken", 0) for d in done) / max(1, len(done))
        par = sum(d.get("parries", 0) for d in done) / max(1, len(done))
        fr = [float(d["boss_hp"][0]) / max(1.0, float(d["boss_hp"][1])) for d in done if isinstance(d.get("boss_hp"), list) and len(d["boss_hp"]) == 2]
        left[arm] = sum(fr) / len(fr) if fr else float("nan")
        lines.append(f"  {arm:3s}: {wins}/{len(done)} won ({rate[arm] * 100:.0f} %), mean {mean:.1f} s, hits taken {hits:.1f}, parries {par:.1f}, boss health left {left[arm] * 100:.0f} % (lower = the bot got further), {len(rs) - len(done)} runs without a result")
    if "off" in rate and "on" in rate:
        diff = rate["on"] - rate["off"]
        one_run = 1.0 / max(1, n)
        verdict = "OK (not easier)" if diff <= one_run + 1e-9 else "RED: the rows made the phase easier"
        lines.append(f"  win rate ON - OFF = {diff * 100:+.0f} points: {verdict}")
        if left["on"] == left["on"] and left["off"] == left["off"]:
            d2 = left["off"] - left["on"]
            lines.append(f"  boss health left OFF - ON = {d2 * 100:+.0f} points (positive = the bot got further with the rows ON): {'WATCH' if d2 > 0.15 else 'ok'}")
    return lines


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    if args.get("agg"):  # combine the chunk files (--out=) of one phase
        res_all: dict[str, list[dict]] = {}
        ph, rws = 1, []
        for fpath in args["agg"].split(","):
            j = json.loads((ROOT / fpath).read_text(encoding="utf-8"))
            for arm, rs in j["runs"].items():
                res_all.setdefault(arm, []).extend(rs)
            ph, rws = int(j.get("phase", 1)), j.get("rows", [])
        print("\n".join(summarise(res_all, ph, rws, max(len(v) for v in res_all.values()))))
        return 0
    global BOT
    BOT = args.get("bot", "screen")
    phase = int(args.get("phase", "1"))
    n = int(args.get("n", "10"))
    first = int(args.get("first-seed", "1"))
    rows = args.get("rows", PHASE_ROW[phase]).split(",")
    arms = args.get("arms", "off,on").split(",")
    max_s = int(args.get("max", "240"))
    res: dict[str, list[dict]] = {a: [] for a in arms}
    for k in range(n):
        seed = first + k
        style = STYLES[(seed - 1) % 3]
        for arm in arms:
            d = one(style, seed, phase, rows, max_s, arm == "on", args.get("bot", "screen"))
            res[arm].append(d)
            print(f"{arm:3s} {style:6s} seed {seed:3d}: {d['result']:5s} {d['seconds']} s, hp {d.get('hero_hp', '?')}, hits {d.get('hits_taken', '?')}, parries {d.get('parries', '?')}, wrong {d.get('wrong_reads', '?')}, boss {d.get('boss_hp', '?')}", flush=True)
    lines = summarise(res, phase, rows, n)
    print("\n".join(lines))
    out = args.get("out")
    if out:
        p = ROOT / out
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(json.dumps({"summary": lines, "phase": phase, "rows": rows, "runs": res}, indent=1), encoding="utf-8")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
