#!/usr/bin/env python3
"""Run 24 lane B (item 2): the joins probe over every join of BEGIN's chain (tools/r24/b_joins.gd), windowed, real scene changes.

  python tools/r24/b_joins.py                  every join, 3 runs each
  python tools/r24/b_joins.py --runs=6 --join=yard>gallery,loft>hall
Prints one line per join and writes proofs/r24/b/joins_<label>.json. Exit 1 when a join has a frame over 0.6 s or the hero stuck.
Capped at 290 s of wall time (the capture rule). Needs CALAMITY_GODOT_SLOT / CALAMITY_RUN_DIR set by the caller.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from godot_slot import run_godot  # noqa: E402


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    extra = [f"--runs={args.get('runs', '3')}", f"--join={args.get('join', 'all')}"]
    r = run_godot(["--path", str(ROOT), "--resolution", "640x360", "--windowed", "--audio-driver", "Dummy",
                   "res://tools/r24/b_joins.tscn", "--"] + extra, timeout_s=290)
    got = None
    for line in r.stdout.splitlines():
        if line.startswith("JOIN_RUN") and '"ok":false' in line.replace(" ", ""):
            print(line)
        if line.startswith("JOIN_RESULT"):
            got = json.loads(line.split(" ", 1)[1])
        if "SCRIPT ERROR" in line:
            print(line)
    if got is None:
        print(r.stdout[-3000:])
        print(f"NO RESULT (timed out: {r.timed_out})")
        return 1
    for j, b in got["joins"].items():
        print(f"{j:22s} {b['runs'] - b['fails']}/{b['runs']} ok, worst frame {b['worst_ms']:.0f} ms, stuck {b['stuck']}, card {b['card']}/{b['runs']}, speed in >= {b['speed_in_min']:.0f}, veil {b.get('veil', False)}, full ink {b.get('full_ink_ms', 0):.0f} ms")
    out = ROOT / "proofs" / "r24" / "b"
    out.mkdir(parents=True, exist_ok=True)
    (out / f"joins_{args.get('label', 'last')}.json").write_text(json.dumps(got, indent=1))
    return 1 if got["fails"] else 0


if __name__ == "__main__":
    sys.exit(main())
