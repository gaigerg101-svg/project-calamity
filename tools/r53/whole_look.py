#!/usr/bin/env python3
"""Run 53 lead (the forge experiment, "the whole-game look"): three 4-minute lean observed beat walks of the Snow with every R53 row ON.
  python tools/r53/whole_look.py --tag=gate [--beats=snow_s1,snow_s3,snow_s6]
Prints per beat: the walk result, seconds, the observer's counts and per-room worst frame. Out: proofs/r53/w/look_<tag>_<beat>_<hash>/.
"""
from __future__ import annotations
import json, subprocess, sys, time
from collections import Counter
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
ROWS = ["--f2.r53_flow=on", "--f2.r53_look=on", "--f2.r53_audio=on", "--f2.r53_world_anim=on"]
args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
tag = args.get("tag", "gate")
for b in args.get("beats", "snow_s1,snow_s3,snow_s6").split(","):
    t0 = time.time()
    r = subprocess.run([sys.executable, str(ROOT / "tools/r53f/walk_audit.py"), f"--build=look_{tag}_{b}", f"--start={b}", "--lean=1", "--max=240", "--timeout=300"] + ROWS,
                       cwd=ROOT, capture_output=True, text=True, timeout=420)
    auds = sorted(ROOT.joinpath("proofs/r53/w").glob(f"look_{tag}_{b}_*/audit.jsonl"), key=lambda q: q.stat().st_mtime)
    cnt: Counter = Counter(); worst: dict = {}
    if auds:
        for ln in auds[-1].read_text(encoding="utf-8", errors="replace").splitlines():
            try:
                e = json.loads(ln)
            except json.JSONDecodeError:
                continue
            cnt[str(e.get("k"))] += 1
            if e.get("k") == "hitch":
                worst[str(e.get("room"))] = max(worst.get(str(e.get("room")), 0.0), float(e.get("ms", 0)))
    res = [ln for ln in r.stdout.splitlines() if ln.startswith("WALK ")][-1:] or ["no WALK line"]
    print(f"{b}: {int(time.time()-t0)} s | {res[0][:160]} | events {dict(cnt)} | worst {worst} | dir {auds[-1].parent if auds else '-'}", flush=True)
