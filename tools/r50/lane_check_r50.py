#!/usr/bin/env python3
"""Run 50 lead: the lane check (from tools/r49/lane_check_r49.py; lanes r, t, n). A builder runs it on its worktree
before every head and pastes the summary.

  python tools/r50/lane_check_r50.py <r|t|n|lead> [--tests=a,b] [--max_s=60] [--no-probe] [--no-clip] [--no-suites] [--hall] [--bot] [--no-bot]

  1. the rig clip contract (lanes r, n and lead): every assets/bosses/rimefang_r50/*.json is Run 46's clip format (cell, frames, holds, events
     tell_end/strike_on/strike_off/recover_end, sockets, origin, ground_y, anchor_x), its PNG is frames x cell, alpha 0/255, holds >= 1,
     events inside the clip, no run of three neighbouring drawings with the same hold (uniform timing reads mechanical);
  2. the den probe (lanes a, f and lead): one 60 s fight through JUMP TO (tools/r46f/r46f_fight.tscn --jump=1 --bot=precision) with
     F2 SNOW BOSS > R49 DEN ON and R49 RIG ANIMATION ON: SCRIPT ERROR / Parse Error / the run's result line;
  3. the lane's suites tests/r50_<lane>*_test.gd plus --tests=, through tools/r47f/run_suite.py;
  4. --hall: the HALL walk (per build only, the lead): tools/bots/walkthrough.py --start=desire_1 --lean=1.
Environment: CALAMITY_RUN_DIR=r50, CALAMITY_USER_TAG=calamity-demo-3-r50<lane> (set here when missing).
Output: proofs/r50/lane_check/<lane>_<head>.txt. Exit 0 = GREEN.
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
sys.path.insert(0, str(ROOT / "tools" / "r47f"))
CLIPS = ROOT / "assets/bosses/rimefang_r50"
EVENTS = ("tell_end", "strike_on", "strike_off", "recover_end")
KEYS = ("cell", "frames", "holds", "events", "sockets", "origin", "ground_y", "anchor_x")
ROWS_ON = ["--f2.r50_telegraphs=on", "--f2.r50_frames=on", "--f2.r50_new_attacks=on"]


def sh(cmd: list[str], timeout: int) -> subprocess.CompletedProcess:
    return subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=timeout)


def clip_contract(fails: list[str], warns: list[str], lines: list[str]) -> None:
    from PIL import Image  # noqa: E402
    js = sorted(p for p in CLIPS.glob("*.json") if not p.name.endswith(".rig.json")) if CLIPS.exists() else []
    if not js:
        lines.append("  clip contract: no rimefang_r50 clips yet")
        return
    ok = 0
    for j in js:
        try:
            d = json.loads(j.read_text(encoding="utf-8"))
        except Exception as e:  # noqa: BLE001
            fails.append(f"{j.name}: not JSON ({e})")
            continue
        if "frames" not in d and "clips" in d:  # an index file, not a clip
            continue
        miss = [k for k in KEYS if k not in d]
        if miss:
            fails.append(f"{j.name}: missing {miss}")
            continue
        n, holds, ev = int(d["frames"]), list(d["holds"]), dict(d["events"])
        cw, ch = int(d["cell"][0]), int(d["cell"][1])
        if len(holds) != n or any(int(h) < 1 for h in holds):
            fails.append(f"{j.name}: holds {len(holds)} for {n} frames (each >= 1)")
        if len(d["sockets"]) != n:
            fails.append(f"{j.name}: sockets {len(d['sockets'])} for {n} frames")
        if d.get("kind", "motion") == "motion" and not d.get("loop", False):
            bad = [e for e in EVENTS if e in ev and not (0 <= int(ev[e]) <= n)]
            if bad:
                fails.append(f"{j.name}: events outside the clip {bad}")
        for i in range(n - 2):
            if holds[i] == holds[i + 1] == holds[i + 2] and n > 4 and not d.get("loop", False):
                warns.append(f"{j.name}: drawings {i}-{i + 2} share hold {holds[i]} (uniform timing)")
                break
        png = j.with_suffix(".png")
        if not png.exists():
            fails.append(f"{j.name}: no {png.name}")
            continue
        im = Image.open(png).convert("RGBA")
        cols = max(1, im.width // cw)
        if im.width % cw or im.height % ch or cols * (im.height // ch) < n:
            fails.append(f"{png.name}: {im.size} does not hold {n} cells of {cw}x{ch}")
        a = set(im.getchannel("A").getdata())
        if a - {0, 255}:
            fails.append(f"{png.name}: alpha not 0/255 ({sorted(a - {0, 255})[:4]})")
        ok += 1
    lines.append(f"  clip contract: {ok}/{len(js)} rimefang_r50 clips checked")


def main() -> int:
    if len(sys.argv) < 2 or sys.argv[1] not in ("r", "t", "n", "lead"):
        print(__doc__)
        return 64
    lane = sys.argv[1]
    args = dict(a[2:].split("=", 1) for a in sys.argv[2:] if a.startswith("--") and "=" in a)
    flags = {a for a in sys.argv[2:] if a.startswith("--") and "=" not in a}
    os.environ.setdefault("CALAMITY_RUN_DIR", "r50")
    os.environ.setdefault("CALAMITY_USER_TAG", f"calamity-demo-3-r50{lane}")
    os.environ.setdefault("CALAMITY_GODOT_SLOT", "Local\\CalamityGodotR50" + lane.upper())
    from godot_slot import run_godot  # noqa: E402
    t0 = time.time()
    head = sh(["git", "rev-parse", "--short=8", "HEAD"], 30).stdout.strip()
    dirty = sh(["git", "status", "--porcelain", "--untracked-files=no"], 30).stdout.strip()
    lines = [f"LANE CHECK r50 {lane} at {head}{' (+uncommitted changes)' if dirty else ''} {time.strftime('%H:%M')}"]
    fails: list[str] = []
    warns: list[str] = []
    out = ROOT / "proofs" / "r50" / "lane_check"
    out.mkdir(parents=True, exist_ok=True)

    if lane in ("r", "n", "lead") and "--no-clip" not in flags:
        clip_contract(fails, warns, lines)

    if lane in ("t", "n", "lead") and "--no-probe" not in flags:
        log = out / f"probe_{lane}_{head}.log"
        rr = run_godot(["--headless", "--fixed-fps", "60", "--path", str(ROOT), "res://tools/r46f/r46f_fight.tscn", "--", "--jump=1",
                        "--bot=precision", "--fights=1", f"--max_s={args.get('max_s', '60')}"] + ROWS_ON, timeout_s=400)
        log.write_text(rr.stdout, encoding="utf-8", errors="replace")
        errs = [ln for ln in rr.stdout.splitlines() if "SCRIPT ERROR" in ln or "Parse Error" in ln]
        res = [ln for ln in rr.stdout.splitlines() if ln.startswith("R46F FIGHT") or ln.startswith("R46F SUMMARY")]
        lines.append(f"  den probe (rows ON, precision bot, {args.get('max_s', '60')} s): exit {rr.returncode}, {len(errs)} script errors; "
                     + (res[-1][:160] if res else "no result line") + f"  (log {log.relative_to(ROOT).as_posix()})")
        if errs:
            fails += ["probe: " + e.strip()[:200] for e in errs[:6]]
        if not res:
            fails.append("probe: no R46F result line (crash or timeout)")

    if "--hall" in flags:
        r = sh([sys.executable, str(ROOT / "tools/bots/walkthrough.py"), f"--build=lane{lane}_hall", "--start=desire_1", "--class=sword", "--lean=1",
                "--timeout=300", "--max=120"], 420)
        cands = sorted((ROOT / "proofs" / "r50").glob(f"walk_lane{lane}_hall_*"), key=lambda q: q.stat().st_mtime)
        lg = (cands[-1] / "desire_1" / "walk_log.json") if cands else None
        if not lg or not lg.exists():
            fails.append("hall walk: no log; " + r.stdout[-300:])
        else:
            d = json.loads(lg.read_text(encoding="utf-8"))
            lines.append(f"  hall walk: {d['result']} in {d['seconds']} s, overlaps {d.get('overlaps', 0)}")
            fails += [f"hall walk: {f}" for f in d["fails"] if "never reached the ending" not in f]

    if "--no-suites" not in flags:
        from run_suite import run_suite  # noqa: E402
        suites = sorted(p.stem for p in (ROOT / "tests").glob(f"r50_{lane}_*test.gd"))
        suites += [s for s in args.get("tests", "").split(",") if s and s not in suites]
        for s in suites:
            ok, st, bad = run_suite(s, 560)
            lines.append(f"  suite {s}: {'PASS' if ok else 'FAIL'} ({st})")
            if not ok:
                fails.append(f"suite {s}: " + " | ".join(bad[:4]))
        if not suites:
            warns.append(f"no tests/r50_{lane}_*_test.gd suites yet: add one per feature")

    if (lane == "t" or "--bot" in flags) and "--no-bot" not in flags:  # Run 50 lead: T's person batch (tools/r50t/batch.py), 10 fights, rows ON
        rb = subprocess.run([sys.executable, str(ROOT / "tools" / "r50t" / "batch.py"), "--bot=person", "--fights=10", "--tele=on"], capture_output=True, text=True, timeout=1500)
        lines.append("  person batch (10 fights, R50 TELEGRAPHS ON):")
        lines += ["    " + ln for ln in rb.stdout.strip().splitlines()[-14:]]
        if rb.returncode != 0:
            fails.append("person batch: exit %d %s" % (rb.returncode, rb.stderr.strip()[-200:]))
    verdict = "GREEN" if not fails else "RED"
    lines.append(f"RESULT {verdict}: {len(fails)} fails, {len(warns)} warnings, {int(time.time() - t0)} s")
    lines += ["  FAIL " + f for f in fails] + ["  warn " + w for w in warns]
    (out / f"{lane}_{head}.txt").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print("\n".join(lines))
    return 0 if verdict == "GREEN" else 1


if __name__ == "__main__":
    raise SystemExit(main())
