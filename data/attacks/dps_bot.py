#!/usr/bin/env python3
"""The type DPS bot (night doc 12.3): one input tape per weapon type, replayed headless through Bridge in the combat lab
against a straw dummy with a huge pool, damage read back from the Bridge log.

    python data/attacks/dps_bot.py --write            # (re)write tests/tapes/combat/dps_<type>_<mode>.json
    python data/attacks/dps_bot.py --run              # replay every tape (headless, --fixed-fps 60) and print the table
    python data/attacks/dps_bot.py --run --type sagitta --mode ideal
    python data/attacks/dps_bot.py --search           # try cadences per type and print each one (how the cadences were picked)
    python data/attacks/dps_bot.py --run --md docs/design/TYPES_BALANCE_table.md

A tape is 3600 frames (60 s). "ideal" puts the dummy at the type's best range, "outside" at a range where the type is weak.
The cadence (frames between presses) is the one number per type that a fixed tape needs; --search lists the alternatives.
The same tape files are replayed by tests/combat_balance_test.gd, but only as a WINDOW (10 s of the ideal tapes, 5 s of the
outside tapes): gdUnit ticks physics in real time and Engine.time_scale did not speed it up. The 60 s numbers in
docs/design/TYPES_BALANCE.md come only from this script's --run (Bridge replay), not from the gate.
"""
from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
TAPES = ROOT / "tests" / "tapes" / "combat"
GODOT = r"C:\Godot\Godot.exe"
LENGTH = 3600
HERO_X = 60
FLOOR_Y = 320

# distance from the hero's feet to the dummy's feet (px). The dummy body is 18 px wide.
RANGE = {
    "ferrum": {"ideal": 36, "outside": 120},      # the blade reaches about 42 px; 120 px is out of reach
    "sagitta": {"ideal": 260, "outside": 18, "charge": 260},     # a long shot; point blank (the arrow leaves 12 px in front) is weak
    "arcanum": {"ideal": 180, "outside": 340},    # a bolt flies 288 px; 340 px is out of range
    "umbra": {"ideal": 16, "outside": 48},        # Day 01 C2: the daggers reach 27 px (point blank); at 48 px a sword still reaches
}
# Day 01: HOLD = REPEAT. Every "ideal" / "outside" bot simply holds attack for the whole tape (what a player does now); the
# Sagitta "charge" row is the playtest option "Bow: hold to charge" (bow_hold_to_charge) with the Night 01 draw-and-release loop.
HOLD_MODES = ("ideal", "outside")
# frames between presses per type, chosen with --search (see TYPES_BALANCE.md). The dummy FOLLOWS the hero at the range above
# (tape key "follow"), so slash 3's lunge cannot walk the hero through it: the bot measures one fixed range.
CADENCE = {"ferrum": 8, "sagitta": 38, "arcanum": 38, "umbra": 11}  # Night 01 press cadences (--search; the Sagitta charge row still uses 38)


def holds_for(kind: str, period: int, mode: str = "ideal") -> dict[str, list[list[int]]]:
    """The input holds of one type's bot over LENGTH frames."""
    att: list[list[int]] = []
    t = 20
    if mode in HOLD_MODES:
        return {"attack_a": [[t, LENGTH - 2]]}  # held from frame 20 to the end: the repeat does the rest
    while t + 4 < LENGTH:
        if kind == "ferrum":
            att.append([t, t + 2])           # a mash: 3 f down every `period` f chains slash 1-2-3 and starts over
        elif kind == "sagitta":
            att.append([t, t + 21])          # held 22 f: 18 f of draw, then the release fires the full-draw arrow
        else:
            att.append([t, t + 1])           # one bolt (alternating hands)
        t += period
    return {"attack_a": att}


def tape_for(kind: str, mode: str, period: int | None = None) -> dict:
    d = RANGE[kind][mode]
    return {
        "name": f"dps_{kind}_{mode}", "length": LENGTH, "spawn": [HERO_X, FLOOR_Y], "facing": 1, "turret": False,
        "slot_a": kind, "walker": False, "dummy_hp": 100000000, "straw_a_x": HERO_X + d, "straw_b_x": 1500, "follow": d,
        "no_ui": True, "holds": holds_for(kind, period or CADENCE[kind], mode),
        **({"options": {"bow_hold_to_charge": True}} if mode == "charge" else {}),
        # Arcanum starts with an EMPTY pool: the table compares SUSTAINED damage (a held button would otherwise open with a
        # 10-bolt burst that dominates a short window; the burst is the small pool's upside, listed in TYPES_BALANCE.md)
        **({"mana": 0} if kind == "arcanum" else {}),
    }


def write_tapes() -> None:
    TAPES.mkdir(parents=True, exist_ok=True)
    for kind in RANGE:
        for mode in RANGE[kind]:
            p = TAPES / f"dps_{kind}_{mode}.json"
            p.write_bytes((json.dumps(tape_for(kind, mode)) + "\n").encode("utf-8"))
            print("wrote", p.relative_to(ROOT))


def run_tape(tape_path: Path, log_path: Path) -> dict:
    """Replay one tape headless (uncapped: --fixed-fps) and return the dummy's totals."""
    sys.path.insert(0, str(ROOT / "tools"))
    from godot_slot import run_godot  # noqa: E402
    if log_path.exists():
        log_path.unlink()
    rel = "res://" + tape_path.relative_to(ROOT).as_posix()
    r = run_godot(["--headless", "--fixed-fps", "60", "--path", str(ROOT), "res://rooms/combat/combat_lab.tscn", "--",
                   f"--tape={rel}", f"--log={log_path.as_posix()}", "--quit-after-tape"],
                  exe=GODOT, cwd=ROOT, timeout_s=900)  # THE one Godot slot, hard kill timeout
    if r.timed_out:
        raise SystemExit("dps_bot: TIMEOUT, Godot was killed")
    errs = [ln for ln in r.stdout.splitlines() if "SCRIPT ERROR" in ln]
    rows = json.loads(log_path.read_text(encoding="utf-8"))["rows"]
    last = rows[-1]
    straw = last.get("StrawA", {})
    combat = last.get("Combat", last.get("Hero", {}))
    return {"frames": len(rows), "damage": int(straw.get("dmg", 0)), "hits": int(straw.get("hits", 0)),
            "shots": int(combat.get("shots", 0)) if isinstance(combat, dict) else 0, "errors": errs[:3]}


def table(results: list[dict]) -> str:
    lines = ["| type | range | dummy px away | hits | damage in 60 s | DPS |", "|---|---|---|---|---|---|"]
    for r in results:
        lines.append(f"| {r['type']} | {r['mode']} | {RANGE[r['type']][r['mode']]} | {r['hits']} | {r['damage']} | {r['damage'] / (r['frames'] / 60.0):.2f} |")
    return "\n".join(lines)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--write", action="store_true")
    ap.add_argument("--run", action="store_true")
    ap.add_argument("--search", action="store_true")
    ap.add_argument("--type", choices=sorted(RANGE))
    ap.add_argument("--mode", choices=["ideal", "outside", "charge"])
    ap.add_argument("--md")
    a = ap.parse_args()
    if a.write:
        write_tapes()
    tmp = Path(os.environ.get("TEMP", "/tmp"))
    results: list[dict] = []
    if a.search:
        grid = {"ferrum": [6, 8, 10, 12], "sagitta": [38, 40, 44, 48], "arcanum": [24, 30, 38, 46, 56], "umbra": [11, 12, 14]}
        for kind in ([a.type] if a.type else sorted(RANGE)):
            for per in grid[kind]:
                p = tmp / f"dps_search_{kind}_{per}.json"
                p.write_text(json.dumps(tape_for(kind, "ideal", per)), encoding="utf-8")
                # run_tape wants a path under the project for the res:// URL: copy it in
                q = TAPES / f"_search_{kind}_{per}.json"
                q.write_text(p.read_text(encoding="utf-8"), encoding="utf-8")
                try:
                    r = run_tape(q, tmp / "dps_log.json")
                finally:
                    q.unlink(missing_ok=True)
                print(f"{kind:8s} period {per:3d}: damage {r['damage']:5d}  DPS {r['damage'] / 60.0:5.2f}  hits {r['hits']}  shots {r['shots']} {r['errors']}")
        return 0
    if a.run:
        for kind in ([a.type] if a.type else sorted(RANGE)):
            for mode in ([a.mode] if a.mode else list(RANGE[kind])):
                p = TAPES / f"dps_{kind}_{mode}.json"
                r = run_tape(p, tmp / f"dps_{kind}_{mode}_log.json")
                r.update(type=kind, mode=mode)
                results.append(r)
                print(f"{kind:8s} {mode:8s}: damage {r['damage']:5d}  DPS {r['damage'] / (r['frames'] / 60.0):5.2f}  hits {r['hits']:4d}  frames {r['frames']} {r['errors']}")
        out = table(results)
        print(out)
        if a.md:
            Path(a.md).write_bytes((out + "\n").encode("utf-8"))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
