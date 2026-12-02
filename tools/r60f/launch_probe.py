"""Run 60 F (M1): the EXE's real launch on this PC, measured from outside the game.

Starts an exported exe with APPDATA and LOCALAPPDATA moved to a fresh temp folder (NEVER GG's profile: his saves are untouchable), on top
(--always-on-top) and grabs its client area from the screen ~20 times a second for --secs seconds. Prints:
  window   = process start -> its window exists
  first    = process start -> the first grab that is not one flat colour (a splash or the game's first frame)
  game     = process start -> the first grab that looks like the title scene (the night sky), not a splash
  (the drawn title is read by eye from the kept full grabs: the entries and the backdrop up)
  stalls   = from the first game frame on: runs of identical grabs (no new frame presented) longer than 100 ms, worst first
Keeps every 5th grab (JPEG, half size) in --out for the lead's eye, plus a contact sheet. Run twice on the same temp folder (--runs=2):
run 1 = a stranger's cold first launch (no shader cache), run 2 = a second launch.

  python tools/r60f/launch_probe.py --exe C:/Users/gaige/calamity-demo-3/builds/calamity_r59.exe --out proofs/r60/f/launch_r59 --runs=2
"""
from __future__ import annotations

import argparse
import ctypes
import json
import os
import shutil
import subprocess
import sys
import tempfile
import time
from ctypes import wintypes
from pathlib import Path

import numpy as np
from PIL import Image, ImageGrab

user32 = ctypes.windll.user32
user32.SetProcessDPIAware()
EnumWindowsProc = ctypes.WINFUNCTYPE(wintypes.BOOL, wintypes.HWND, wintypes.LPARAM)


def find_window(pid: int) -> int:
    found: list[int] = []

    def cb(hwnd: int, _l: int) -> bool:
        p = wintypes.DWORD()
        user32.GetWindowThreadProcessId(hwnd, ctypes.byref(p))
        if p.value == pid and user32.IsWindowVisible(hwnd):
            r = wintypes.RECT()
            user32.GetClientRect(hwnd, ctypes.byref(r))
            if r.right - r.left >= 320:
                found.append(hwnd)
        return True

    user32.EnumWindows(EnumWindowsProc(cb), 0)
    return found[0] if found else 0


def client_box(hwnd: int) -> tuple[int, int, int, int]:
    r = wintypes.RECT()
    user32.GetClientRect(hwnd, ctypes.byref(r))
    pt = wintypes.POINT(0, 0)
    user32.ClientToScreen(hwnd, ctypes.byref(pt))
    return pt.x, pt.y, pt.x + r.right, pt.y + r.bottom


def one_run(exe: Path, env: dict[str, str], secs: float, out: Path, tag: str, extra: list[str] | None = None) -> dict:
    out.mkdir(parents=True, exist_ok=True)
    t0 = time.perf_counter()
    proc = subprocess.Popen([str(exe), "--always-on-top"] + (["--"] + extra if extra else []), env=env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    hwnd = 0
    t_window = -1.0
    grabs: list[tuple[float, np.ndarray]] = []
    kept: list[tuple[float, Image.Image]] = []
    n = 0
    try:
        while time.perf_counter() - t0 < secs:
            if proc.poll() is not None:
                break
            if not hwnd:
                hwnd = find_window(proc.pid)
                if hwnd:
                    t_window = time.perf_counter() - t0
                else:
                    time.sleep(0.02)
                    continue
            box = client_box(hwnd)
            t = time.perf_counter() - t0
            full = n % 12 == 0
            cx, cy = (box[0] + box[2]) // 2, (box[1] + box[3]) // 2
            sub = box if full else (cx - 240, cy - 200, cx + 240, cy + 70)  # a small grab (the logo, the ribbon, the rain) is fast: ~20 grabs a second
            try:
                im = ImageGrab.grab(bbox=sub, all_screens=True)
            except OSError:
                time.sleep(0.01)
                continue
            if full:
                kept.append((t, im.convert("RGB").resize((im.width // 2, im.height // 2), Image.NEAREST)))
                w, h = im.width, im.height
                im = im.crop((w // 2 - 240, h // 2 - 200, w // 2 + 240, h // 2 + 70))
            small = np.asarray(im.convert("RGB"), dtype=np.int16)
            grabs.append((t, small))
            n += 1
    finally:
        if proc.poll() is None:
            proc.terminate()  # this exact child only (Popen handle = its PID)
            try:
                proc.wait(timeout=10)
            except subprocess.TimeoutExpired:
                proc.kill()
    res: dict = {"tag": tag, "window": round(t_window, 2), "grabs": len(grabs), "pid": proc.pid}
    if not grabs:
        return res
    def phase(g: np.ndarray) -> str:
        m = g.reshape(-1, 3).mean(axis=0)
        if g.std() < 2.0:
            return "blank"
        if abs(m[2] - m[0]) < 4.0 and abs(m[1] - m[0]) < 4.0:
            return "splash"  # Godot's boot splash: neutral grey with the logo
        return "game"
    phases = [phase(g) for _t, g in grabs]
    first = next((i for i, p in enumerate(phases) if p != "blank"), -1)
    game = next((i for i, p in enumerate(phases) if p == "game"), -1)
    res["first"] = round(grabs[first][0], 2) if first >= 0 else -1
    res["splash"] = round(grabs[phases.index("splash")][0], 2) if "splash" in phases else -1
    res["game"] = round(grabs[game][0], 2) if game >= 0 else -1
    timeline: list[list] = []
    stalls: list[tuple[float, float]] = []
    if game >= 0:
        i = game
        while i < len(grabs) - 1:
            j = i
            while j + 1 < len(grabs) and np.array_equal(grabs[j + 1][1], grabs[i][1]):
                j += 1
            if j > i:
                dur = grabs[j + 1][0] - grabs[i][0] if j + 1 < len(grabs) else grabs[j][0] - grabs[i][0]
                if dur > 0.1:
                    stalls.append((round(grabs[i][0], 2), round(dur * 1000.0)))
            i = j + 1
    res["stalls_over_100ms"] = len(stalls)
    res["stalls"] = stalls
    res["worst_stalls"] = sorted(stalls, key=lambda s: -s[1])[:6]
    res["phases"] = [[round(grabs[k][0], 2), phases[k]] for k in range(len(grabs)) if k == 0 or phases[k] != phases[k - 1]]
    gaps = [grabs[k + 1][0] - grabs[k][0] for k in range(len(grabs) - 1)]
    res["grab_gap_ms_median"] = round(float(np.median(gaps)) * 1000.0) if gaps else -1
    for t, im in kept:
        im.save(out / f"{tag}_{t:06.2f}.jpg", quality=80)
    if kept:
        cols = 8
        w, h = kept[0][1].width // 2, kept[0][1].height // 2
        rows = (len(kept) + cols - 1) // cols
        sheet = Image.new("RGB", (cols * w, rows * h))
        for k, (_t, im) in enumerate(kept):
            sheet.paste(im.resize((w, h), Image.NEAREST), ((k % cols) * w, (k // cols) * h))
        sheet.save(out / f"{tag}_sheet.jpg", quality=80)
    return res


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--exe", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--secs", type=float, default=40.0)
    ap.add_argument("--runs", type=int, default=2)
    ap.add_argument("--trace", action="store_true", help="pass --r60-trace and read the in-game frame trace back")
    ap.add_argument("--user", default="", help="more user args for the game, comma separated (e.g. --f2.r60_frame=on)")
    a = ap.parse_args()
    exe = Path(a.exe)
    tmp = Path(tempfile.mkdtemp(prefix="f_r60_launch_"))
    env = dict(os.environ)
    env["APPDATA"] = str(tmp / "Roaming")
    env["LOCALAPPDATA"] = str(tmp / "Local")
    (tmp / "Roaming").mkdir()
    (tmp / "Local").mkdir()
    real = os.environ.get("APPDATA", "")
    assert real and not env["APPDATA"].lower().startswith(real.lower()), "APPDATA must not be GG's"
    print(f"LAUNCH exe={exe} profile={tmp} (temp; GG's APPDATA untouched)")
    out = Path(a.out)
    results = []
    for r in range(a.runs):
        extra = ([x for x in a.user.split(",") if x] if a.user else []) + (["--r60-trace"] if a.trace else [])
        res = one_run(exe, env, a.secs, out, f"run{r + 1}", extra)
        tf = tmp / "Roaming" / "Godot" / "app_userdata" / "Project Calamity (Demo 3)" / "r60f_launch.json"
        if a.trace and tf.exists():
            tr = json.loads(tf.read_text())
            longs = [row for row in tr["rows"] if row[1] > 100.0]
            res["trace"] = {"first_tick_s": tr["first_tick_s"], "intro_done_s": tr["intro_done_s"], "worst_intro_ms": tr["worst_intro_ms"], "over_100": tr["over_100"], "long": longs[:12]}
            shutil.copy(tf, out / f"run{r + 1}_trace.json")
            tf.unlink()
        results.append(res)
        print("LAUNCH " + json.dumps(res))
        time.sleep(2.0)
    (out / "launch.json").write_text(json.dumps(results, indent=1))
    shutil.rmtree(tmp, ignore_errors=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
