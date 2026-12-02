"""Run 50 lane N: dodge numbers for the new moves from the fight runner (tools/r46f/r46f_fight.tscn, real damage unless --hero_hp is given).

  python tools/r50n/dodge.py --bot=person --fights=8 --seed=11 [--moves=tail_sweep,tail_sweep_teach] [--max_s=40] [--boss_pct=60] [--force=tail_sweep]
         [--hero_hp=99] [--out=<log>]  (one foreground call <= 590 s; R46F FIGHT lines -> per move: sightings, hits on the hero, dodged %)

A sighting = a move the brain logged (its tell was shown and it ended); a hit = `hit_him` of that move (one hit at most per sweep: the hitbox
remembers the hurtbox). Needs CALAMITY_RUN_DIR / CALAMITY_USER_TAG / CALAMITY_GODOT_SLOT (set here when missing: lane N's).
"""
from __future__ import annotations

import json
import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    os.environ.setdefault("CALAMITY_RUN_DIR", "r50")
    os.environ.setdefault("CALAMITY_USER_TAG", "calamity-demo-3-r50n")
    os.environ.setdefault("CALAMITY_GODOT_SLOT", "Local\\CalamityGodotR50N")
    moves = args.pop("moves", "tail_sweep,tail_sweep_teach").split(",")
    out = Path(args.pop("out", str(Path(os.environ.get("TEMP", ".")) / "r50n_dodge.log")))
    rows = [a for a in ("--f2.r50_new_attacks=on",) if a not in sys.argv]
    extra = [f"--{k}={v}" for k, v in args.items()] + [a for a in sys.argv[1:] if a.startswith("--") and "=" not in a]  # bare flags (--debug) pass through
    cmd = [sys.executable, str(ROOT / "tools/godot_slot.py"), "--timeout", "570", "--", "--headless", "--fixed-fps", "60", "--path", str(ROOT),
           "res://tools/r46f/r46f_fight.tscn", "--"] + extra + rows + [a for a in sys.argv[1:] if a.startswith("--f2.")]
    r = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=590)
    out.write_text(r.stdout + r.stderr, encoding="utf-8")
    tally: dict[str, list[int]] = {m: [0, 0] for m in moves}
    fights = wins = 0
    errs = sum(1 for ln in r.stdout.splitlines() if "SCRIPT ERROR" in ln or "Parse Error" in ln)
    for ln in r.stdout.splitlines():
        if not ln.startswith("R46F FIGHT"):
            continue
        d = json.loads(ln.split(" ", 3)[3])
        fights += 1
        wins += d.get("result") == "won"
        for m in moves:
            mv = d.get("moves", {}).get(m)
            if mv:
                tally[m][0] += int(mv.get("n", 0))
                tally[m][1] += int(mv.get("hit_him", 0))
    print(f"DODGE bot={args.get('bot', '?')} fights={fights} wins={wins} script_errors={errs} log={out}")
    tot_n = tot_h = 0
    for m, (n, h) in tally.items():
        tot_n += n
        tot_h += h
        print(f"  {m}: sightings {n}, hits {h}, dodged {100.0 * (n - h) / max(1, n):.0f} %")
    print(f"  ALL: sightings {tot_n}, hits {tot_h}, dodged {100.0 * (tot_n - tot_h) / max(1, tot_n):.0f} %")
    for ln in r.stdout.splitlines():
        if ln.startswith("R46F SUMMARY"):
            print("  " + ln.strip()[:300])
    return 0 if r.returncode == 0 else 1


if __name__ == "__main__":
    raise SystemExit(main())
