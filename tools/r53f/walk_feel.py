#!/usr/bin/env python3
"""Run 53 lane F: a beat walk with the R52 room observer AND lane F's per-tick feel log (tools/r53f/walk_feel.tscn).

  python tools/r53f/walk_feel.py --build=<b> --start=<beat> [--stop_at=<ctx prefix>] [--pics=1: a picture every tick of the first 6 ledge landings] [--hits=N: ... of the first N heavy blows on a heavy-weight enemy]
         [--f2.<row>=on|off ...] [--lean=1] [--max=200] [--timeout=300] [--class=sword] [--dmg=1]
Output: proofs/r53/f/<build>_<head>/ : walk_log.json, stills/, audit.jsonl (the observer), feel.jsonl (tools/r53f/feel_log.gd), land/ (with --pics=1),
feel_report.txt (tools/r53f/feel_report.py). Exit 0 = the walk PASSed.
"""
from __future__ import annotations

import json
import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
sys.path.insert(0, str(ROOT / "tools" / "r53f"))
os.environ.setdefault("CALAMITY_RUN_DIR", "r53")
os.environ.setdefault("CALAMITY_USER_TAG", "calamity-demo-3-r53f")
os.environ.setdefault("CALAMITY_GODOT_SLOT", r"Local\CalamityGodotR53F")
from godot_slot import run_godot  # noqa: E402
import feel_report  # noqa: E402


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    build = args.get("build", "local")
    head = subprocess.run(["git", "rev-parse", "--short=8", "HEAD"], cwd=ROOT, capture_output=True, text=True).stdout.strip()
    out = ROOT / "proofs" / "r53" / "f" / f"{build}_{head}"
    out.mkdir(parents=True, exist_ok=True)
    audit = out / "audit.jsonl"
    feel = out / "feel.jsonl"
    extra = [f"--out={out}", f"--max={args.get('max', '200')}", f"--start={args['start']}", f"--dmg={args.get('dmg', '1')}", f"--audit_out={audit}",
             f"--class={args.get('class', 'sword')}", f"--feel_out={feel}"]
    for k in ("stop_at", "joins", "join_every", "strips", "still_ticks"):
        if args.get(k):
            extra.append(f"--{k}={args[k]}")
    if args.get("pics") == "1" or args.get("hits") or args.get("enemy"):
        extra.append(f"--feel_pics={out / 'land'}")
    if args.get("pics") != "1":
        extra.append("--feel_pics_max=0")
    if args.get("hits"):
        extra.append(f"--feel_hits={args['hits']}")
    if args.get("need_max"):
        extra.append(f"--feel_need_max={args['need_max']}")
    if args.get("enemy"):
        extra.append(f"--feel_enemy={args['enemy']}")  # one picture window when an enemy whose name holds this first comes within 260 px  # a picture every tick round the first N heavy blows on a heavy enemy
    extra += [a for a in sys.argv[1:] if a.startswith("--f2.")]
    if args.get("lean", "1") == "1":
        extra.append("--lean")
    cmd = ["--path", str(ROOT), "--resolution", "640x360", "--windowed", "--audio-driver", "Dummy", "--fixed-fps", "60", "res://tools/r53f/walk_feel.tscn", "--"] + extra
    r = run_godot(cmd, timeout_s=int(args.get("timeout", "300")))
    (out / "walk_stdout.txt").write_text(r.stdout[-200000:], encoding="utf-8")
    errs = [ln for ln in r.stdout.splitlines() if "SCRIPT ERROR" in ln or "Parse Error" in ln]
    print("\n".join([ln for ln in r.stdout.splitlines() if ln.startswith("WALK")][-12:]))
    print(f"SCRIPT ERRORs: {len(errs)}" + ("" if not errs else "  first: " + errs[0][:200]))
    rep = feel_report.report(feel, audit)
    (out / "feel_report.txt").write_text("\n".join(rep) + "\n", encoding="utf-8")
    print("\n".join(rep))
    lg = out / "walk_log.json"
    ok = False
    if lg.exists():
        d = json.loads(lg.read_text(encoding="utf-8"))
        print(f"WALK {d.get('result')} in {d.get('seconds')} s; fails: {d.get('fails')}")
        ok = d.get("result") == "PASS"
    else:
        print("no walk_log.json: timed out or crashed (returncode %s)" % r.returncode)
    print(f"out: {out}")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
