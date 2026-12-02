#!/usr/bin/env python3
"""Run 53 lane V: how many Snow screens have a light that lights the play layer (ANSWERS 2: >= 1 per screen), R53 LOOK off (the room's own
rd["lights"]) vs on (+ data/look_r53/snow/<room>.json "lights", the R53 FLOW-gated ones counted only with --flow).
  python tools/r53v/light_cover.py [--flow]
A screen = a 640x360 view centred 40 px over the walk ground, sampled every 160 px along every ground polyline and stage shelf; a light counts when its
centre is inside the view grown by 60 px (its pool reaches in)."""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
flow = "--flow" in sys.argv


def views(d: dict) -> list[tuple[float, float]]:
    out = []
    for pl in d.get("ground", []):
        if min(q[1] for q in pl) >= 300 and pl[-1][0] - pl[0][0] <= 500:
            continue  # a pit's floor (the route jumps it): not a screen the player stands on
        for (x0, y0), (x1, y1) in zip(pl, pl[1:]):
            x = x0
            while x < x1:
                out.append((x, y0 + (y1 - y0) * (x - x0) / max(1, x1 - x0)))
                x += 160
    for p in d.get("plats", []):
        if p[2] >= 200:
            x = p[0]
            while x < p[0] + p[2]:
                out.append((x, p[1]))
                x += 160
    return out


for room in ["trail", "falls", "ridge", "mountain", "join"]:
    d = json.loads((ROOT / f"data/snow/{room}_r38.json").read_text(encoding="utf-8"))
    base = [(float(l["x"]), float(l["y"])) for l in d.get("lights", [])]
    ov = ROOT / f"data/look_r53/snow/{room}.json"
    extra = []
    if ov.exists():
        for l in json.loads(ov.read_text(encoding="utf-8")).get("lights", []):
            if l.get("when") == "r53_flow" and not flow:
                continue
            extra.append((float(l["x"]), float(l["y"])))
    vs = views(d)
    W = float(d.get("chunks", [{}])[-1].get("x1", 640))

    def lit(ls: list) -> int:
        n = 0
        for x, y in vs:
            cx = min(max(x, 320.0), W - 320.0)
            cy = y - 40.0
            if any(abs(lx - cx) <= 380 and abs(ly - cy) <= 240 for lx, ly in ls):
                n += 1
        return n

    print(f"{room:9s} screens={len(vs):3d}  lit off={lit(base):3d} ({100 * lit(base) / max(1, len(vs)):.0f} %)  on={lit(base + extra):3d} ({100 * lit(base + extra) / max(1, len(vs)):.0f} %)  lights {len(base)} -> {len(base) + len(extra)}")

if "--gaps" in sys.argv:  # the unlit runs of screens (x from..to at the walk y), on: room lights + R53's
    room = sys.argv[sys.argv.index("--gaps") + 1]
    d = json.loads((ROOT / f"data/snow/{room}_r38.json").read_text(encoding="utf-8"))
    ls = [(float(l["x"]), float(l["y"])) for l in d.get("lights", [])]
    ov = ROOT / f"data/look_r53/snow/{room}.json"
    if ov.exists():
        ls += [(float(l["x"]), float(l["y"])) for l in json.loads(ov.read_text(encoding="utf-8")).get("lights", []) if l.get("when") != "r53_flow" or flow]
    W = float(d.get("chunks", [{}])[-1].get("x1", 640))
    run = []
    for x, y in sorted(views(d)):
        cx = min(max(x, 320.0), W - 320.0)
        if not any(abs(lx - cx) <= 380 and abs(ly - (y - 40.0)) <= 240 for lx, ly in ls):
            run.append((int(x), int(y)))
    print("unlit views:", run)
