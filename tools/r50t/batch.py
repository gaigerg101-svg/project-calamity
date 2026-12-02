#!/usr/bin/env python3
"""Run 50 lane T: a fight batch through tools/r46f/r46f_fight.tscn (real damage, the den by JUMP TO) and its numbers in one block.

  python tools/r50t/batch.py --bot=person --fights=10 [--tele=on|off] [--frames=on|off] [--new=on|off] [--seed=1] [--max_s=240] [--timeout=590] [--tag=name] [--hero_hp=n]

Prints and writes proofs/r50/t/batch_<tag>.txt (the runner's whole log beside it, .log):
  wins, median seconds, boss % left, per jump attack: sightings, hits on the hero, dodged % (a sighting with no hit), the most px a tick per
  "<move>:<state>" (the person bot's measure), off-screen % (max, median), the bot's reads.
Environment: CALAMITY_RUN_DIR / CALAMITY_USER_TAG / CALAMITY_GODOT_SLOT (set to lane T's when missing).
"""
from __future__ import annotations

import json
import os
import statistics
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
JUMPS = ["line_pounce", "flame_pounce", "wall_launch", "chain_dive", "bounce_ball"]


def main() -> int:
    a = dict(x[2:].split("=", 1) for x in sys.argv[1:] if x.startswith("--") and "=" in x)
    os.environ.setdefault("CALAMITY_RUN_DIR", "r50")
    os.environ.setdefault("CALAMITY_USER_TAG", "calamity-demo-3-r50t")
    os.environ.setdefault("CALAMITY_GODOT_SLOT", "Local\\CalamityGodotR50T")
    from godot_slot import run_godot  # noqa: E402
    bot = a.get("bot", "person")
    tag = a.get("tag", f"{bot}_{a.get('tele', 'on')}_{time.strftime('%H%M')}")
    args = ["--headless", "--fixed-fps", "60", "--path", str(ROOT), "res://tools/r46f/r46f_fight.tscn", "--", "--jump=1", f"--bot={bot}",
            f"--fights={a.get('fights', '10')}", f"--seed={a.get('seed', '1')}", f"--max_s={a.get('max_s', '240')}",
            f"--f2.r50_telegraphs={a.get('tele', 'on')}", f"--f2.r50_frames={a.get('frames', 'off')}", f"--f2.r50_new_attacks={a.get('new', 'off')}"]
    for k in ("hero_hp", "boss_hp", "force", "arena"):
        if k in a:
            args.append(f"--{k}={a[k]}")
    if "f2" in a:  # --f2=r49_rig_anim:on,... extra rows
        for kv in a["f2"].split(","):
            k, v = kv.split(":")
            args.append(f"--f2.{k}={v}")
    t0 = time.time()
    rr = run_godot(args, timeout_s=int(a.get("timeout", "590")))
    out = ROOT / "proofs" / "r50" / "t"
    out.mkdir(parents=True, exist_ok=True)
    (out / f"batch_{tag}.log").write_text(rr.stdout, encoding="utf-8", errors="replace")
    fights = []
    for ln in rr.stdout.splitlines():
        if ln.startswith("R46F FIGHT "):
            try:
                fights.append(json.loads(ln.split(" ", 3)[3]))
            except Exception:  # noqa: BLE001
                pass
    errs = [ln for ln in rr.stdout.splitlines() if "SCRIPT ERROR" in ln or "Parse Error" in ln]
    rows = [ln for ln in rr.stdout.splitlines() if ln.startswith("R46F ROWS")][:1]
    lines = [f"R50T BATCH {tag}: bot={bot} tele={a.get('tele', 'on')} frames={a.get('frames', 'off')} new={a.get('new', 'off')} fights={len(fights)} "
             f"exit={rr.returncode} script_errors={len(errs)} wall={int(time.time() - t0)} s  {rows[0] if rows else 'no ROWS line'}"]
    if not fights:
        lines.append("  no fights: " + rr.stdout[-600:].replace("\n", " | "))
    else:
        wins = [f for f in fights if f["result"] == "won"]
        lines.append(f"  wins {len(wins)}/{len(fights)} = {100 * len(wins) // max(1, len(fights))} %; median s {statistics.median([f['seconds'] for f in fights]):.0f}; "
                     f"boss % left (losses) {sorted(f['boss_hp_pct'] for f in fights if f['result'] != 'won')}; results {[f['result'][0] for f in fights]}")
        tot: dict[str, list[int]] = {}
        for f in fights:
            for mid, m in f.get("moves", {}).items():
                t = tot.setdefault(mid, [0, 0])
                t[0] += int(m["n"])
                t[1] += int(m["hit_him"])
        for mid in sorted(tot, key=lambda k: (k not in JUMPS, k)):
            n, h = tot[mid]
            lines.append(f"  {'JUMP ' if mid in JUMPS else '     '}{mid:14s} seen {n:3d}  hits {h:3d}  dodged {100 * max(0, n - h) // max(1, n):3d} %")
        off = sorted(float(f.get("offscreen_pct", 0)) for f in fights)
        offp = sorted(float(f.get("offscreen_play_pct", 0)) for f in fights)
        lines.append(f"  offscreen % max {off[-1]} median {statistics.median(off)}; in play (break excluded) max {offp[-1]}; tell/strike max "
                     f"{max(float(f.get('offscreen_act_pct', 0)) for f in fights)}")
        sp: dict[str, float] = {}
        reads: dict[str, int] = {}
        for f in fights:
            r = (f.get("bot") or {}).get("r50t") or {}
            for k, v in (r.get("px_f_max") or {}).items():
                sp[k] = max(sp.get(k, 0.0), float(v))
            for k, v in (r.get("reads") or {}).items():
                reads[k] = reads.get(k, 0) + int(v)
        if sp:
            jump_sp = {k: v for k, v in sp.items() if k.split(":")[0] in JUMPS + ["back_leap", "-"] or k.endswith(":position") or k.endswith(":break")}
            lines.append("  px a tick max: " + ", ".join(f"{k} {v:.1f}" for k, v in sorted(jump_sp.items(), key=lambda kv: -kv[1])))
        if reads:
            lines.append(f"  reads {reads}")
    lines += ["  ERR " + e.strip()[:200] for e in errs[:5]]
    txt = "\n".join(lines)
    (out / f"batch_{tag}.txt").write_text(txt + "\n", encoding="utf-8")
    print(txt)
    return 0 if fights and not errs else 1


if __name__ == "__main__":
    raise SystemExit(main())
