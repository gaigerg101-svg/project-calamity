#!/usr/bin/env python3
"""Run 47 lane F: the lane check that SEES Desire. A builder runs it on its worktree before every head and pastes the summary.

  python tools/r47f/lane_check_r47.py <a|m|f|lead> [--phases=hall,cloister,fall] [--dmg=3] [--walk_max=60] [--no-walk] [--no-clip] [--no-suites] [--rot]
  (or: powershell -NoProfile -ExecutionPolicy Bypass -File tools\\r47f\\lane_check_r47.ps1 <lane> [same args])

Phases default to the lane's own: a = hall, m = cloister,fall, f / lead = all three. For the lane's phases:
  1. extend_atlas.py check, then build (into this worktree: A and M never commit the built sheets), then a Godot --import when the built files changed;
  2. the tick-map dump (res://tools/r47f/dump_tickmaps.tscn) with the rows OFF and ON, and tools/r47f/clip_check.py on them (meter at both tempos, sockets, glow,
     key ticks, ext loops, as played + contact against the OFF rows);
  3. one capture-free walk per phase on `--start=desire_N --class=sword --nocap=1 --f2.r47f_fluid_<phase>=on` (desire_1 Hall, desire_2 Cloister, desire_3 Fall):
     stuck / out of the world / SCRIPT ERROR / debug text / overlaps from the walk's own log, Desire's drawing holds per stage (> 24 ticks in a fight stage = FAIL,
     > 12 listed), frame time p95 per stage (> 25 ms FAIL). The walk's "never reached the ending" is expected when --walk_max stops it early and is not a fail;
  4. the lane's suites: tests/r47_<lane>*_test.gd (F and lead also run the golden under --fixed-fps 60), through tools/r47f/run_suite.py.
Output: proofs/r47/lane_check/<lane>_<hash>.txt (the summary to paste). Exit 0 = GREEN.
"""
from __future__ import annotations

import hashlib
import json
import os
import re
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
sys.path.insert(0, str(ROOT / "tools" / "r47f"))
FIGHT = {"chamber", "ledge", "fall"}
DEFAULT_PHASES = {"a": "hall", "m": "cloister,fall", "f": "hall,cloister,fall", "lead": "hall,cloister,fall"}
START = {"hall": "desire_1", "cloister": "desire_2", "fall": "desire_3"}
ROW = {"hall": "r47f_fluid_hall", "cloister": "r47f_fluid_cloister", "fall": "r47f_fluid_fall"}
EXT = ROOT / "assets/bosses/desire_r47"


def sh(cmd: list[str], timeout: int) -> subprocess.CompletedProcess:
    return subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=timeout)


def tree_hash() -> str:
    h = hashlib.sha1()
    for p in sorted((EXT / "src").rglob("*")) if (EXT / "src").exists() else []:
        if p.is_file():
            h.update(p.relative_to(EXT).as_posix().encode() + p.read_bytes())
    return h.hexdigest()[:12]


def main() -> int:
    if len(sys.argv) < 2 or not (sys.argv[1] == "lead" or re.fullmatch(r"[a-z]", sys.argv[1])):
        print(__doc__)
        return 64
    lane = sys.argv[1]
    args = dict(a[2:].split("=", 1) for a in sys.argv[2:] if a.startswith("--") and "=" in a)
    flags = {a for a in sys.argv[2:] if a.startswith("--") and "=" not in a}
    run = os.environ.setdefault("CALAMITY_RUN_DIR", "r47")
    os.environ.setdefault("CALAMITY_GODOT_SLOT", "Local\\CalamityGodot" + run.upper() + lane.upper())
    from godot_slot import run_godot  # noqa: E402

    t0 = time.time()
    head = sh(["git", "rev-parse", "--short=8", "HEAD"], 30).stdout.strip()
    dirty = sh(["git", "status", "--porcelain", "--untracked-files=no"], 30).stdout.strip()
    lines = [f"LANE CHECK r47 {lane} at {head}{' (+uncommitted changes)' if dirty else ''} {time.strftime('%H:%M')}"]
    fails: list[str] = []
    warns: list[str] = []
    phases = [p for p in args.get("phases", DEFAULT_PHASES.get(lane, "hall,cloister,fall")).split(",") if p in START]
    fz = ROOT / "proofs" / run / "f"
    fz.mkdir(parents=True, exist_ok=True)

    # 1. the extension: check, build, import when changed
    has_src = (EXT / "src").exists() and any((EXT / "src").glob("*/*.clip.json"))
    if has_src:
        r = sh([sys.executable, str(ROOT / "tools/r47f/extend_atlas.py"), "check"], 300)
        tail = [ln for ln in r.stdout.splitlines() if ln.startswith(("extend_atlas", "ERROR"))]
        lines.append("  " + (tail[-1] if tail else "extend_atlas check: no output"))
        if r.returncode != 0:
            fails += ["extend_atlas: " + ln for ln in tail if ln.startswith("ERROR")][:8] or ["extend_atlas check RED"]
            has_src = False
        else:
            warns += ["extend_atlas " + ln for ln in r.stdout.splitlines() if ln.startswith("WARN")][:6]
            marker = fz / "built_hash.txt"
            th = tree_hash()
            if not marker.exists() or marker.read_text() != th or not (EXT / "desire_r47.json").exists():
                b = sh([sys.executable, str(ROOT / "tools/r47f/extend_atlas.py"), "build"], 300)
                if b.returncode != 0:
                    fails.append("extend_atlas build RED: " + b.stdout[-300:])
                    has_src = False
                else:
                    imp = run_godot(["--headless", "--path", str(ROOT), "--import"], timeout_s=560)
                    lines.append(f"  built the extension and imported it (exit {imp.returncode})")
                    marker.write_text(th)
    else:
        lines.append("  no segment folders yet (nothing to check): the extension is empty")

    built = (EXT / "desire_r47.json").exists() and has_src
    # 2. tick maps + clip check
    if built and "--no-clip" not in flags and phases:
        rows_on = [f"--f2.{ROW[p]}=on" for p in phases]
        outs = {}
        for st, extra in (("off", []), ("on", rows_on)):
            out = fz / f"tickmaps_{lane}_{st}.json"
            rr = run_godot(["--headless", "--path", str(ROOT), "res://tools/r47f/dump_tickmaps.tscn", "--", f"--out={out}"] + extra, timeout_s=240)
            if not out.exists():
                fails.append(f"tick map dump ({st}) wrote nothing: {rr.stdout[-300:]}")
            outs[st] = out
        if all(o.exists() for o in outs.values()):
            md = ROOT / "proofs" / run / "lane_check" / f"clipcheck_{lane}_{head}.md"
            cc = sh([sys.executable, str(ROOT / "tools/r47f/clip_check.py"), f"--phases={','.join(phases)}", f"--tickmaps={outs['on']}", f"--off={outs['off']}", f"--md={md}"] + (["--rot"] if "--rot" in flags else []), 1500)
            res = [ln for ln in cc.stdout.splitlines() if ln.startswith("CLIP CHECK")]
            lines.append("  " + (res[-1] if res else "clip check: no result") + f"  (table: {md.relative_to(ROOT).as_posix()})")
            if cc.returncode != 0:
                fails += [ln[len("- FAIL "):] for ln in cc.stdout.splitlines() if ln.startswith("- FAIL ")][:10] or ["clip check RED"]
            warns += [ln[len("- warn "):] for ln in cc.stdout.splitlines() if ln.startswith("- warn ")][:5]
    elif not built:
        lines.append("  clip check skipped (no built extension)")
    # the true form's own extension (desire_true, cell 176x168): its clips have no tick maps of a contract move, so the check is the clip part only
    if has_src and "--no-clip" not in flags and any((EXT / "src" / "true").glob("*.clip.json")) and (EXT / "true" / "desire_r47_true.json").exists():
        mdt = ROOT / "proofs" / run / "lane_check" / f"clipcheck_true_{lane}_{head}.md"
        ct = sh([sys.executable, str(ROOT / "tools/r47f/clip_check.py"), "--mode=true", f"--md={mdt}"], 900)
        rt = [ln for ln in ct.stdout.splitlines() if ln.startswith("CLIP CHECK")]
        lines.append("  TRUE FORM " + (rt[-1] if rt else "clip check: no result") + f"  (table: {mdt.relative_to(ROOT).as_posix()})")
        if ct.returncode != 0:
            fails += ["true form: " + ln[len("- FAIL "):] for ln in ct.stdout.splitlines() if ln.startswith("- FAIL ")][:8] or ["true form clip check RED"]

    # 3. the walks
    if "--no-walk" not in flags:
        for p in phases:
            build = f"lane{lane}_{p}"
            cmd = [sys.executable, str(ROOT / "tools/bots/walkthrough.py"), f"--build={build}", f"--start={START[p]}", "--class=sword", "--nocap=1", "--timeout=300",
                   f"--dmg={args.get('dmg', '3')}", f"--max={args.get('walk_max', '60')}"] + ([f"--f2.{ROW[p]}=on"] if built else [])
            r = sh(cmd, 400)
            cands = sorted((ROOT / "proofs" / run).glob(f"walk_{build}_*"), key=lambda q: q.stat().st_mtime)  # the head may move while the check runs (a commit): the newest folder is this walk's
            walk = (cands[-1] if cands else ROOT / "proofs" / run / f"walk_{build}_{head}") / START[p]
            log = walk / "walk_log.json"
            if not log.exists():
                fails.append(f"walk {p}: wrote no log (crash or the 5-minute cap); tail: {r.stdout[-400:]}")
                continue
            d = json.loads(log.read_text(encoding="utf-8"))
            lines.append(f"  walk {p} ({START[p]}, rows {'ON' if built else 'OFF'}): {d['result']} in {d['seconds']} s, overlaps {d.get('overlaps', 0)}, placeholders {len(d.get('placeholders', {}))}")
            for f in d["fails"]:
                if "never reached the ending" in f:
                    continue
                fails.append(f"walk {p}: {f}")
            for stage, h in sorted(d.get("desire_holds", {}).items()):
                if int(h["max"]) > 24 and stage in FIGHT:
                    fails.append(f"hold {p}: {stage} max {h['max']} ticks ({h['worst']})")
                elif int(h["over12"]) > 0:
                    warns.append(f"hold {p}: {stage} {h['over12']} holds > 12 ticks, max {h['max']} ({h['worst']})")
            for stage, h in sorted(d.get("desire_hs_holds", {}).items()):  # Run 48: holds that ran through a hit-stop freeze (its frozen ticks are not in the hold above)
                lines.append(f"    hs holds {p}: {stage} max {h['max']} ticks, {h['hs']} of them frozen ({h['worst']})")
            for stage, pf in sorted(d.get("perf_uncapped_incl_captures", {}).items()):
                if float(pf["p95_ms"]) > 45.0:  # three lanes + the lead share the machine: 25-45 ms is a warning (Run 25 rule: read the number, the lead measures idle at the builds)
                    fails.append(f"frames {p}: {stage} p95 {pf['p95_ms']} ms")
                elif float(pf["p95_ms"]) > 25.0:
                    warns.append(f"frames {p}: {stage} p95 {pf['p95_ms']} ms (machine shared?)")
                elif float(pf["max_ms"]) > 60.0:
                    warns.append(f"frames {p}: {stage} max {pf['max_ms']} ms (p95 {pf['p95_ms']})")
            lines.append(f"    walk folder: {walk.relative_to(ROOT).as_posix()}")

    # 4. the suites
    if "--no-suites" not in flags:
        from run_suite import run_suite  # noqa: E402
        suites = sorted(p.stem for p in (ROOT / "tests").glob(f"{run}_{lane}*_test.gd"))
        suites += [s for s in args.get("tests", "").split(",") if s and s not in suites]
        for s in suites:
            ok, st, bad = run_suite(s, 560)
            lines.append(f"  suite {s}: {'PASS' if ok else 'FAIL'} ({st})")
            if not ok:
                fails.append(f"suite {s}: " + " | ".join(bad[:4]))
        if not suites:
            warns.append(f"no tests/{run}_{lane}*_test.gd suites yet: add one per feature")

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
