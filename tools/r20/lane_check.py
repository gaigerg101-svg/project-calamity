#!/usr/bin/env python3
"""Run 20: the lane check. A builder runs it on its worktree before every hand-off and pastes the summary.

  python tools/r20/lane_check.py <a|b|c|lead> [--choice=killed|spared] [--no-walk] [--full] [--tests=r20_b_x_test,other_test]
  Run 21: the walk is --lean (JPEG stills every 4 s, no strips) unless --full; suites are tests/<CALAMITY_RUN_DIR=r21>_<lane>*
  (or: powershell -File tools\\r20\\lane_check.ps1 <lane>)

What it runs (on the checked-out worktree, through godot_slot, its own user://):
  1. the walkthrough at DAMAGE x10 without the opening (tools/bots/walkthrough.py --opening=0): it reads the DRAWN silhouettes
     (hero vs Desire, Sprite2D + AnimatedSprite2D) for overlaps, debug words, placeholder blocks, dotted lines and tick rows,
     stuck/out of world, SCRIPT ERRORs, Desire's drawing holds and frame times per stage;
  2. the lane's own suites: every tests/r20_<lane>*_test.gd plus --tests=...
Run 28: the walk stops at --walk_max=<s> of game time (default 165 since Run 29: the showcase route reaches the Hall at ~174 s and the walk must stop before the Desire fight, GG 17 Nov).
Limits (beyond the walkthrough's own fails):
  - a Desire drawing held > 24 ticks in a FIGHT stage (chamber, ledge, fall) = FAIL; > 12 anywhere = WARN (listed)
  - frame time p95 > 25 ms in any stage = FAIL (> 20 = WARN: the machine is shared by the lanes); max > 60 ms = WARN
Output: proofs/r20/lane_check/<lane>_<hash>.txt (the summary to paste) + the walk folder. Exit 0 = GREEN.
"""
from __future__ import annotations

import json
import os
import re
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
FIGHT = {"chamber", "ledge", "fall"}
HERO_WIDE: list[str] = []  # filled in main(): every tests/<prefix>*_test.gd for the Run 22 hero-wide prefixes
HERO_PREFIXES = ("r5_a3", "r9_a1_bow", "r13_b", "r18b_eye", "a1_f2_tabs")


def main() -> int:
    # Run 22: any lane letter (a-z) or "lead"
    if len(sys.argv) < 2 or not (sys.argv[1] == "lead" or re.fullmatch(r"[a-z]", sys.argv[1])):
        print(__doc__)
        return 64
    lane = sys.argv[1]
    args = dict(a[2:].split("=", 1) for a in sys.argv[2:] if a.startswith("--") and "=" in a)
    flags = {a for a in sys.argv[2:] if a.startswith("--") and "=" not in a}
    run = os.environ.setdefault("CALAMITY_RUN_DIR", "r22")  # Run 22: tests/r22_<lane>*, proofs/r22/
    os.environ.setdefault("CALAMITY_GODOT_SLOT", "Local\\CalamityGodot" + run.upper() + lane.upper())
    from godot_slot import run_godot  # noqa: E402

    t0 = time.time()
    head = subprocess.run(["git", "rev-parse", "--short=8", "HEAD"], cwd=ROOT, capture_output=True, text=True).stdout.strip()
    dirty = subprocess.run(["git", "status", "--porcelain", "--untracked-files=no"], cwd=ROOT, capture_output=True, text=True).stdout.strip()
    lines: list[str] = [f"LANE CHECK {lane} at {head}{' (+uncommitted changes)' if dirty else ''} {time.strftime('%H:%M')}"]
    fails: list[str] = []
    warns: list[str] = []

    if "--no-walk" not in flags:
        build = f"lane{lane}"
        choice = args.get("choice", "killed")
        r = subprocess.run([sys.executable, str(ROOT / "tools" / "bots" / "walkthrough.py"), f"--build={build}", f"--choice={choice}",
                            "--opening=0", "--timeout=300", f"--max={args.get('walk_max', '165')}"] + ([] if "--full" in flags else ["--lean=1"]), cwd=ROOT, capture_output=True, text=True, encoding="utf-8", errors="replace")
        walk = ROOT / "proofs" / run / f"walk_{build}_{head}"
        log = walk / "walk_log.json"
        if not log.exists():
            fails.append(f"walkthrough wrote no log (crash or 5-min cap); tail: {r.stdout[-600:]}")
        else:
            d = json.loads(log.read_text(encoding="utf-8"))
            lines.append(f"walk ({choice}): {d['result']} in {d['seconds']} s, overlaps {d.get('overlaps', 0)}, placeholders {len(d.get('placeholders', {}))}")
            for f in d["fails"]:
                fails.append("walk: " + f)
            for stage, h in sorted(d.get("desire_holds", {}).items()):
                if int(h["max"]) > 24 and stage in FIGHT and run not in ("r21", "r22"):
                    fails.append(f"hold: {stage} max {h['max']} ticks ({h['worst']})")
                elif int(h["max"]) > 24 and stage in FIGHT:  # Run 21: no lane owns Desire; its known holds (Run 20 honest list: 27-28 under hit-stop) are the lead's
                    warns.append(f"hold (Desire, lead-owned, known): {stage} max {h['max']} ticks ({h['worst']})")
                elif int(h["over12"]) > 0:
                    warns.append(f"hold: {stage} {h['over12']} holds > 12 ticks, max {h['max']} ({h['worst']})")
            for stage, p in sorted(d.get("perf_uncapped_incl_captures", {}).items()):
                if float(p["p95_ms"]) > 25.0:  # 10:08: 3 lanes share the machine (every stage +1-3 ms); the lead measures idle at the builds
                    fails.append(f"frames: {stage} p95 {p['p95_ms']} ms")
                elif float(p["p95_ms"]) > 20.0:
                    warns.append(f"frames: {stage} p95 {p['p95_ms']} ms (machine shared?)")
                elif float(p["max_ms"]) > 60.0:
                    warns.append(f"frames: {stage} max {p['max_ms']} ms (p95 {p['p95_ms']})")
                lines.append(f"  frames {stage}: p95 {p['p95_ms']} ms, max {p['max_ms']} ms")
            lines.append(f"  walk folder: {walk.relative_to(ROOT)} (look at sheets/ for your stages)")

    suites = sorted(p.stem for p in (ROOT / "tests").glob(f"{run}_{lane}*_test.gd"))
    for pre in HERO_PREFIXES:
        HERO_WIDE.extend(sorted(p.stem for p in (ROOT / "tests").glob(f"{pre}*.gd") if p.stem.endswith("_test")))
    if lane == "a":  # Run 22: lane A owns the hero, so its check also runs the hero-wide suites (Run 21: A broke 5 it never ran)
        suites += [s for s in HERO_WIDE if s not in suites and (ROOT / "tests" / f"{s}.gd").exists()]
    suites += [s for s in args.get("tests", "").split(",") if s and s not in suites]
    for s in suites:
        rr = run_godot(["--headless", "--path", str(ROOT), "-s", "-d", "--remote-debug", "tcp://127.0.0.1:1",
                        "res://addons/gdUnit4/bin/GdUnitCmdTool.gd", "-a", f"res://tests/{s}.gd", "--ignoreHeadlessMode", "-c"], timeout_s=400)
        plain = re.sub(r"\x1b\[[0-9;]*m", "", rr.stdout)
        stat = [ln.strip() for ln in plain.splitlines() if ln.strip().startswith("Statistics:")]
        st = stat[-1] if stat else "no statistics (crash/timeout)"
        ok = rr.returncode == 0 and "| 0 errors | 0 failures" in st
        lines.append(f"  suite {s}: {'PASS' if ok else 'FAIL'} ({st})")
        if not ok:
            bad = [ln.strip() for ln in plain.splitlines() if "FAILED" in ln or "Expecting" in ln][:6]
            fails.append(f"suite {s}: " + " | ".join(bad))
    if not suites:
        warns.append(f"no tests/{run}_{lane}*_test.gd suites yet: add one per feature")

    if run == "r45" and "--no-float" not in flags:  # Run 45 W (one-line hook, docs/goal45/ITER_W.md row 2): nothing floats; the baseline lists the floats W is still fixing, any NEW float is RED
        fr = subprocess.run([sys.executable, str(ROOT / "tools" / "r45w" / "float_check.py"), "--baseline=1"], cwd=ROOT, capture_output=True, text=True, encoding="utf-8", errors="replace")
        last = [ln for ln in fr.stdout.splitlines() if ln.startswith("FLOAT CHECK")]
        lines.append("  " + (last[-1] if last else "float check: no result"))
        if fr.returncode != 0:
            fails.append("float check RED: " + " | ".join(ln.strip() for ln in fr.stdout.splitlines() if ln.strip().startswith(("FLOAT enemy", "FLOAT prop", "RED")))[:700])

    verdict = "GREEN" if not fails else "RED"
    lines.append(f"RESULT {verdict}: {len(fails)} fails, {len(warns)} warnings, {int(time.time() - t0)} s")
    lines += ["  FAIL " + f for f in fails] + ["  warn " + w for w in warns]
    out = ROOT / "proofs" / run / "lane_check"
    out.mkdir(parents=True, exist_ok=True)
    (out / f"{lane}_{head}.txt").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print("\n".join(lines))
    return 0 if verdict == "GREEN" else 1


if __name__ == "__main__":
    raise SystemExit(main())
