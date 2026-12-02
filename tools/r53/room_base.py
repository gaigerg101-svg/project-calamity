#!/usr/bin/env python3
"""Run 53 lead (REDTEAM 8): the per-room worst frame at step 0, from two observer walks of each Snow beat (capture-free, --nocap=1).

  python tools/r53/room_base.py [--beats=snow_s1,snow_s3,snow_s6] [--walks=2] [--max=280]

Writes tools/r53/room_base.json {room: worst ms over the walks (the higher of the two)} and tools/r53/room_base_walks.json (each walk's table).
A room later fails only when worse on 2 of 2 walks beyond +15 % (lane_check_r53.py --observe= warns once per walk).
"""
from __future__ import annotations

import json
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def worst_of(audit: Path) -> dict:
    w: dict = {}
    for ln in audit.read_text(encoding="utf-8", errors="replace").splitlines():
        try:
            r = json.loads(ln)
        except json.JSONDecodeError:
            continue
        if r.get("k") == "hitch":
            room = str(r.get("room", "?"))
            w[room] = max(w.get(room, 0.0), float(r.get("ms", 0)))
    return w


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    beats = args.get("beats", "snow_s1,snow_s3,snow_s6").split(",")
    walks = int(args.get("walks", "2"))
    tables: list = []
    for i in range(walks):
        for b in beats:
            build = f"base{i}_{b}"
            t0 = time.time()
            subprocess.run([sys.executable, str(ROOT / "tools/r53f/walk_audit.py"), f"--build={build}", f"--start={b}", "--nocap=1", "--lean=1",
                            f"--max={args.get('max', '280')}", "--timeout=420"], cwd=ROOT, capture_output=True, text=True, timeout=600)
            auds = sorted(ROOT.joinpath("proofs/r53/w").glob(f"{build}_*/audit.jsonl"), key=lambda q: q.stat().st_mtime)
            w = worst_of(auds[-1]) if auds else {}
            tables.append({"walk": i, "beat": b, "secs": int(time.time() - t0), "worst": w})
            print(f"walk {i} {b}: {int(time.time() - t0)} s, {w}", flush=True)
    base: dict = {}
    for t in tables:
        for room, ms in t["worst"].items():
            base[room] = round(max(base.get(room, 0.0), ms), 1)
    (ROOT / "tools/r53/room_base_walks.json").write_text(json.dumps(tables, indent=1) + "\n", encoding="utf-8")
    (ROOT / "tools/r53/room_base.json").write_text(json.dumps(base, indent=1, sort_keys=True) + "\n", encoding="utf-8")
    print("BASE", base)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
