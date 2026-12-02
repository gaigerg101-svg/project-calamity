"""Run 47 lead: THE CENSUS and THE AS-PLAYED NUMBER.

Reads the game's own log of what Desire showed, one JSON object per tick (lane F's line in desire_visual.gd show_drawing, written when the
game gets the user arg --r47census): {"t": tick, "id": <animation or pose id>, "i": <atlas drawing index>, ...}.
Ticks with no line are ticks where Desire's drawing did not change, so the log is expanded by holding the last drawing until the next line.

  python tools/r47lead/census.py <phase label> <log.jsonl> [<more.jsonl> ...] [--md=docs/goal47/CENSUS.md] [--append]

Per id (one row per animation or pose seen): seconds on screen, number of plays, AS PLAYED drawings per second and the longest hold of one
drawing (over every play, the game's stretch and cuts included), the bar it is held to (idle-like or motion), PASS/FAIL, and the score =
seconds x (1 if FAIL else 0). The AS-PLAYED NUMBER of the phase = the share of its logged seconds that sit inside plays which pass:
  motion: >= 12 drawings/s and no drawing held > 5 ticks (one named peak may hold <= 12: not known from a log, so any single hold of 6-12
          ticks counts as the peak once per play);
  idle-like (ids with idle, drift, glide, hover, stalk, crawl, hold, hang, back_idle, loop rows): >= 7.5 drawings/s and no hold > 12.
"""
from __future__ import annotations

import json
import sys
from collections import defaultdict
from pathlib import Path

STAGE = next((a.split("=", 1)[1] for a in sys.argv if a.startswith("--stage=")), "")  # chamber | ledge | fall (F's "st" key)
NOHS = "--nohs" in sys.argv  # Run 47: drop hit-stop ticks (F's "hs": 1) so the number reads drawings, not the game's freezes
IDLE_WORDS = ("idle", "drift", "glide", "hover", "stalk", "crawl", "_hold", "hang", "loop", "downed", "broken", "talk", "final_pose")


def is_idle(i: str) -> bool:
    s = i.lower()
    return any(w in s for w in IDLE_WORDS)


def load(paths: list[str]) -> list[tuple[int, str, int]]:
    rows: list[tuple[int, str, int]] = []
    for p in paths:
        for ln in Path(p).read_text(encoding="utf-8").splitlines():
            ln = ln.strip()
            if not ln.startswith("{"):
                continue
            try:
                d = json.loads(ln)
            except json.JSONDecodeError:
                continue
            if STAGE and str(d.get("st", "")) != STAGE:
                continue
            rows.append((int(d.get("t", 0)), str(d.get("id", "?")), int(d.get("i", -1)) if not (NOHS and d.get("hs")) else -2))
    rows.sort(key=lambda r: r[0])
    return rows


def plays(rows: list[tuple[int, str, int]]) -> list[tuple[str, list[int]]]:
    """Split the per-tick stream into plays: a play = a run of ticks under one id; each tick carries the drawing on screen."""
    out: list[tuple[str, list[int]]] = []
    if not rows:
        return out
    cur_id, cur = rows[0][1], [rows[0][2]]
    for (t0, _, i0), (t1, id1, i1) in zip(rows, rows[1:]):
        gap = max(t1 - t0, 1)
        if gap > 120:  # a pause in the log (a cutscene, a reload): never bridge it
            out.append((cur_id, cur))
            cur_id, cur = id1, [i1]
            continue
        cur.extend([i0] * (gap - 1))
        if id1 != cur_id:
            out.append((cur_id, cur))
            cur_id, cur = id1, [i1]
        else:
            cur.append(i1)
    out.append((cur_id, cur))
    return out


def judge(pid: str, ticks: list[int]) -> tuple[float, int, bool]:
    ticks = [i for i in ticks if i != -2]
    runs: list[int] = []
    for k, i in enumerate(ticks):
        if k and i == ticks[k - 1]:
            runs[-1] += 1
        else:
            runs.append(1)
    dps = len(runs) / max(len(ticks), 1) * 60.0
    hold = max(runs) if runs else 0
    if is_idle(pid):
        ok = dps >= 7.5 and hold <= 12
    else:
        over = sorted(r for r in runs if r > 5)
        ok = dps >= 12.0 and (not over or (len(over) == 1 and over[0] <= 12))
    if len(ticks) < 6:  # a 1-5 tick flash (a hurt snap) is never judged on its own
        ok = True
    return dps, hold, ok


def main() -> int:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    opts = dict(a[2:].split("=", 1) if "=" in a else (a[2:], "1") for a in sys.argv[1:] if a.startswith("--"))
    if len(args) < 2:
        print(__doc__)
        return 1
    label, paths = args[0], args[1:]
    ps = plays(load(paths))
    agg: dict[str, dict] = defaultdict(lambda: {"ticks": 0, "plays": 0, "pass_ticks": 0, "dps": [], "hold": 0})
    total = passed = 0
    for pid, ticks in ps:
        dps, hold, ok = judge(pid, ticks)
        a = agg[pid]
        a["ticks"] += len(ticks)
        a["plays"] += 1
        a["dps"].append((dps, len(ticks)))
        a["hold"] = max(a["hold"], hold)
        if ok:
            a["pass_ticks"] += len(ticks)
            passed += len(ticks)
        total += len(ticks)
    share = passed / total if total else 0.0
    lines = [f"## {label}{' (hit-stop ticks dropped)' if NOHS else ''}: AS PLAYED {share * 100:.0f} % of {total / 60:.1f} s pass ({len(ps)} plays, {len(agg)} ids)", "",
             "| id | kind | seconds | plays | drawings/s (weighted) | longest hold | seconds passing | score (failing s) |", "|---|---|---|---|---|---|---|---|"]
    rows = []
    for pid, a in agg.items():
        w = sum(n for _, n in a["dps"]) or 1
        dps = sum(d * n for d, n in a["dps"]) / w
        fail_s = (a["ticks"] - a["pass_ticks"]) / 60
        rows.append((fail_s, pid, a, dps))
    for fail_s, pid, a, dps in sorted(rows, key=lambda r: -r[0]):
        lines.append(f"| {pid} | {'idle' if is_idle(pid) else 'motion'} | {a['ticks'] / 60:.1f} | {a['plays']} | {dps:.1f} | {a['hold']} | "
                     f"{a['pass_ticks'] / 60:.1f} | {fail_s:.1f} |")
    text = "\n".join(lines) + "\n"
    print(text)
    if "md" in opts:
        p = Path(opts["md"])
        p.parent.mkdir(parents=True, exist_ok=True)
        if "append" in opts and p.exists():
            p.write_text(p.read_text(encoding="utf-8") + "\n" + text, encoding="utf-8", newline="\n")
        else:
            p.write_text(text, encoding="utf-8", newline="\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
