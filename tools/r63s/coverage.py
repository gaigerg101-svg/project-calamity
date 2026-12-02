#!/usr/bin/env python3
"""Run 63 lane S: which el63 events the game can play (named by the table's bosses / steps / moments / ambience maps or by a &"<id>" in the
sound host and R63Sfx) and which are made but not wired.

  python tools/r63s/coverage.py
"""
from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def main() -> int:
    d = json.loads((ROOT / "data" / "audio" / "r63_sfx.json").read_text(encoding="utf-8"))
    ev = set(d["events"])
    used: set = set()

    def walk(o: object) -> None:
        if isinstance(o, str):
            if o in ev:
                used.add(o)
        elif isinstance(o, dict):
            for v in o.values():
                walk(v)
        elif isinstance(o, list):
            for v in o:
                walk(v)

    for k in ("bosses", "steps", "moments", "ambience", "tiers"):
        walk(d.get(k))
    code = "".join((ROOT / p).read_text(encoding="utf-8") for p in ("game/audio/r60/r60_sfx_host.gd", "game/audio/r63/r63_sfx.gd"))
    for e in ev:
        if '&"%s"' % e in code:
            used.add(e)
    print(f"wired {len(used)} of {len(ev)}")
    print("not wired:", ", ".join(sorted(ev - used)))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
