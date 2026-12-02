#!/usr/bin/env python3
"""Run 45 W (the lead 13:50: "prefer MOVING an open-sky ring within reach of a wall / overhang so a short chain carries it"): moves Snow trail hook rings by a few px, in the three places a ring lives:
  data/snow/trail_r38.json  (the `items` ring and the route's `hook` step rx / ry),  rooms/snow/chunks/trail_r38_N.tscn (the chunk-local ring item).
The moves come from `place_probe.gd --scan=1` (RingHangers.plan_for on a grid around each ring: the nearest spot whose support is a chain / arm, not a lone post). Idempotent: a ring already at its new spot is skipped.
  python tools/r45w/ring_move.py
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DATA = ROOT / "data" / "snow" / "trail_r38.json"
MOVES = [  # (old x, old y) -> (new x, new y): 20-72 px
    ((9200, -122), (9220, -122)),  # a lone 202 px mast -> an arm from the wall 20 px on
    ((8055, -110), (7995, -130)),  # a mast -> two chains from the overhang 63 px back
    ((10720, -150), (10780, -190)),  # a 217 px mast -> an arm 72 px up the wall (the ladder to the next ring gets shorter)
]


def main() -> int:
    txt = DATA.read_bytes().decode("utf-8")  # LF files: read and write the bytes, so Windows does not turn every line into CRLF
    d = json.loads(txt)
    chunks = d["chunks"]
    for (ox, oy), (nx, ny) in MOVES:
        item_old = f'"k": "ring",\n   "x": {ox}.0,\n   "y": {oy}.0'
        item_new = f'"k": "ring",\n   "x": {nx}.0,\n   "y": {ny}.0'
        hook_old = f'"rx": {ox},\n   "ry": {oy}'
        hook_new = f'"rx": {nx},\n   "ry": {ny}'
        if txt.count(item_old) == 0 and txt.count(item_new) == 1:
            print(f"ring ({ox}, {oy}) already at ({nx}, {ny})")
            continue
        assert txt.count(item_old) == 1 and txt.count(hook_old) == 1, f"ring ({ox}, {oy}): item {txt.count(item_old)} hook {txt.count(hook_old)}"
        txt = txt.replace(item_old, item_new).replace(hook_old, hook_new)
        ch = [c for c in chunks if c["x0"] <= ox < c["x1"]][0]
        p = ROOT / ch["path"].replace("res://", "")
        t = p.read_bytes().decode("utf-8")
        a = '{"k": "ring", "x": %.1f, "y": %.1f' % (ox - ch["x0"], oy)
        b = '{"k": "ring", "x": %.1f, "y": %.1f' % (nx - ch["x0"], ny)
        assert t.count(a) == 1, f"{p.name}: {a} x{t.count(a)}"
        p.write_bytes(t.replace(a, b).encode("utf-8"))
        print(f"ring ({ox}, {oy}) -> ({nx}, {ny}) in {p.name} and trail_r38.json")
    DATA.write_bytes(txt.encode("utf-8"))
    return 0


if __name__ == "__main__":
    sys.exit(main())
