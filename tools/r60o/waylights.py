#!/usr/bin/env python3
"""Run 60 O: data/story/r60_waylights.json from a film's path notes (tools/r60o/probe.gd "path" events: his feet every 20 ticks on a floor in
forest:s0-s3). A point every --step px of walked x (default 110), the wisp --up px over his feet (default 22).

  python tools/r60o/waylights.py <film dir with events.jsonl> [--rooms=s0,s1,s2,s3] [--step=110] [--up=22]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def main(argv: list[str]) -> int:
    a = dict(x[2:].split("=", 1) for x in argv if x.startswith("--") and "=" in x)
    film = Path([x for x in argv if not x.startswith("--")][0])
    rooms = set(("forest:" + r) for r in a.get("rooms", "s0,s1,s2,s3").split(","))
    step = float(a.get("step", "110"))
    up = float(a.get("up", "22"))
    pts: list[list[int]] = []
    last: tuple[float, float] | None = None
    for ln in (film / "events.jsonl").read_text(encoding="utf-8").splitlines():
        e = json.loads(ln)
        if e.get("ev") != "path" or e.get("ctx") not in rooms:
            continue
        x, y = float(e["x"]), float(e["y"])
        if last is None or abs(x - last[0]) >= step or abs(y - last[1]) >= 60:
            pts.append([round(x), round(y - up)])
            last = (x, y)
    out = {"_about": "Run 60 O (STORY > R60 OPENING): the Forest's way-lights (rooms/story/r60/r60_goal.gd), world points from a person film's walked route (%s, %s); written by tools/r60o/waylights.py" % (film.name, ",".join(sorted(rooms))), "points": pts}
    p = ROOT / "data" / "story" / "r60_waylights.json"
    p.write_text(json.dumps(out, indent=1) + "\n", encoding="utf-8")
    print(len(pts), "points ->", p)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
