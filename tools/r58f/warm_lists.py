#!/usr/bin/env python3
"""Run 58 F: THE WARM LIST, one command: every place of BEGIN's route visited by JUMP TO (tools/r58f/start_probe.gd --harvest), every
file resource its scene uses written down, and the route's order (which scene comes after which). R58Warm (game/world/r58/flow/r58_warm.gd)
reads it: a while after a place starts, the NEXT place's resources load on worker threads and stay held through the cut, so the next
room's _ready finds its bands, props, lights and enemies in the cache instead of reading them inside the cut's frame.

  python tools/r58f/warm_lists.py [--timeout=560] [--also=r58_tutorial]   -> data/flow/r58f_warm.json (--also: the route again with that row ON; next lists both) (and prints per scene: resources, already shared)
"""
from __future__ import annotations

import json
import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ROUTE = ["home", "town", "yard", "evening", "two_weeks", "road", "forest_edge", "deep_start", "sapheart", "climb_out", "snow_s1", "snow_s3",
         "snow_s4", "snow_s6", "snow_boss46", "snow_ribgate", "wasteland_w1", "wasteland_r57", "cairnspire"]
NEVER = ("res://rooms/finale/",)
EXTRA = {"res://rooms/boss/forest_boss.tscn": ["res://assets/bosses/r36_serpent/r58_heads_packed.png", "res://data/bosses/r58_serpent_head.json"]}  # lane B (14:05): R58 BOSS STANDARD's Serpent loads these in its _ready  # the Hall and Desire's places are never opened by a tool (captures stop at the Hall's gate)


def harvest(label: str, rows: list[str], timeout: str) -> list[dict]:
    out_json = ROOT / "proofs" / os.environ.get("CALAMITY_RUN_DIR", "r58") / "f" / f"start_{label}.json"
    r = subprocess.run([sys.executable, str(ROOT / "tools" / "r58f" / "start_probe.py"), f"--spots={','.join(ROUTE)}", "--once=1", f"--label={label}",
                        "--frames=90", f"--timeout={timeout}", "--harvest=1"] + [f"--f2.{x}=on" for x in rows], cwd=ROOT, capture_output=True, text=True)
    print(label, " | ".join(ln for ln in r.stdout.splitlines() if "rc " in ln or "ERROR" in ln))
    return json.loads(out_json.read_text(encoding="utf-8"))["results"]


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    variants = [("warm_harvest", [])] + [(f"warm_harvest_{x}", [x]) for x in args.get("also", "").split(",") if x]  # --also=r58_tutorial: the route with that row ON too
    scenes: dict[str, list[str]] = {}
    nxt: dict[str, list[str]] = {}
    for label, rows in variants:
        order: list[str] = []
        for res in harvest(label, rows, args.get("timeout", "560")):
            sp = res.get("harvest_scene") or res.get("scene", "")
            if not sp or sp.startswith(NEVER):
                continue
            paths = sorted(set(p for p in res.get("harvest", []) if p.startswith("res://") and not p.startswith(NEVER)))
            scenes[sp] = sorted(set(scenes.get(sp, [])) | set(paths))
            if not order or order[-1] != sp:
                order.append(sp)
        for i in range(len(order) - 1):
            lst = nxt.setdefault(order[i], [])
            if order[i + 1] not in lst:
                lst.append(order[i + 1])
    data = {"_about": "Run 58 F (tools/r58f/warm_lists.py): per scene of BEGIN's route, the file resources its tree uses; `next`: the scene(s) after it (one per row variant: --also). Read by R58Warm. `extra`: files a row loads that the harvest (rows at their defaults) never saw, asked by their owners (lane B: R58 BOSS STANDARD's Serpent heads).",
            "scenes": scenes, "next": nxt, "extra": EXTRA}
    dst = ROOT / "data" / "flow" / "r58f_warm.json"
    dst.parent.mkdir(parents=True, exist_ok=True)
    dst.write_text(json.dumps(data, indent=1), encoding="utf-8")
    for sp, n in nxt.items():
        print(f"{sp}: {len(scenes[sp])} files -> {', '.join(n)}")
    print("written", dst)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
