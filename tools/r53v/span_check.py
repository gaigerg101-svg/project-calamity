#!/usr/bin/env python3
"""Run 53 lane V: the walk ground under a light's host: for each x, the ground y range over +-w/2 on the polyline under it (a crack or a fire must
not float or sink). python tools/r53v/span_check.py <room> <w> x x x ..."""
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from flat_spots import y_at  # noqa: E402

room, w = sys.argv[1], int(sys.argv[2])
d = json.loads((Path(__file__).resolve().parents[2] / f"data/snow/{room}_r38.json").read_text(encoding="utf-8"))
for xs in sys.argv[3:]:
    x = int(xs)
    best = None
    for pi, pl in enumerate(d["ground"]):
        ys = [y_at(pl, x + k) for k in range(-w // 2, w // 2 + 1, 2)]
        if all(v is not None for v in ys):
            best = (pi, min(ys), max(ys))
            print(f"x={x} polyline={pi} y {min(ys):.0f}..{max(ys):.0f} span={max(ys) - min(ys):.0f}")
    if best is None:
        print(f"x={x} no polyline covers +-{w // 2}")
