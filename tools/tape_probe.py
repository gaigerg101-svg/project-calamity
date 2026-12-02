#!/usr/bin/env python3
"""Run a Bridge tape headless and print the hero's state changes (tape authoring aid).

Run:  python tools/tape_probe.py tests/tapes/lab_tour.json [--scene res://...] [--every 30]
"""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path

from godot_slot import run_godot

ROOT = Path(__file__).resolve().parent.parent
GODOT = r"C:\Godot\Godot.exe"


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("tape")
    ap.add_argument("--scene", default="res://rooms/test/movement_lab.tscn")
    ap.add_argument("--every", type=int, default=0)
    ap.add_argument("--timeout", type=float, default=300.0, help="hard limit in seconds; Godot and its children are killed when it expires")
    a = ap.parse_args()
    log = Path(os.environ.get("TEMP", "/tmp")) / "tape_probe_log.json"
    if log.exists():
        log.unlink()
    tape = "res://" + Path(a.tape).as_posix()
    r = run_godot(["--headless", "--path", str(ROOT), a.scene, "--", f"--tape={tape}",
                   f"--log={log.as_posix()}", "--quit-after-tape"], exe=GODOT, cwd=ROOT, timeout_s=a.timeout)  # THE one Godot slot
    if r.timed_out:
        raise SystemExit("tape_probe: TIMEOUT, Godot was killed")
    errs = [ln for ln in r.stdout.splitlines() if "ERROR" in ln or "SCRIPT" in ln]
    for e in errs[:10]:
        print("!!", e)
    rows = json.loads(log.read_text(encoding="utf-8"))["rows"]
    last = None
    for row in rows:
        h = row["Hero"]
        key = (h["state"], h["hp"])
        if key != last or (a.every and row["f"] % a.every == 0):
            print(f"f{row['f']:5d} {h['state']:9s} x={h['x']:8.1f} y={h['y']:7.1f} vx={h['vx']:7.1f} vy={h['vy']:7.1f} hp={h['hp']} floor={int(h['floor'])}")
        last = key
    print(f"{len(rows)} rows")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
