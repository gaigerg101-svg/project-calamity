#!/usr/bin/env python3
"""Run 37 W: the length proof. One Godot run of the snow probe per (piece, style); the table is built from the bot's own report line.

  python tools/r37w/length_table.py run <piece> <style> [--secs=420] [--noenemies]     # appends one row to proofs/r37/w/length/rows.json
  python tools/r37w/length_table.py table                                              # prints the markdown table (and writes docs/goal37/LENGTH_TABLE.md)

pieces: trail (S1+S2), falls (S3), ridge (S4+S5), mountain (S6), join (J). styles: person (a careful player: stops a beat to look, waits in the lee for a clear
window, fights what stands in his way) and dash (a runner: no stops, the layout's route as fast as the hero can). God mode (the probe's --god=1), real enemies when
data/snow/enemies.json maps them (E's scenes), assists counted, never hidden. A person is ~2x the bot (first-time reading, deaths): the table says what the BOT did.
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
os.environ.setdefault("CALAMITY_RUN_DIR", "r37")
os.environ.setdefault("CALAMITY_GODOT_SLOT", r"Local\CalamityGodotR37W")
_RD = os.environ.get("CALAMITY_RUN_DIR", "r37")
OUT = ROOT / "proofs" / (_RD if _RD in ("r38", "r41") else "r37") / "w" / "length"  # Run 41: its own rows (the human style)
SCENES = {"trail": "res://rooms/snow/trail.tscn", "falls": "res://rooms/snow/falls.tscn", "ridge": "res://rooms/snow/ridge.tscn",
          "mountain": "res://rooms/snow/mountain.tscn", "join": "res://rooms/snow/join.tscn"}
SUBS = {"trail": ["s1", "s2"], "falls": ["s3"], "ridge": ["s4", "s5"], "mountain": ["s6"], "join": ["j"]}
NAMES = {"s1": "S1 the Fir Line", "s2": "S2 the Cairn Trail", "s3": "S3 the Frozen Falls", "s4": "S4 the Waystation", "s5": "S5 the Aurora Ridge", "s6": "S6 the Hollow Mountain", "j": "J the Rib Gate"}
TARGET = {"s1": 2.0, "s2": 3.5, "s3": 3.5, "s4": 1.0, "s5": 4.5, "s6": 2.5, "j": 0.5}


def run(piece: str, style: str, secs: int, noenemies: bool, real: bool = False) -> None:
    from godot_slot import run_godot
    OUT.mkdir(parents=True, exist_ok=True)
    args = ["--path", str(ROOT), "--resolution", "640x360", "--windowed", "--audio-driver", "Dummy", "res://rooms/snow/_build/snow_probe.tscn", "--",
            f"--scene={SCENES[piece]}", f"--secs={secs}", f"--style={style}", "--god=0" if real else "--god=1", "--kit=grapple,double_jump,dash"] + (["--noenemies"] if noenemies else []) + (["--r38=1"] if os.environ.get("SNOW_R38") else [])
    t0 = time.time()
    r = run_godot(args, timeout_s=secs + 120)
    txt = r.stdout
    m = re.search(r"SNOW BOT (.*)", txt)
    pm = re.search(r"SNOW PROBE (t=.*)", txt)
    row = {"piece": piece, "style": style + ("_real" if real else ""), "enemies": not noenemies, "wall_s": round(time.time() - t0), "bot": m.group(1).strip() if m else "", "probe": pm.group(1).strip() if pm else "",
           "fails": [ln.strip() for ln in txt.splitlines() if ln.startswith("  fail") or ln.startswith("  ASSIST")][:12]}
    rows_p = OUT / "rows.json"
    rows = json.loads(rows_p.read_text()) if rows_p.exists() else []
    rows = [x for x in rows if not (x["piece"] == piece and x["style"] == row["style"] and x["enemies"] == row["enemies"])] + [row]
    rows_p.write_text(json.dumps(rows, indent=1))
    print(row["bot"])
    print(row["probe"])


def parse(bot: str) -> dict:
    d = {}
    for k in ("total", "falls", "hooks", "assists", "teleports", "gust_wait"):
        mm = re.search(k + r"=([\d.]+)", bot)
        if mm:
            d[k] = float(mm.group(1))
    for sub in ("s1", "s2", "s3", "s4", "s5", "s6", "j"):
        mm = re.search(r"\b" + sub + r"=(\d+)s", bot)
        if mm:
            d[sub] = int(mm.group(1))
    mm = re.search(r"route=(\d+)/(\d+)", bot)
    if mm:
        d["route"] = (int(mm.group(1)), int(mm.group(2)))
    return d


def table() -> str:
    rows = json.loads((OUT / "rows.json").read_text())
    cps = {}
    for piece in SCENES:
        p = ROOT / "data" / "snow" / f"{piece}.json"
        if p.exists():
            dd = json.loads(p.read_text())
            n = len(dd.get("checkpoints", [])) + sum(1 for i in dd.get("items", []) if i["k"] in ("lantern", "shrine"))
            cps[piece] = n
    lines = ["| sub-area | target min | person (bot) s | dash (bot) s | assists p/d | falls p/d | deaths (real damage, person) | checkpoints + rests (piece) |", "|---|---|---|---|---|---|---|---|"]
    tp = td = 0
    for piece, subs in SUBS.items():
        P = next((parse(r["bot"]) for r in rows if r["piece"] == piece and r["style"] == "person" and r["enemies"]), {})
        D = next((parse(r["bot"]) for r in rows if r["piece"] == piece and r["style"] == "dash" and r["enemies"]), {})
        R = next((r for r in rows if r["piece"] == piece and r["style"] == "person_real" and r["enemies"]), None)
        deaths = re.search(r"deaths=(\d+)", R["probe"]).group(1) if R and re.search(r"deaths=(\d+)", R["probe"]) else "-"
        rtime = parse(R["bot"]).get("total") if R else None
        for s in subs:
            a, b = P.get(s), D.get(s)
            tp += a or 0
            td += b or 0
            lines.append("| %s | %.1f | %s | %s | %s/%s | %s/%s | %s%s | %s |" % (NAMES[s], TARGET[s], a if a is not None else "-", b if b is not None else "-", int(P.get("assists", 0)) if P else "-",
                                                                          int(D.get("assists", 0)) if D else "-", int(P.get("falls", 0)) if P else "-", int(D.get("falls", 0)) if D else "-",
                                                                          deaths, (" (piece %ds)" % rtime) if rtime else "", cps.get(piece, "-")))
    lines.append("| **total (built pieces)** | %.1f | %d s = %.1f min | %d s = %.1f min | | | |" % (sum(TARGET[s] for ss in SUBS.values() for s in ss), tp, tp / 60.0, td, td / 60.0))
    return "\n".join(lines)


def main() -> int:
    if len(sys.argv) >= 4 and sys.argv[1] == "run":
        secs = int(next((a.split("=")[1] for a in sys.argv if a.startswith("--secs=")), "420"))
        run(sys.argv[2], sys.argv[3], secs, "--noenemies" in sys.argv, "--real" in sys.argv)
        return 0
    if len(sys.argv) >= 2 and sys.argv[1] == "table":
        t = table()
        print(t)
        (ROOT / "docs" / "goal37" / "LENGTH_TABLE.md").write_text("# Length table (SnowBot on the layouts' own routes, god mode, E's enemies when mapped)\n\n" + t + "\n", encoding="utf-8")
        return 0
    print(__doc__)
    return 64


if __name__ == "__main__":
    sys.exit(main())
