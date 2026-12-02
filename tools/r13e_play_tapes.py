#!/usr/bin/env python3
"""Run 13 E: play upgrade tapes headless (real input through the tape) and print what the dummies took, so an upgrade is seen working in play,
not only in a unit test. Each *_on.json is compared with its *_off.json (the same tape without the upgrade).
  python tools/r13e_play_tapes.py seek shatter
"""
from __future__ import annotations

import json
import os
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from godot_slot import run_godot  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
GODOT = r"C:\Godot\Godot.exe"


def play(name: str) -> dict:
    tape = ROOT / "tests" / "tapes" / "r13e" / f"{name}.json"
    log = Path(os.environ.get("TEMP", "/tmp")) / f"r13e_play_{name}.json"
    if log.exists():
        log.unlink()
    r = run_godot(["--headless", "--path", str(ROOT), "res://rooms/combat/combat_lab.tscn", "--", f"--tape=res://tests/tapes/r13e/{name}.json",
                   f"--log={log.as_posix()}", "--quit-after-tape"], exe=GODOT, cwd=ROOT, timeout_s=150.0)
    if not log.exists():
        print(f"{name}: NO LOG (timed out {r.timed_out})")
        for ln in r.stdout.splitlines():
            if "ERROR" in ln:
                print("  !!", ln)
        return {}
    rows = json.loads(log.read_text(encoding="utf-8"))["rows"]
    last = rows[-1]
    out = {k: {"hits": v.get("hits"), "dmg": v.get("dmg")} for k, v in last.items() if isinstance(v, dict) and "hits" in v and "dmg" in v}
    hero = last.get("Combat", {})
    print(f"{name:12s} ticks {len(rows)}  dummies {out}  mana {hero.get('mana')}")
    return out


def main() -> int:
    for base in sys.argv[1:] or ["seek", "shatter"]:
        play(f"{base}_off")
        play(f"{base}_on")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
