#!/usr/bin/env python3
"""Run 62 T (the joins between areas, Run 58's flow table read again with the rows ON): the seconds WITHOUT CONTROL at each join of two areas.

    python tools/r62t/joins.py [--segs=forest,deep,snow,wasteland,cairnspire] [--rows=on|off] [--label=x]
    python tools/r62t/joins.py --read=<walk dir> [...]          (read a walk already made)

Each segment is a capture-free walk (tools/bots/walkthrough.py --nocap=1, the probe tools/r60o/probe.gd noting control on/off) from a JUMP TO
beat a little before a join to a little after it (each <= 5 min). For every "enter <ctx>" whose AREA differs from the last one's (the area of a
context: its prefix, see AREA_OF), the table prints the seconds from the last tick of control in the old area to the first tick of control in
the new one, and the worst single no-control span inside the first 10 s of the new area (the title must add none). Bar: a join <= 1.5 s
(a fade out and in), nothing over 1.0 s inside the first 10 s that is not a fight's own intro.
"""
from __future__ import annotations

import json
import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SEGS = {
    # name: (start beat, stop_at ctx prefix, max s)

    "yard": ("t59_11", "forest:s0", 200),  # THE WEAPON -> the road (no evening with NO DIALOGUE) -> the Forest
    "deep": ("deep_end", "snow:trail:s1", 300),  # the Deep's end -> the Rot Serpent -> the climb out -> the Snow  # the Rot Serpent -> the climb out -> the Snow
    "snow": ("snow_s6", "wasteland:place44", 280),  # Rimefang -> the Rib Gate -> the Wasteland
    "cairnspire": ("wasteland_r57", "cairnspire", 280),  # the Iron Procession -> the card -> Cairnspire
}


def area_of(ctx: str) -> str:
    c = ctx.split(" ")[0]
    if c.startswith("story") or c == "road" or c.startswith("title"):
        return "home"
    if c.startswith("forest:boss") or c.startswith("join") or c.startswith("deep"):
        return "deep"
    if c.startswith("forest:card") or c.startswith("cairnspire"):
        return "cairnspire"
    if c.startswith("forest"):
        return "forest"
    if c.startswith("snow"):
        return "snow"
    if c.startswith("wasteland"):
        return "wasteland"
    return c


def read(wd: Path) -> list[dict]:
    so = (wd / "walk_stdout.txt").read_text(encoding="utf-8", errors="replace").splitlines()
    ev: list[dict] = []
    for ln in so:
        if not ln.startswith("WALK "):
            continue
        parts = ln.split(" ", 2)
        try:
            t = float(parts[1])
        except (ValueError, IndexError):
            continue
        w = parts[2] if len(parts) > 2 else ""
        if w.startswith("R60O "):
            try:
                o = json.loads(w[5:])
            except json.JSONDecodeError:
                continue
            if o.get("ev") == "control":
                ev.append({"t": t, "ev": "control", "on": int(o.get("on", 0))})
        elif w.startswith("enter "):
            ev.append({"t": t, "ev": "enter", "ctx": w[6:]})
        elif w.startswith("R62T BLACK "):
            ev.append({"t": t, "ev": "black", "what": w})
        elif w.startswith("R62_TITLE") or "R62_TITLE" in w:
            ev.append({"t": t, "ev": "title", "what": w})
    for ln in so:
        if ln.startswith("R62_TITLE "):
            ev.append({"t": -1.0, "ev": "title", "what": ln})
    return ev


def table(ev: list[dict], label: str) -> list[str]:
    rows: list[str] = []
    last_area = ""
    ctrl = False
    last_on_t = 0.0
    spans: list[tuple[float, float]] = []
    off_t = None
    for e in ev:
        if e["ev"] == "control":
            if e["on"] == 0 and ctrl:
                off_t = e["t"]
            elif e["on"] == 1 and not ctrl and off_t is not None:
                spans.append((off_t, e["t"]))
                off_t = None
            ctrl = bool(e["on"])
            if ctrl:
                last_on_t = e["t"]
    joins = []
    for e in ev:
        if e["ev"] != "enter":
            continue
        a = area_of(e["ctx"])
        if last_area and a != last_area and a not in ("", "title"):
            joins.append((last_area, a, e["t"], e["ctx"]))
        last_area = a or last_area
    for (a0, a1, t, ctx) in joins:
        gap = next(((s0, s1) for (s0, s1) in spans if s0 <= t <= s1 + 0.05), None)
        gap_s = (gap[1] - gap[0]) if gap else 0.0
        worst = max((s1 - s0 for (s0, s1) in spans if t < s0 < t + 10.0 and (gap is None or s0 > gap[1])), default=0.0)
        rows.append(f"| {label} | {a0} -> {a1} | {ctx} @{t:.1f} | {gap_s:.2f} | {worst:.2f} | {'OK' if gap_s <= 1.5 and worst <= 1.0 else 'OVER'} |")
    return rows


def main(argv: list[str]) -> int:
    a = dict(x[2:].split("=", 1) for x in argv if x.startswith("--") and "=" in x)
    print("| segment | join | entered | seconds without control at the join | worst span in its first 10 s | bar |")
    print("|---|---|---|---|---|---|")
    if "read" in a:
        for r in table(read(Path(a["read"])), Path(a["read"]).name):
            print(r)
        return 0
    rows_on = a.get("rows", "on")
    env = dict(os.environ)
    env.setdefault("CALAMITY_RUN_DIR", "r62")
    env.setdefault("CALAMITY_USER_TAG", "calamity-demo-3-r62t")
    env.setdefault("CALAMITY_GODOT_SLOT", r"Local\CalamityGodotR62T")
    head = subprocess.run(["git", "rev-parse", "--short=8", "HEAD"], cwd=ROOT, capture_output=True, text=True).stdout.strip()
    for name in a.get("segs", ",".join(SEGS)).split(","):
        start, stop, mx = SEGS[name]
        label = f"tj_{name}_{rows_on}"
        cmd = [sys.executable, str(ROOT / "tools" / "bots" / "walkthrough.py"), f"--build={label}", f"--start={start}", f"--stop_at={stop}",
               f"--max={mx}", "--nocap=1", "--probe=res://tools/r62t/black_probe.gd", "--timeout=300", "--class=sword",
               f"--f2.r62_no_dialogue={rows_on}", f"--f2.r62_titles={rows_on}"]
        subprocess.run(cmd, cwd=str(ROOT), env=env, capture_output=True, text=True)
        wd = ROOT / "proofs" / env["CALAMITY_RUN_DIR"] / f"walk_{label}_{head}"
        if not (wd / "walk_stdout.txt").exists():
            print(f"| {name} | (no walk) | | | | |")
            continue
        for r in table(read(wd), name):
            print(r)
        blacks = [ln[5:] for ln in (wd / "walk_stdout.txt").read_text(encoding="utf-8", errors="replace").splitlines() if "R62T BLACK " in ln]
        print(f"|   | black: {'; '.join(blacks) or 'none'} | | | | |")
        titles = [ln for ln in (wd / "walk_stdout.txt").read_text(encoding="utf-8", errors="replace").splitlines() if ln.startswith("R62_TITLE ")]
        print(f"|   | titles: {'; '.join(titles) or 'none'} | | | | |")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
