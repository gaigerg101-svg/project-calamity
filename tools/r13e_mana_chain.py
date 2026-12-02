#!/usr/bin/env python3
"""Run 13 lane E: play the mana chain tapes headless and print mana before and after each move of the chain.

Run:  python tools/r13e_mana_chain.py            every tape in tests/tapes/r13e
      python tools/r13e_mana_chain.py chain_a    one tape
A tape's optional "scene" key picks the room. The refill is left on: these are real play numbers.
"""
from __future__ import annotations

import json
import os
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from godot_slot import run_godot  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
TAPES = ROOT / "tests" / "tapes" / "r13e"
GODOT = r"C:\Godot\Godot.exe"
DEFAULT_SCENE = "res://rooms/combat/combat_lab.tscn"
WATCH = ("hits", "parries", "dashes", "shots")
EXTRA: list[str] = []  # --f2.row=value arguments passed on to Godot


def run(path: Path) -> None:
    tape = json.loads(path.read_text(encoding="utf-8"))
    log = Path(os.environ.get("TEMP", "/tmp")) / f"r13e_chain_{path.stem}.json"
    if log.exists():
        log.unlink()
    res = "res://" + path.relative_to(ROOT).as_posix()
    r = run_godot(["--headless", "--path", str(ROOT), tape.get("scene", DEFAULT_SCENE), "--", f"--tape={res}",
                   f"--log={log.as_posix()}", "--quit-after-tape", *tape.get("args", []), *EXTRA], exe=GODOT, cwd=ROOT, timeout_s=200.0)
    if r.timed_out or not log.exists():
        print(f"{path.stem}: NO LOG (timed out: {r.timed_out})")
        for line in r.stdout.splitlines():
            if "ERROR" in line:
                print("  !!", line)
        return
    rows = json.loads(log.read_text(encoding="utf-8"))["rows"]
    print(f"--- {path.stem}: {len(rows)} ticks")
    prev = None
    for row in rows:
        c = row.get("Combat") or row.get("HeroCombat")
        h = row.get("Hero", {})
        if c is None:
            continue
        if prev is not None:
            changed = [k for k in WATCH if c.get(k) != prev.get(k)]
            if c.get("free_dash") != prev.get("free_dash"):
                changed.append("free_dash")
            if h.get("state") != prev.get("_state") and h.get("state") in ("grapple", "pogo"):
                changed.append("state:" + h.get("state"))
            jump = abs(float(c["mana"]) - float(prev["mana"])) > 0.5
            if changed or jump:
                print(f"f{row['f']:4d} mana {prev['mana']:6.1f} -> {c['mana']:6.1f}  debt {c.get('debt', 0):5.1f}  "
                      f"{','.join(changed) or 'mana'}  state={h.get('state')} vx={h.get('vx', 0):.0f} vy={h.get('vy', 0):.0f}")
        prev = dict(c)
        prev["_state"] = h.get("state")
    if prev is not None:
        print(f"end  mana {prev['mana']:.1f}  dashes {prev.get('dashes')}  hits {prev.get('hits')}  parries {prev.get('parries')}")


def main() -> int:
    names = [a for a in sys.argv[1:] if not a.startswith("--")]
    EXTRA.extend(a for a in sys.argv[1:] if a.startswith("--"))
    paths = [TAPES / f"{n}.json" for n in names] if names else sorted(TAPES.glob("*.json"))
    for p in paths:
        run(p)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
