#!/usr/bin/env python3
"""slide_by_clip (Run 11 A7): the boot slide of pops.py split by clip (an attack drawing held over two ticks on the floor: how far its
lowest boot row moved in the world), so the running special's own drawings can be told from the charge drawing before it.

    python -I tools/pixellab/pops/slide_by_clip.py proofs/r11/a/pops/after1
"""
from __future__ import annotations

import json
import sys
from collections import defaultdict
from pathlib import Path


def main() -> int:
    for p in sorted(Path(sys.argv[1]).glob("*.json")):
        d = json.loads(p.read_text(encoding="utf-8"))
        rows = d["rows"]
        per: dict[str, list[float]] = defaultdict(list)
        for a, b in zip(rows, rows[1:]):
            if a["st"] == "attack" and b["st"] == "attack" and a["fl"] and b["fl"] and a["anim"] == b["anim"] and a["fr"] == b["fr"] and "bx" in a and a["face"] == b["face"]:
                per[a["anim"]].append(abs((b["x"] + b["face"] * b["bx"]) - (a["x"] + a["face"] * a["bx"])))
        print(d["name"], {k: (round(sum(v) / len(v), 2), len(v)) for k, v in per.items()})
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
