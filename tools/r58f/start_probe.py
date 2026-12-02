#!/usr/bin/env python3
"""Run 58 F: why a place stutters at its start (tools/r58f/start_probe.gd: read its header). One command:

  python tools/r58f/start_probe.py --spots=wasteland_w1,road,home[,scene:res://...] [--once=1] [--split=1: the second pass by parts: load / instantiate / free the old / enter + _ready, then frame 0 = the first draw] [--label=x] [--timeout=400] [--f2.<row>=<v>]

Prints per spot and pass (cold, then again) the worst of its first 120 frames with that frame's split: process ms, physics ms, pipelines
compiled, texture KB uploaded, objects and nodes added; and the frames over 50 ms. JSON: proofs/r58/f/start_<label>.json.
"""
from __future__ import annotations

import json
import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
os.environ.setdefault("CALAMITY_RUN_DIR", "r58")
os.environ.setdefault("CALAMITY_USER_TAG", "calamity-demo-3-r58f")
os.environ.setdefault("CALAMITY_GODOT_SLOT", r"Local\CalamityGodotR58F")
from godot_slot import run_godot  # noqa: E402


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    label = args.get("label", "local")
    out = ROOT / "proofs" / os.environ.get("CALAMITY_RUN_DIR", "r58") / "f" / f"start_{label}.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    if out.exists():
        out.unlink()
    extra = [f"--out={out}", f"--spots={args.get('spots', 'wasteland_w1')}"] + (["--once"] if args.get("once") == "1" else []) + (["--split"] if args.get("split") == "1" else []) + (["--hold"] if args.get("hold") == "1" else []) + (["--harvest"] if args.get("harvest") == "1" else []) + ([f"--shots={args['shots']}", f"--shot_label={label}"] if args.get("shots") else []) + ([f"--stage={args['stage']}"] if args.get("stage") else []) + ([f"--settle={args['settle']}"] if args.get("settle") else []) + (["--nowarm"] if args.get("nowarm") == "1" else []) + (["--nohallwarm"] if args.get("nohallwarm") == "1" else []) + ([f"--frames={args['frames']}"] if args.get("frames") else []) + [a for a in sys.argv[1:] if a.startswith("--f2.")]
    cmd = ["--path", str(ROOT), "--resolution", "640x360", "--windowed", "--audio-driver", "Dummy", "--fixed-fps", "60", "res://tools/r58f/start_probe.tscn", "--"] + extra
    r = run_godot(cmd, timeout_s=int(args.get("timeout", "400")))
    errs = [ln for ln in r.stdout.splitlines() if "SCRIPT ERROR" in ln or ln.startswith("ERROR")]
    print(f"godot rc {r.returncode}; SCRIPT ERROR / ERROR lines: {len(errs)}")
    tl = [ln for ln in r.stdout.splitlines() if ln.startswith("R58F_T")]  # a temporary timing print's lines (a local instrumented build)
    if tl and args.get("tprint"):
        Path(args["tprint"]).write_text(chr(10).join(tl) + chr(10), encoding="utf-8")
    for ln in errs[:8]:
        print("  " + ln[:220])
    if not out.exists():
        print("no result file", out)
        return 0
    j = json.loads(out.read_text(encoding="utf-8"))
    print("cols:", j["cols"])
    for r in j["results"]:
        fr = r["frames"]
        if not fr:
            print(r["spot"], r["pass"], "no frames", r.get("error", ""))
            continue
        w = max(range(len(fr)), key=lambda k: fr[k][0])
        big = [(k, fr[k]) for k in range(len(fr)) if fr[k][0] > 50]
        pipes60 = sum(x[3] for x in fr[:60])
        print(f"{r['spot']} pass {r['pass']} ({Path(r['scene']).name}{' finale at %d' % r['finale_f'] if r.get('finale_f', -1) >= 0 else ''}): worst {fr[w][0]:.0f} ms at frame {w} {fr[w]}; pipelines in 60 frames {pipes60}; over 50 ms: {big[:6]}" + (f"; SPLIT {r['split_ms']} held {r.get('held', 0)}" if r.get('split_ms') else ""))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
