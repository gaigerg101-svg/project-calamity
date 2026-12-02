#!/usr/bin/env python3
"""What the hero actually drew, tick by tick (night 01, art lane).

Reads Bridge logs written by tools/capture.py (rows[i]["Visual"] = animation + drawing on screen,
rows[i]["Hero"] = movement state) and prints, per log:
  - which animations appeared and for how many ticks
  - how long each drawing stayed up (the rule: at least 2 ticks, except an instant reaction to input)
  - state -> animation changes (the first tick after the state change that the drawing changed = latency)

    python tools/bake_vischeck.py proofs/n1/hero_locomotion/tour_log.json [...] [--out proofs/n1/hero_locomotion/visual_check.md]
"""
from __future__ import annotations

import argparse
import json
import sys
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
INSTANT = {"dash", "dash_air", "takeoff", "rise", "hurt", "death", "respawn", "pogo", "mantle", "land", "hard_land", "drop_through"}


def analyse(path: Path) -> tuple[list[str], dict]:
    rows = json.loads(path.read_text(encoding="utf-8"))["rows"]
    lines: list[str] = [f"### {path.name} ({len(rows)} ticks)"]
    seq = [(r.get("Visual", {}).get("anim", "?"), r.get("Visual", {}).get("frame", -1), r["Hero"]["state"]) for r in rows]
    if not any(r.get("Visual") for r in rows):
        return lines + ["no Visual rows in this log (captured before HeroVisual logged them)"], {}
    anims = Counter(a for a, _f, _s in seq)
    lines.append("animations on screen (ticks): " + ", ".join(f"{a} {n}" for a, n in anims.most_common()))
    # drawing run lengths
    runs: list[tuple[str, int, int, int]] = []  # anim, frame, length, start tick
    start = 0
    for i in range(1, len(seq) + 1):
        if i == len(seq) or seq[i][:2] != seq[start][:2]:
            runs.append((seq[start][0], seq[start][1], i - start, start))
            start = i
    short = [r for r in runs if r[2] < 2 and r[3] > 0 and r[3] + r[2] < len(seq)]
    # a 1-tick drawing is fine when the NEXT drawing belongs to an instant reaction (input response beats 30 fps)
    bad = []
    for k, r in enumerate(runs):
        if r in short:
            nxt = runs[k + 1][0] if k + 1 < len(runs) else ""
            if nxt not in INSTANT and r[0] not in INSTANT:
                bad.append(r)
    lines.append(f"drawings shown: {len(runs)}; shortest {min(r[2] for r in runs[1:-1]) if len(runs) > 2 else '-'} tick(s); "
                 f"1-tick drawings: {len(short)} (not excused by an instant reaction: {len(bad)})")
    for r in bad[:8]:
        lines.append(f"  tick {r[3]}: {r[0]} drawing {r[1]} was up for {r[2]} tick")
    # state changes
    changes = []
    last = seq[0]
    for i, cur in enumerate(seq):
        if cur[2] != last[2]:
            changes.append(f"  tick {i}: state {last[2]} -> {cur[2]}, drawing {last[0]} -> {cur[0]}")
        last = cur
    lines += changes[:24]
    stats = {"ticks": len(rows), "short_unexcused": len(bad), "anims": dict(anims)}
    return lines, stats


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("logs", nargs="+")
    ap.add_argument("--out", default="")
    a = ap.parse_args()
    out: list[str] = ["# Hero visual check (from Bridge logs)", ""]
    worst = 0
    for lg in a.logs:
        lines, st = analyse(Path(lg))
        out += lines + [""]
        worst += st.get("short_unexcused", 0)
    text = "\n".join(out)
    print(text)
    if a.out:
        Path(a.out).write_bytes((text + chr(10)).encode("utf-8"))
    return 0 if worst == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
