#!/usr/bin/env python3
"""Run 51 lane T: a balance batch at REAL damage (never god mode) through tools/r46f/r46f_fight.tscn (the den by JUMP TO), on paired seeds.
(From tools/r50t/batch.py: adds --seeds=a-b, the R51 rows, a jsonl of every fight so chunks add up, and --sum to add chunks.)

  python tools/r51t/batch.py --bot=person --seeds=1-20 --strings=on [--transitions=off] [--fixes=off] [--max_s=240] [--timeout=590] [--tag=name]
                             [--f2=row:on,row:off] [--boss_hp=n]
  python tools/r51t/batch.py --sum=tagA,tagB,tagC [--out=name]      (adds the chunks' fights: wins, dodges, ride share)

Every R50 row is ON (shipped), R51 STRINGS from --strings, the other R51 rows OFF unless given. One Godot process per call (a 20-fight chunk is
~8 min: keep every call under 10 min). Writes proofs/r51/t/batch_<tag>.jsonl (one fight a line) and .txt (the block below), the runner's log as .log.
Environment: CALAMITY_RUN_DIR / CALAMITY_USER_TAG / CALAMITY_GODOT_SLOT (lane T's when missing).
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
OUT = ROOT / "proofs" / "r51" / "t"
JUMPS = ["line_pounce", "flame_pounce", "wall_launch", "chain_dive", "bounce_ball"]


def summarize(tag: str, fights: list[dict], head: str) -> list[str]:
    lines = [head]
    if not fights:
        return lines + ["  no fights"]
    wins = [f for f in fights if f["result"] == "won"]
    lines.append(f"  wins {len(wins)}/{len(fights)} = {100 * len(wins) // max(1, len(fights))} %; median s {statistics.median([f['seconds'] for f in fights]):.0f}; "
                 f"boss % left (losses) median {statistics.median([f['boss_hp_pct'] for f in fights if f['result'] != 'won'] or [0])}; "
                 f"results {''.join(f['result'][0] for f in fights)}")
    tot: dict[str, list[int]] = {}
    for f in fights:
        for mid, m in f.get("moves", {}).items():
            t = tot.setdefault(mid, [0, 0])
            t[0] += int(m["n"])
            t[1] += int(m["hit_him"])
    for mid in sorted(tot, key=lambda k: (k not in JUMPS, k)):
        n, h = tot[mid]
        lines.append(f"  {'JUMP ' if mid in JUMPS else '     '}{mid:16s} seen {n:4d}  hits {h:4d}  dodged {100 * max(0, n - h) // max(1, n):3d} %")
    st: dict[str, int] = {}
    for f in fights:
        for k, v in (f.get("stats") or {}).items():
            if isinstance(v, (int, float)):
                st[k] = st.get(k, 0) + int(v)
    lines.append("  stats (sum): " + ", ".join(f"{k} {v}" for k, v in sorted(st.items())))
    dmg: dict[str, int] = {}
    for f in fights:
        for k, v in ((f.get("bot") or {}).get("dmg_by") or {}).items():
            dmg[k] = dmg.get(k, 0) + int(v)
    if dmg:
        total = max(1, sum(dmg.values()))
        ride = sum(v for k, v in dmg.items() if k.startswith("ridden"))
        lines.append(f"  the hero's damage: {total}; on the ride {100 * ride // total} %; by state: "
                     + ", ".join(f"{k} {100 * v // total}%" for k, v in sorted(dmg.items(), key=lambda kv: -kv[1])[:8]))
    win: dict[str, list[int]] = {}
    lens: dict[str, int] = {}
    for f in fights:
        mv = f.get("_moves") or []
        for i, m in enumerate(mv):
            if m.get("fin") and i + 1 < len(mv) and int(mv[i + 1].get("fight", 0)) == int(m.get("fight", 0)) and "rec_t" in m and "pos_t" in mv[i + 1]:
                win.setdefault(f"P{m.get('phase')}", []).append(int(mv[i + 1]["pos_t"]) - int(m["rec_t"]))
        by: dict[int, int] = {}
        for m in mv:
            if "tell_t" in m:
                by[int(m.get("chain", 0))] = by.get(int(m.get("chain", 0)), 0) + 1
        ph_of: dict[int, int] = {int(m.get("chain", 0)): int(m.get("phase", 1)) for m in mv}
        for c, n in by.items():
            k = f"P{ph_of.get(c, 1)}:{n}"
            lens[k] = lens.get(k, 0) + 1
    if win:
        lines.append("  window after a string's last move (its recovery start -> the next move's position), ticks: " + "; ".join(
            f"{k} n={len(v)} min {min(v)} median {statistics.median(v)}" for k, v in sorted(win.items())))
    if lens:
        lines.append("  string lengths (attacks told) per phase: " + ", ".join(f"{k} x{v}" for k, v in sorted(lens.items())))
    hl = [int(f.get("hero_hp_lost", 0)) for f in fights]
    lines.append(f"  hero hp lost a fight: median {statistics.median(hl)}; chains a fight median {statistics.median([int(f.get('chains', 0)) for f in fights])}")
    return lines


def main() -> int:
    a = dict(x[2:].split("=", 1) for x in sys.argv[1:] if x.startswith("--") and "=" in x)
    OUT.mkdir(parents=True, exist_ok=True)
    if "sum" in a:
        fights: list[dict] = []
        for t in a["sum"].split(","):
            p = OUT / f"batch_{t}.jsonl"
            fights += [json.loads(ln) for ln in p.read_text(encoding="utf-8").splitlines() if ln.strip()]
        name = a.get("out", "sum_" + a["sum"].replace(",", "+"))
        lines = summarize(name, fights, f"R51T SUM {name}: {len(fights)} fights from {a['sum']}")
        (OUT / f"batch_{name}.txt").write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")
        print("\n".join(lines))
        return 0
    os.environ.setdefault("CALAMITY_RUN_DIR", "r51")
    os.environ.setdefault("CALAMITY_USER_TAG", "calamity-demo-3-r51t")
    os.environ.setdefault("CALAMITY_GODOT_SLOT", "Local\\CalamityGodotR51T")
    from godot_slot import run_godot  # noqa: E402
    bot = a.get("bot", "person")
    s0, s1 = (int(x) for x in a.get("seeds", "1-10").split("-"))
    strings = a.get("strings", "on")
    tag = a.get("tag", f"{bot}_{strings}_{s0}-{s1}_{time.strftime('%H%M')}")
    # the runner through the strings probe (tools/r51t/string_probe.tscn: the same fights, every runner flag passed through, plus one line per move)
    moves_p = OUT / f"batch_{tag}_moves.jsonl"
    args = ["--headless", "--fixed-fps", "60", "--path", str(ROOT), "res://tools/r51t/string_probe.tscn", "--", "--jump=1", f"--bot={bot}",
            f"--probe_out={moves_p.as_posix()}",
            f"--fights={s1 - s0 + 1}", f"--seed={s0}", f"--max_s={a.get('max_s', '240')}",
            "--f2.r50_telegraphs=on", "--f2.r50_frames=on", "--f2.r50_new_attacks=on", f"--f2.r51_strings={strings}",
            f"--f2.r51_transitions={a.get('transitions', 'off')}", f"--f2.r51_fixes={a.get('fixes', 'off')}"]
    for k in ("hero_hp", "boss_hp", "arena"):
        if k in a:
            args.append(f"--{k}={a[k]}")
    if "f2" in a:
        for kv in a["f2"].split(","):
            k, v = kv.split(":")
            args.append(f"--f2.{k}={v}")
    t0 = time.time()
    rr = run_godot(args, timeout_s=int(a.get("timeout", "590")))
    (OUT / f"batch_{tag}.log").write_text(rr.stdout, encoding="utf-8", errors="replace", newline="\n")
    fights = []
    for ln in rr.stdout.splitlines():
        if ln.startswith("R46F FIGHT "):
            try:
                f = json.loads(ln.split(" ", 3)[3])
                f["seed"] = s0 + int(ln.split(" ")[2]) - 1
                fights.append(f)
            except Exception:  # noqa: BLE001
                pass
    allm = [json.loads(ln) for ln in moves_p.read_text(encoding="utf-8").splitlines() if ln.strip()] if moves_p.exists() else []
    for i, f in enumerate(fights):
        f["_moves"] = [m for m in allm if int(m.get("fight", 0)) == i + 1]
    (OUT / f"batch_{tag}.jsonl").write_text("".join(json.dumps(f) + "\n" for f in fights), encoding="utf-8", newline="\n")
    errs = [ln for ln in rr.stdout.splitlines() if "SCRIPT ERROR" in ln or "Parse Error" in ln]
    rows = [ln for ln in rr.stdout.splitlines() if ln.startswith("R46F ROWS")][:1]
    head = (f"R51T BATCH {tag}: bot={bot} seeds={s0}-{s1} strings={strings} fights={len(fights)} exit={rr.returncode} script_errors={len(errs)} "
            f"wall={int(time.time() - t0)} s  {rows[0] if rows else 'no ROWS line'}")
    lines = summarize(tag, fights, head) + ["  ERR " + e.strip()[:200] for e in errs[:5]]
    (OUT / f"batch_{tag}.txt").write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")
    print("\n".join(lines))
    return 0 if fights and not errs else 1


if __name__ == "__main__":
    raise SystemExit(main())
