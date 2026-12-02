"""Run 63 H: the CHEESE probes (docs/goal63/MOMENTS_procession.md, MOMENTS_headmaster.md, section 1). One command per cheese:

    python tools/r63h/cheese.py procession far|kite|under|jumploop [--rows=r63_boss_wh] [--seeds=3] [--secs=60]
    python tools/r63h/cheese.py headmaster far|behind|perch|jumploop [--rows=r63_boss_wh] [...]
    python tools/r63h/cheese.py <boss> all        (every cheese of that boss, one process each)

The boss's balance stage with tools/r63h/cheese_bot.gd in place of the person bot: real damage, the hero at 99 HP (he never dies: the count is clean),
level 7 (--xp=135), each fight cut at --secs. Prints per cheese: hits taken per 60 s, the bar's fall per 60 s (% of max), the hits a whole kill
would cost at those rates, and RED (the cheese works: a damaging cheese empties the bar in < 7 hits, the arrival's HP; a stall takes < 1 hit a
minute) or GREEN. Exit 1 when any cheese is RED. Silent (headless, no audio).
"""
from __future__ import annotations

import json
import os
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
STAGES = {
    "procession": ("res://tools/r57/boss_balance.tscn", r"R57 BOSS (\d+) (\{.*\})", 850, ["far", "kite", "under", "jumploop", "snipe", "hitrun", "hitrunbow", "parryspam"]),
    "headmaster": ("res://tools/r60b/boss_balance.tscn", r"R60B BOSS (\d+) (\{.*\})", 700, ["far", "behind", "perch", "jumploop", "snipe", "hitrun", "hitrunbow"]),
}
ARRIVAL_HP = 7.0  ## the measured arrival (level 7, 7 HP)


def run(boss: str, cheese: str, seeds: int, secs: int, rows: str) -> dict:
    scene, pat, max_hp, _ = STAGES[boss]
    env = dict(os.environ)
    env.setdefault("CALAMITY_RUN_DIR", "r63")
    env.setdefault("CALAMITY_USER_TAG", "calamity-demo-3-r63h")
    env.setdefault("CALAMITY_GODOT_SLOT", r"Local\CalamityGodotR63BH")
    user = [f"--fights={seeds}", "--seed=1", "--hp=99", "--xp=135", f"--max_s={secs}", "--bot=res://tools/r63h/cheese_bot.gd", f"--cheese={cheese}", "--carry=0"]
    if rows:
        user.append(f"--rows={rows}")
    if cheese in ("snipe", "hitrunbow"):
        user.append("--weapon=sagitta")  # the bow from past the boss's reach (the critic's P2 / H5; the lead's hit-and-run with the bow)
    cmd = [sys.executable, str(ROOT / "tools" / "godot_slot.py"), "--timeout", str(60 + seeds * (secs + 40)), "--",
           "--headless", "--audio-driver", "Dummy", "--fixed-fps", "60", "--path", str(ROOT), scene, "--"] + user
    p = subprocess.run(cmd, env=env, cwd=str(ROOT), capture_output=True, text=True, errors="replace")
    out = p.stdout + p.stderr
    fights = []
    for m in re.finditer(pat, out):
        try:
            fights.append(json.loads(m.group(2)))
        except json.JSONDecodeError:
            pass
    errs = [ln for ln in out.splitlines() if "SCRIPT ERROR" in ln][:5]
    arrival = next((ln for ln in out.splitlines() if ln.startswith("R63H ARRIVAL")), "R63H ARRIVAL ?")
    if not fights:
        return {"cheese": cheese, "ok": False, "why": "no fight line", "errors": errs, "arrival": arrival, "tail": out.splitlines()[-8:]}
    hits = sum(int(f.get("hits_taken", 0)) for f in fights)
    secs_total = sum(float(f.get("seconds", secs)) or secs for f in fights)
    fell = sum(max(0, max_hp - int(f.get("boss_hp_left", max_hp))) for f in fights)
    per_min = hits * 60.0 / max(1.0, secs_total)
    bar_min = fell * 100.0 / max_hp * 60.0 / max(1.0, secs_total)
    # The verdict: a cheese that deals damage WORKS when it would empty the bar before the arrival's 7 HP are gone (hits expected over the whole
    # kill < 7); a cheese that deals none (a stall) works when it is safe (< 1 hit a minute: he can wait there for every opening).
    hits_to_kill = per_min * (100.0 / bar_min) if bar_min > 0.0 else -1.0
    ok = (hits_to_kill >= ARRIVAL_HP) if bar_min > 0.0 else (per_min >= 1.0)
    plates = sum(max(0, int(f.get("plates", 0))) for f in fights)
    if cheese == "parryspam":
        ok = plates == 0  # no plate may break for a spammer
    return {"cheese": cheese, "ok": ok, "hits_to_kill": round(hits_to_kill, 1), "hits": hits, "plates": plates, "secs": round(secs_total, 1), "hits_per_min": round(per_min, 2),
            "bar_pct_per_min": round(bar_min, 1), "fights": len(fights), "errors": errs, "arrival": arrival,
            "results": [f.get("result", "?") for f in fights]}


def main() -> int:
    if len(sys.argv) < 3 or sys.argv[1] not in STAGES:
        print(__doc__)
        return 2
    boss, which = sys.argv[1], sys.argv[2]
    seeds, secs, rows = 3, 60, ""
    for a in sys.argv[3:]:
        if a.startswith("--seeds="):
            seeds = int(a.split("=", 1)[1])
        elif a.startswith("--secs="):
            secs = int(a.split("=", 1)[1])
        elif a.startswith("--rows="):
            rows = a.split("=", 1)[1]
    names = STAGES[boss][3] if which == "all" else [which]
    code = 0
    for n in names:
        r = run(boss, n, seeds, secs, rows)
        verdict = "GREEN" if r["ok"] else "RED"
        print(f"R63H CHEESE {boss} {n}: {verdict} hits/min={r.get('hits_per_min')} bar%/min={r.get('bar_pct_per_min')} hits_to_kill={r.get('hits_to_kill')} plates={r.get('plates')} hits={r.get('hits')} secs={r.get('secs')} fights={r.get('fights')} rows={rows or '-'} results={r.get('results')}")
        print("   " + r["arrival"])
        for e in r.get("errors", []):
            print("   " + e)
        if "tail" in r:
            for ln in r["tail"]:
                print("   | " + ln)
        code = code or (0 if r["ok"] else 1)
    return code


if __name__ == "__main__":
    sys.exit(main())
