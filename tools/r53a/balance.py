#!/usr/bin/env python3
"""Run 53 lane A (the lead 02:35, lane F's leftover): the real-damage balance of the Snow and Wasteland sub-areas with every R53 row ON vs OFF.
The Run 39 / 44 first-timer bots at REAL damage (never x10): tools/r38/e_room.tscn (Snow) and tools/r38/e_wl_room.tscn (place44), --warm=1,
4 runs x 120 s, the commands lane F used (F's message 02:40; its OFF files for s1 s3 s5 s6 are on main: proofs/r53/f/deaths/<sub>_off.txt).

  python tools/r53a/balance.py run <job> <on|off> [--runs=4]     one job -> proofs/r53/a/balance/<job>_<on|off>.txt
  python tools/r53a/balance.py table                             the table (mean hits, deaths, ON vs OFF) from every file there (+ F's OFF files)
Jobs: s1 s3 s4 s5 s6 j (the Rib Gate) w1 w2 w3 w4.
"""
from __future__ import annotations

import json
import os
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
OUT = ROOT / "proofs" / "r53" / "a" / "balance"
F_OFF = Path("C:/Users/gaige/calamity-demo-3/proofs/r53/f/deaths")  # lane F's OFF runs (main, read only)
ROWS_ON = ["--f2.r53_flow=true", "--f2.r53_audio=true", "--f2.r53_world_anim=true", "--f2.r53_look=true"]
ROWS_OFF = ["--f2.r53_flow=false", "--f2.r53_audio=false", "--f2.r53_world_anim=false", "--f2.r53_look=false"]
SNOW = {"s1": ("trail", 200, 320), "s3": ("falls", 200, 320), "s4": ("ridge", 100, 320), "s5": ("ridge", 1300, 320), "s6": ("mountain", 200, -760),
        "j": ("join", 100, 320)}
WL = {"w1": (0, 3210, 96, 320), "w2": (2810, 7851, 3250, 320), "w3": (7451, 15031, 7891, 320), "w4": (14631, 18150, 15071, 320)}  # w2-w4 count from 400 px before the sub-area: the bot steps back to fight and a step out of the window ended the run in 1 s


def cmd_for(job: str, on: bool, runs: int, only: str = "") -> list[str]:
    rows = ROWS_ON if on else ROWS_OFF
    if only:  # the split by row: just this one R53 row ON, every other OFF
        rows = [r if r.split("=")[0] == "--f2." + only else r.split("=")[0] + "=false" for r in ROWS_ON]
    if job in SNOW:
        scene, x, y = SNOW[job]
        return ["--headless", "--fixed-fps", "60", "--path", str(ROOT), "res://tools/r38/e_room.tscn", "--", f"--scene={scene}", f"--sub={job}",
                f"--x={x}", f"--y={y}", f"--runs={runs}", "--secs=120", "--warm=1"] + rows
    x0, x1, x, y = WL[job]
    return ["--headless", "--fixed-fps", "60", "--path", str(ROOT), "res://tools/r38/e_wl_room.tscn", "--", "--scene=w44", f"--sub={job}",
            f"--xlo={x0}", f"--xhi={x1}", f"--x={x}", f"--y={y}", f"--runs={runs}", "--secs=120", "--warm=1"] + rows


def parse(text: str) -> dict:
    m = re.findall(r"R39E ROOMS .* hits=\[([^\]]*)\] mean_hits=([0-9.]+)", text)
    runs = re.findall(r"R39E ROOM \S+ \S+ run=\d+ (\{.*\})", text)
    deaths = 0
    results = []
    for r in runs:
        try:
            d = json.loads(r)
        except json.JSONDecodeError:
            continue
        results.append(str(d.get("result", "")))
        if str(d.get("result", "")) in ("dead", "died", "death"):
            deaths += 1
    if not m:
        return {"ok": False}
    hits = [int(h) for h in m[-1][0].split(",") if h.strip() != ""]
    return {"ok": True, "hits": hits, "mean": float(m[-1][1]), "deaths": deaths, "results": results}


def run(job: str, onoff: str, runs: int, only: str = "") -> int:
    from godot_slot import run_godot
    os.environ.setdefault("CALAMITY_RUN_DIR", "r53")
    os.environ.setdefault("CALAMITY_USER_TAG", "calamity-demo-3-r53a")
    os.environ.setdefault("CALAMITY_GODOT_SLOT", r"Local\CalamityGodotR53A")
    OUT.mkdir(parents=True, exist_ok=True)
    r = run_godot(cmd_for(job, onoff == "on", runs, only), timeout_s=290 if runs <= 4 else 590)
    if only:
        onoff = "only_" + only
    keep = [ln for ln in (r.stdout or "").splitlines() if ln.startswith("R39E") or ln.startswith("R41E") or ln.startswith("R44E") or "SCRIPT ERROR" in ln]
    (OUT / f"{job}_{onoff}{'_x' + str(runs) if runs != 4 else ''}.txt").write_text("\n".join(keep) + "\n", encoding="utf-8", newline="\n")
    p = parse("\n".join(keep))
    print(job, onoff, json.dumps(p), "timed out" if r.timed_out else "")
    return 0 if p.get("ok") else 1


def table() -> int:
    rows = []
    for job in list(SNOW) + list(WL):
        cell = {}
        for oo in ("off", "on"):
            f = OUT / f"{job}_{oo}_x8.txt"  # an 8-run rerun (a sub that moved > 0.5) wins
            if not f.exists():
                f = OUT / f"{job}_{oo}.txt"
            src = "A"
            if not f.exists() and oo == "off" and (F_OFF / f"{job}_off.txt").exists():
                f = F_OFF / f"{job}_off.txt"
                src = "F"
            cell[oo] = (parse(f.read_text(encoding="utf-8", errors="replace")) if f.exists() else {"ok": False}, src)
        rows.append((job, cell))
    lines = ["| sub-area | OFF hits (mean) | OFF deaths | ON hits (mean) | ON deaths | verdict |", "|---|---|---|---|---|---|"]
    for job, cell in rows:
        off, so = cell["off"]
        on, _s = cell["on"]
        fmt = lambda p: (f"{p['hits']} ({p['mean']:.2f})" if p.get("ok") else "-")
        dd = lambda p: (str(p["deaths"]) if p.get("ok") else "-")
        verdict = "-"
        if on.get("ok"):
            verdict = "OVER 2 ON" if on["mean"] > 2.0 else ("ok")
            if off.get("ok") and on["mean"] - off["mean"] > 0.5:
                verdict += " (moved > 0.5: rerun x8)"
        lines.append(f"| {job} | {fmt(off)}{' [F]' if so == 'F' else ''} | {dd(off)} | {fmt(on)} | {dd(on)} | {verdict} |")
    print("\n".join(lines))
    return 0


if __name__ == "__main__":
    a = sys.argv[1:]
    opts = dict(x[2:].split("=", 1) for x in a if x.startswith("--") and "=" in x)
    pos = [x for x in a if not x.startswith("--")]
    if pos and pos[0] == "run":
        raise SystemExit(run(pos[1], pos[2], int(opts.get("runs", "4")), opts.get("only", "")))
    raise SystemExit(table())
