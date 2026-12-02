#!/usr/bin/env python3
"""Run a Bridge tape headless in a scene and print the hero, the camera and every other watched node (a boss) when its state changes
(tape authoring aid for the world tapes, Night 02 lane B; tools/tape_probe.py prints the hero only).

  CALAMITY_GODOT_SLOT='Local\\CalamityGodotLaneB' python tools/boss_art/tape_trace.py tests/tapes/final/b_golem.json \
      --scene res://rooms/boss/golem_arena.tscn --node Golem [--every 60]
"""
from __future__ import annotations

import argparse
import json
import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(ROOT / "tools"))
from godot_slot import run_godot  # noqa: E402

GODOT = r"C:\Godot\Godot.exe"


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("tape")
    ap.add_argument("--scene", required=True)
    ap.add_argument("--node", default="", help="the other watched node to print (Golem, Desire)")
    ap.add_argument("--every", type=int, default=0)
    ap.add_argument("--timeout", type=float, default=300.0)
    a = ap.parse_args()
    log = Path(os.environ.get("TEMP", "/tmp")) / "tape_trace_log.json"
    if log.exists():
        log.unlink()
    tape = "res://" + Path(a.tape).as_posix()
    r = run_godot(["--headless", "--path", str(ROOT), a.scene, "--", f"--tape={tape}", f"--log={log.as_posix()}", "--quit-after-tape"],
                  exe=GODOT, cwd=ROOT, timeout_s=a.timeout)
    if r.timed_out:
        raise SystemExit("tape_trace: TIMEOUT, Godot was killed")
    for ln in [ln for ln in r.stdout.splitlines() if "ERROR" in ln or "SCRIPT" in ln][:10]:
        print("!!", ln)
    rows = json.loads(log.read_text(encoding="utf-8"))["rows"]
    last_h = last_b = None
    for row in rows:
        h = row["Hero"]
        b = row.get(a.node, {}) if a.node else {}
        kh, kb = (h["state"], h["hp"]), (b.get("state"), b.get("atk"), b.get("stop"), b.get("fist"), b.get("hp"), b.get("shield"), b.get("phase"))
        every = a.every and row["f"] % a.every == 0
        if kh != last_h or kb != last_b or every:
            cam = row.get("Camera", {})
            extra = f" | {a.node}: {b.get('state')} atk={b.get('atk')} hp={b.get('hp')} x={b.get('x')} stop={b.get('stop')} fist={b.get('fist')} hold={b.get('hold')} phase={b.get('phase')} shield={b.get('shield')} win={b.get('win')} y={b.get('y')}" if b else ""
            print(f"f{row['f']:5d} hero {h['state']:8s} x={h['x']:7.1f} y={h['y']:6.1f} hp={h['hp']}{extra} | cam x={cam.get('x')}")
        last_h, last_b = kh, kb
    print(f"{len(rows)} rows")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
