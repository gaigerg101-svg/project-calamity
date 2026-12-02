"""Run 60 F (G3): a fresh-profile start of an exported exe, one command, exit 0 / 1.

With APPDATA and LOCALAPPDATA moved to a fresh temp folder (NEVER GG's profile; tools/gg_save_guard.py is run before and after and must
say OK), the exe is started twice with the user argument --r60-fresh (the in-build driver R60FreshStart, game/ui/r60/r60_fresh_start.gd):
  run 1  launch -> the title drawn -> NEW GAME -> the name card (1.5 s) -> the home -> the town -> the yard -> its first lesson gate OPEN
  run 2  the same profile: CONTINUE -> where it lands (with STORY > R60 CHECKPOINTS ON: the yard)
Prints the M1 / M2 times, the scenes, SCRIPT ERROR / ERROR lines of the exe's own log (user://logs/godot.log), the debug words seen in the
visible text, and copies the stills (six or more) to --out. An exe built before the driver existed (no r60f_fresh.json written) is reported
as "no driver" with the launch-only facts (the log's errors), and the command fails.
  python tools/r60f/fresh_start.py --exe C:/Users/gaige/calamity-demo-3/builds/showable_b1.exe --out proofs/r60/f/fresh_b1
  python tools/r60f/fresh_start.py --exe builds/x.exe --out proofs/r60/f/fresh_x --user=--f2.r60_frame=on,--f2.r60_checkpoints=on
"""
from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOUND = False  # Run 61 F: --sound lets the exe use the real audio driver (default: the dummy driver, nothing audible)
MAIN = Path(r"C:\Users\gaige\calamity-demo-3")
APP = "Project Calamity (Demo 3)"


def guard() -> str:
    tool = MAIN / "tools" / "gg_save_guard.py"
    r = subprocess.run([sys.executable, str(tool)], capture_output=True, text=True, cwd=str(MAIN))
    lines = [l for l in (r.stdout + r.stderr).splitlines() if l.strip()]
    return lines[-1] if lines else "gg_save_guard: no output"


def run_once(exe: Path, env: dict, args: list[str], timeout: float, alive: Path) -> tuple[int, float]:
    t0 = time.perf_counter()
    if alive.exists():
        alive.unlink()
    pre = [] if SOUND else ["--audio-driver", "Dummy"]  # Run 61 F (GG live 10:38: "mute sound"): silent unless --sound
    proc = subprocess.Popen([str(exe)] + pre + ["--"] + args, env=env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    code = -9
    while True:
        try:
            code = proc.wait(timeout=1.0)
            break
        except subprocess.TimeoutExpired:
            pass
        el = time.perf_counter() - t0
        if el > timeout or (el > 60.0 and not alive.exists()):  # no driver in this build after a minute: launch-only facts
            proc.kill()  # this exact child (its own Popen handle = its PID)
            proc.wait(timeout=20)
            code = -9
            break
    return code, time.perf_counter() - t0


def read_run(udir: Path, out: Path, tag: str) -> dict:
    res: dict = {}
    jf = udir / "r60f_fresh.json"
    if jf.exists():
        res = json.loads(jf.read_text(encoding="utf-8"))
        jf.unlink()
    else:
        res = {"ok": False, "why": "no driver (no r60f_fresh.json: an exe built before tools/r60f/fresh_start, or it never reached the title)"}
    log = udir / "logs" / "godot.log"
    errs: list[str] = []
    if log.exists():
        for l in log.read_text(encoding="utf-8", errors="ignore").splitlines():
            if ("SCRIPT ERROR" in l or re.match(r"^\s*ERROR:", l)) and "leaked at exit" not in l and "Unreferenced static string" not in l:
                errs.append(l.strip()[:160])
        shutil.copy(log, out / f"{tag}_godot.log")
    res["script_errors"] = sum(1 for e in errs if "SCRIPT ERROR" in e)
    res["errors"] = len(errs)
    res["first_errors"] = errs[:5]
    sd = udir / "r60f_fresh"
    if sd.exists():
        for p in sorted(sd.glob("*.png")):
            shutil.copy(p, out / f"{tag}_{p.name}")
        shutil.rmtree(sd, ignore_errors=True)
    return res


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--exe", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--user", default="", help="more user args, comma separated (e.g. --f2.r60_frame=on)")
    ap.add_argument("--timeout", type=float, default=480.0)
    ap.add_argument("--sound", action="store_true", help="Run 61 F: the real audio driver (default: silent)")
    ap.add_argument("--gg-copy", default="", help="Run 61 F: a folder holding a COPY of GG's user folder (e.g. calamity-saves-backup/r61_start): copied into the temp profile first; run 1 = CONTINUE on his save, run 2 = NEW GAME")
    a = ap.parse_args()
    global SOUND
    SOUND = a.sound
    exe = Path(a.exe).resolve()
    out = (ROOT / a.out) if not Path(a.out).is_absolute() else Path(a.out)
    out.mkdir(parents=True, exist_ok=True)
    tmp = Path(tempfile.mkdtemp(prefix="f_r60_fresh_"))
    env = dict(os.environ)
    env["APPDATA"] = str(tmp / "Roaming")
    env["LOCALAPPDATA"] = str(tmp / "Local")
    (tmp / "Roaming").mkdir()
    (tmp / "Local").mkdir()
    real = os.environ.get("APPDATA", "")
    assert real and not env["APPDATA"].lower().startswith(real.lower()), "APPDATA must not be GG's"
    udir = tmp / "Roaming" / "Godot" / "app_userdata" / APP
    extra = [x for x in a.user.split(",") if x]
    before = guard()
    print(f"FRESH exe={exe.name} profile={tmp} (temp; GG's APPDATA untouched) args={extra}")
    print(f"FRESH guard before: {before}")
    alive = udir / "r60f_fresh_alive.txt"
    if a.gg_copy:  # Run 61 F: his settings and save, COPIED (never his live folder); his CONTINUE first, then a NEW GAME on the same copy
        src = Path(a.gg_copy)
        assert src.exists() and "calamity-saves-backup" in str(src).replace("\\", "/"), "--gg-copy must be a backup copy, never GG's live folder"
        shutil.copytree(src, udir, dirs_exist_ok=True)
        print(f"FRESH gg-copy: {src} -> the temp profile")
        code2, wall2 = run_once(exe, env, ["--r60-fresh", "--r60-continue"] + extra, min(a.timeout, 180.0), alive)
        r2 = read_run(udir, out, "run2")
        r2["exit"] = code2
        r2["wall_s"] = round(wall2, 1)
        code1, wall1 = run_once(exe, env, ["--r60-fresh"] + extra, a.timeout, alive)
        r1 = read_run(udir, out, "run1")
        r1["exit"] = code1
        r1["wall_s"] = round(wall1, 1)
        code2 = r2["exit"]
    else:
        code1, wall1 = run_once(exe, env, ["--r60-fresh"] + extra, a.timeout, alive)
        r1 = read_run(udir, out, "run1")
        r1["exit"] = code1
        r1["wall_s"] = round(wall1, 1)
        code2, wall2 = run_once(exe, env, ["--r60-fresh", "--r60-continue"] + extra, min(a.timeout, 180.0), alive)
        r2 = read_run(udir, out, "run2")
    r2["exit"] = code2
    r2["wall_s"] = round(wall2, 1)
    after = guard()
    print(f"FRESH guard after: {after}")
    (out / "fresh.json").write_text(json.dumps({"run1": r1, "run2": r2, "guard_before": before, "guard_after": after, "args": extra}, indent=1))
    for tag, r in (("NEW GAME", r1), ("CONTINUE", r2)):
        print(f"FRESH {tag}: ok={r.get('ok')} why={r.get('why')} exit={r.get('exit')} wall={r.get('wall_s')} s")
        for k in ("title_drawn_s", "new_game_to_control_s", "first_control_scene", "town_s", "yard_s", "new_game_to_yard_s", "new_game_to_first_gate_s", "continue_scene", "continue_s"):
            if k in r:
                print(f"   {k} = {r[k]}")
        print(f"   SCRIPT ERROR lines {r.get('script_errors')}, ERROR lines {r.get('errors')}, debug words {len(r.get('debug_words', []))} {r.get('debug_words', [])[:3]}")
        for e in r.get("first_errors", []):
            print(f"     {e}")
    stills = len(list(out.glob("run*_*.png")))
    ok = bool(r1.get("ok")) and r1.get("script_errors", 1) == 0 and not r1.get("debug_words") and "OK" in after and stills >= 6
    gate = r1.get("first_gate_open_s", -1)
    print(f"FRESH {'PASS' if ok else 'FAIL'}: the yard's first lesson {'reached' if r1.get('ok') else 'NOT reached'} (its gate {'opened' if isinstance(gate, (int, float)) and gate > 0 else 'not opened by the driver'}), {stills} stills, guard {'OK' if 'OK' in after else 'CHANGED'}; CONTINUE -> {r2.get('continue_scene', r2.get('why'))}")
    shutil.rmtree(tmp, ignore_errors=True)
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
