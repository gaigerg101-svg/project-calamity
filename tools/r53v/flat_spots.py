#!/usr/bin/env python3
"""Run 53 lane V: flat spots on a Snow room's walk ground (data/snow/<room>_r38.json "ground" polylines) far from its lights, where a drawn light host
(a fire's logs, an Ichor crack) can stand without floating.
  python tools/r53v/flat_spots.py <room> [--w=36] [--tol=2] [--away=500] [--extra=x,x]   prints x, y (the walk line) per candidate."""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def y_at(pl: list, x: float):
    for (x0, y0), (x1, y1) in zip(pl, pl[1:]):
        if x0 <= x <= x1 and x1 > x0:
            return y0 + (y1 - y0) * (x - x0) / (x1 - x0)
    return None


def main() -> None:
    room = sys.argv[1]
    a = dict(s.split("=", 1) for s in sys.argv[2:] if "=" in s)
    w, tol, away = int(a.get("--w", 36)), float(a.get("--tol", 2)), float(a.get("--away", 500))
    d = json.loads((ROOT / f"data/snow/{room}_r38.json").read_text(encoding="utf-8"))
    lights = [float(l["x"]) for l in d.get("lights", [])] + [float(v) for v in a.get("--extra", "").split(",") if v]
    out = []
    for pi, pl in enumerate(d.get("ground", [])):
        x = pl[0][0] + w
        while x < pl[-1][0] - w:
            ys = [y_at(pl, x + k) for k in range(-w // 2, w // 2 + 1, 4)]
            if all(v is not None for v in ys) and max(ys) - min(ys) <= tol and all(abs(x - lx) >= away for lx in lights + [o[0] for o in out]):
                out.append((int(x), int(round(min(ys))), pi))
            x += 16
    for o in out:
        print(f"x={o[0]} y={o[1]} polyline={o[2]}")


if __name__ == "__main__":
    main()
