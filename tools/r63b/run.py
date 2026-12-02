#!/usr/bin/env python3
"""Run 63 lane B: ONE command per boss reading or cheese probe (headless, fixed 60 fps, silent, its own user://, joypads dropped).
   python tools/r63b/run.py serpent read   [--fights=24] [--seed=1] [--row=0|1] [--weapon=...] [--xp=30] [--hero_hp=6]
   python tools/r63b/run.py serpent cheese --probe=S1|S2|S3|S4 [--row=0|1]
   python tools/r63b/run.py rimefang read   [--fights=24] [--seed=1] [--row=0|1] ...
   python tools/r63b/run.py rimefang cheese --probe=R1|R2|R3|R4 [--row=0|1]
Prints the stage's R63B lines only (ARRIVAL first, FIGHT per fight, READ last; or one CHEESE line), plus any SCRIPT ERROR.
A log of the whole output goes to proofs/r63/b/logs/<boss>_<mode>_<args>.txt."""
from __future__ import annotations

import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
os.environ.setdefault("CALAMITY_RUN_DIR", "r63")
os.environ.setdefault("CALAMITY_USER_TAG", "calamity-demo-3-r63b")
os.environ.setdefault("CALAMITY_GODOT_SLOT", r"Local\CalamityGodotR63B")  # the lead, 02:55: B's own slot (one Godot process)
from godot_slot import run_godot  # noqa: E402

STAGES = {"serpent": "res://tools/r63b/serpent_stage.tscn", "rimefang": "res://tools/r46f/r46f_fight.tscn", "pit": "res://tools/r63b/pit_stage.tscn"}
# rimefang read: Run 46's stage by path with the den, Run 50's person bot + B's answers (--bot=r63b), the shipped rows and B's row as --f2.<id>= flags:
RIME_READ = ["--bot=r63b", "--arena=49", "--xp=80", "--hero_hp=7", "--f2.r61_feel=on", "--f2.r62_dash_key=on", "--f2.r62_sling=on", "--f2.r62_boss_ends=on",
             "--f2.r61_no_choice=off"]  # a METER pin: Run 46's stage counts a win at the plea; with NO CHOICE the plea is skipped (the end's look only)


def rime_read(rest: list, timeout: float) -> int:
    """Rimefang: one Godot process PER FIGHT (Run 46's stage loses its second fight after a death: a freed boss), seeds seed0 + 6 i, then one
    R63B READ line: wins, win seconds, phase shares (r63b_bot's phase_ticks), pit falls / deaths, hits by move."""
    import json
    fights, seed0, row, extra = 24, 1, "on", []
    for a in rest:
        if a.startswith("--fights="):
            fights = int(a.split("=", 1)[1])
        elif a.startswith("--seed="):
            seed0 = int(a.split("=", 1)[1])
        elif a.startswith("--row="):
            row = "on" if a.split("=", 1)[1] in ("1", "on") else "off"
        else:
            extra.append(a)
    mine = [a.split("=")[0] for a in extra]
    base = [a for a in RIME_READ if a.split("=")[0] not in mine]
    logd = ROOT / "proofs" / "r63" / "b" / "logs"
    logd.mkdir(parents=True, exist_ok=True)
    res = []
    arrival = ""
    for i in range(fights):
        s = seed0 + 6 * i if fights >= 24 else seed0 + i
        args = ["--headless", "--path", str(ROOT), "--fixed-fps", "60", "--audio-driver", "Dummy", STAGES["rimefang"], "--"] + base + extra + \
            ["--fights=1", "--seed=%d" % s, "--f2.r63_boss_fs=" + row]
        r = run_godot(args, timeout_s=timeout)
        (logd / ("rimefang_read_row%s_seed%d.txt" % (row, s))).write_text(r.stdout, encoding="utf-8")
        got = None
        for line in r.stdout.splitlines():
            if line.startswith("R61B ARRIVAL") and not arrival:
                arrival = line
                print(line, flush=True)
            if line.startswith("R46F FIGHT"):
                try:
                    got = json.loads(line.split(" ", 3)[3])
                except Exception:
                    got = None
            if "SCRIPT ERROR" in line:
                print("seed %d: %s" % (s, line), flush=True)
        if got is None:
            got = {"result": "error" if not r.timed_out else "timeout"}
        got["seed"] = s
        res.append(got)
        rb = (got.get("bot", {}) or {}).get("r63b", {})
        print("R63B FIGHT %d seed=%d result=%s s=%s boss_hp_pct=%s phase_ticks=%s pit_falls=%s pit_deaths=%s shards=%s/%s" % (
            i + 1, s, got.get("result"), got.get("seconds"), got.get("boss_hp_pct"), rb.get("phase_ticks"), rb.get("pit_falls"), rb.get("pit_deaths"), rb.get("shard_hits"), rb.get("shards_thrown")), flush=True)
    wins = [g for g in res if g.get("result") == "won"]
    times = sorted(float(g.get("seconds", 0)) for g in wins)
    pmins = []
    for g in wins:
        pt = ((g.get("bot", {}) or {}).get("r63b", {}) or {}).get("phase_ticks", [])
        if pt and sum(pt) > 0:
            pmins.append(min(pt) / float(sum(pt)))
    hits = {}
    for g in res:
        for k, v in (g.get("moves", {}) or {}).items():
            hits[k] = hits.get(k, 0) + int(v.get("hit_him", 0))
    falls = sum(int(((g.get("bot", {}) or {}).get("r63b", {}) or {}).get("pit_falls", 0) or 0) for g in res)
    pdeaths = sum(int(((g.get("bot", {}) or {}).get("r63b", {}) or {}).get("pit_deaths", 0) or 0) for g in res)
    sh_t = sum(int(((g.get("bot", {}) or {}).get("r63b", {}) or {}).get("shards_thrown", 0) or 0) for g in res)
    sh_h = sum(int(((g.get("bot", {}) or {}).get("r63b", {}) or {}).get("shard_hits", 0) or 0) for g in res)
    out = {"boss": "rimefang", "row": row, "fights": fights, "wins": len(wins), "lost": sum(1 for g in res if g.get("result") == "lost"),
           "other": sum(1 for g in res if g.get("result") not in ("won", "lost")),
           "median_win_s": times[len(times) // 2] if times else -1, "win_s_min": times[0] if times else -1, "win_s_max": times[-1] if times else -1,
           "phase_min_share": round(min(pmins), 2) if pmins else -1, "pit_falls": falls, "pit_deaths": pdeaths, "shards_landed": "%d/%d" % (sh_h, sh_t), "hits_by_move": hits,
           "claims": {"wins_6_12": 6 <= len(wins) <= 12, "time_100_180": bool(times) and times[0] >= 100 and times[-1] <= 180,
                      "phase_20": bool(pmins) and min(pmins) >= 0.2}}
    print("R63B READ " + json.dumps(out), flush=True)
    return 0


def main() -> int:
    if len(sys.argv) < 3 or sys.argv[1] not in STAGES or sys.argv[2] not in ("read", "cheese"):
        print(__doc__)
        return 2
    boss, mode = sys.argv[1], sys.argv[2]
    timeout = 590.0
    rest = []
    for a in sys.argv[3:]:
        if a.startswith("--timeout="):
            timeout = float(a.split("=", 1)[1])
        else:
            rest.append(a)
    if boss == "rimefang" and mode == "read":
        return rime_read(rest, timeout)
    if boss == "rimefang":
        row = "on"
        extra = []
        for a in rest:
            if a.startswith("--row="):
                row = "on" if a.split("=", 1)[1] in ("1", "on") else "off"
            else:
                extra.append(a)
        mine = [a.split("=")[0] for a in extra]
        base = [a for a in RIME_READ if a.split("=")[0] not in mine]
        args = ["--headless", "--path", str(ROOT), "--fixed-fps", "60", "--audio-driver", "Dummy", STAGES[boss], "--"] + base + extra + ["--f2.r63_boss_fs=" + row]
    elif "--probe=SHOT" in rest or "--probe=KILLFILM" in rest or "--probe=TOUCHFILM" in rest:  # a still: a window (silent), 640 x 360
        args = ["--path", str(ROOT), "--resolution", "640x360", "--windowed", "--fixed-fps", "60", "--audio-driver", "Dummy", STAGES[boss], "--",
                "--mode=" + mode] + rest
    else:
        args = ["--headless", "--path", str(ROOT), "--fixed-fps", "60", "--audio-driver", "Dummy", STAGES[boss], "--", "--mode=" + mode] + rest
    r = run_godot(args, timeout_s=timeout)
    logd = ROOT / "proofs" / os.environ.get("CALAMITY_RUN_DIR", "r63") / "b" / "logs"  # Run 64 B: proofs/r64/b/logs with CALAMITY_RUN_DIR=r64
    logd.mkdir(parents=True, exist_ok=True)
    tag = "_".join([boss, mode] + [a.lstrip("-").replace("=", "") for a in rest])[:120]
    (logd / (tag + ".txt")).write_text(r.stdout + "\n--- stderr ---\n" + (r.stderr or ""), encoding="utf-8")
    for line in r.stdout.splitlines():
        if line.startswith("R63B") or line.startswith("R64B") or line.startswith("R61B ARRIVAL") or line.startswith("R46F FIGHT") or line.startswith("R46F SUMMARY") \
                or line.startswith("R46F ROWS") or "SCRIPT ERROR" in line or "Parse Error" in line:
            print(line)
    if r.timed_out:
        print("R63B TIMEOUT after %.0f s" % timeout)
    return 124 if r.timed_out else r.returncode


if __name__ == "__main__":
    sys.exit(main())
