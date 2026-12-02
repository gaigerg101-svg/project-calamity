#!/usr/bin/env python3
"""Run 56 lane T: the Forest probe's runs in a row (tools/r56t/forest_probe.gd: read its header), each through godot_slot with its own timeout.

  python tools/r56t/forest_probe.py --out=<abs dir> [--beats=forest_wake,forest_shrine,forest_bloom,forest_pit] [--players=a,b,c]
         [--on=1: the R56 rows' pins --f2.r56_tutorial=on] [--nocap=1] [--entry=1] [--timeout=150]
Writes <out>/probe_<beat>_<player>.json (the probe's R56T PROBE line) and <out>/probe_summary.json; prints one row a run.
Env: CALAMITY_RUN_DIR=r56, CALAMITY_USER_TAG=calamity-demo-3-r56t, CALAMITY_GODOT_SLOT=Local\\CalamityGodotR56T (set here when missing).
"""
from __future__ import annotations

import json
import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
os.environ.setdefault("CALAMITY_RUN_DIR", "r56")
os.environ.setdefault("CALAMITY_USER_TAG", "calamity-demo-3-r56t")
os.environ.setdefault("CALAMITY_GODOT_SLOT", r"Local\CalamityGodotR56T")


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    out = Path(args["out"])
    out.mkdir(parents=True, exist_ok=True)
    beats = args.get("beats", "forest_wake,forest_shrine,forest_bloom,forest_pit").split(",")
    players = args.get("players", "a").split(",")
    extra = []
    if args.get("on") == "1":
        extra.append("--f2.r56_tutorial=on")
    if args.get("nocap") == "1":
        extra.append("--nocap=1")
    if args.get("entry") == "1":
        extra.append("--entry=1")
    if args.get("take_dash") == "1":
        extra.append("--take_dash=1")  # F4 re-measured: the dash taken at DASH_SPOT (its own unlock queues the cap), then the pit
    summary = {}
    for b in beats:
        for p in players:
            cmd = [sys.executable, str(ROOT / "tools" / "godot_slot.py"), "--timeout", args.get("timeout", "150"), "--", "--path", str(ROOT),
                   "--resolution", "640x360", "--windowed", "--audio-driver", "Dummy", "--fixed-fps", "60", "--disable-vsync",
                   "res://tools/r56t/forest_probe.tscn", "--", f"--beat={b}", f"--player={p}", f"--out={out}"] + extra
            r = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace")
            line = next((ln for ln in r.stdout.splitlines() if ln.startswith("R56T PROBE ")), "")
            errs = sum(1 for ln in (r.stdout + r.stderr).splitlines() if "SCRIPT ERROR" in ln)
            d = json.loads(line[len("R56T PROBE "):]) if line else {"why": "no PROBE line (exit %d)" % r.returncode}
            d["script_errors"] = errs
            (out / f"probe_{b}_{p}.json").write_text(json.dumps(d, indent=1), encoding="utf-8", newline="\n")
            summary[f"{b}_{p}"] = {k: d.get(k) for k in ("hurts", "first_tell", "tells", "seeds", "first_press", "dark_ticks", "why", "script_errors")}
            summary[f"{b}_{p}"]["caps"] = {k: [v["first"], v["last"]] for k, v in (d.get("caps") or {}).items()}
            summary[f"{b}_{p}"]["max_on_screen"] = max((n for _, n in d.get("on_screen", [])), default=0)
            print(b, p, json.dumps(summary[f"{b}_{p}"]))
    (out / "probe_summary.json").write_text(json.dumps(summary, indent=1), encoding="utf-8", newline="\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
