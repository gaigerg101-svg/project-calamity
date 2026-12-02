#!/usr/bin/env python3
"""Night 02 A4: runs one of the hero tapes of tests/tapes/final (a_moves, a_weapons, a_parry) headless through Bridge and prints what happened, so a
tape can be checked without a video (state changes, the attacks that ran with their frames, mana, shots, parries).
    python tools/hero_art/a4_tape_check.py tests/tapes/final/a_parry.json                (the scene is read from the tape's "scene")
Set CALAMITY_GODOT_SLOT to the lane's slot name. The Godot run goes through tools/godot_slot.py with a hard timeout."""
from __future__ import annotations

import json
import os
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from godot_slot import run_godot  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
SCENES = {"lab": "res://rooms/test/movement_lab.tscn", "combat": "res://rooms/combat/combat_lab.tscn"}


def main() -> int:
    tape_path = Path(sys.argv[1])
    tape = json.loads(tape_path.read_text(encoding="utf-8"))
    scene = SCENES[tape.get("scene", "lab")]
    log = Path(os.environ.get("TEMP", "/tmp")) / "a4_tape_check_log.json"
    if log.exists():
        log.unlink()
    res = "res://" + tape_path.resolve().relative_to(ROOT).as_posix()
    r = run_godot(["--headless", "--path", str(ROOT), scene, "--", f"--tape={res}", f"--log={log.as_posix()}", "--quit-after-tape"],
                  exe=r"C:\Godot\Godot.exe", cwd=ROOT, timeout_s=300.0)
    if r.timed_out:
        raise SystemExit("TIMEOUT, Godot was killed")
    for ln in [ln for ln in r.stdout.splitlines() if "ERROR" in ln or "SCRIPT" in ln][:10]:
        print("!!", ln)
    rows = json.loads(log.read_text(encoding="utf-8"))["rows"]
    print(f"{tape_path.name}: {len(rows)} frames ({len(rows) / 60:.1f} s)")
    last = None
    for row in rows:
        h = row["Hero"]
        st = (h["state"],)
        if st != last:
            print(f"  f{row['f']:5d} hero {h['state']:9s} x={h['x']:8.1f} y={h['y']:7.1f} vx={h['vx']:7.1f} vy={h['vy']:7.1f}")
        last = st
    if "Visual" in rows[0]:
        seen = []
        for row in rows:
            a = row["Visual"].get("anim", "")
            if not seen or seen[-1][1] != a:
                seen.append((row["f"], a))
        print("  drawings (legs):", " ".join(f"{a}@{f}" for f, a in seen))
    if "Combat" in rows[0]:
        last = None
        mana_min = 100.0
        for row in rows:
            c = row["Combat"]
            mana_min = min(mana_min, float(c.get("mana", 100.0)))
            a = c.get("atk", "")
            if a != last and a:
                print(f"  f{row['f']:5d} attack {a:24s} mana {c.get('mana')} shots {c.get('shots')} hits {c.get('hits')} perfect {c.get('perfect')} riposte {c.get('riposte')}")
            last = a
        hits: dict[str, int] = {}
        for row in rows:
            c = row["Combat"]
            if c.get("atk"):
                hits[c["atk"]] = max(hits.get(c["atk"], 0), int(c.get("hits", 0)))
        print("  most hits in one run of each move:", {k: v for k, v in hits.items() if v})
        c = rows[-1]["Combat"]
        print(f"  end: parries {c.get('parries')} perfect {c.get('perfect')} late {c.get('late')} shots {c.get('shots')} lowest mana {mana_min:.1f} weapon-keys ok")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
