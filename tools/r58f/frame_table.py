#!/usr/bin/env python3
"""Run 58 F: THE WORST-FRAME TABLE per place from one walk's log (capture-free walks: `walkthrough.py --nocap=1`).

  python tools/r58f/frame_table.py <walk dir | walk_log.json> [--md=<out.md>] [--over=100] [--label=<name>]

Per place (the walk's context, first two slices: `forest:s5`, `snow:join`, `story:home`):
  start   the worst frame of the room's START: from 3 ticks before each `enter` (the cut's own frame is still counted to the place before:
          the walk keys a frame by the context it began in) to 60 ticks after it; the worst over every entry of that place.
          Needs the walk's `r58f_slow` / `r58f_enters` (the R58F hunk in tools/bots/walkthrough.gd: every frame over 20 ms by its tick).
          Without them (an older walk): "n/a" (the room's max is still read).
  max     the room's worst frame over its whole stay (the walk's own `perf_uncapped_incl_captures`), p95 and frames beside it.
  at      the tick (s) of the start's worst frame, and how many ticks after the enter it fell (negative = the cut frame).
A row is OVER when its start is over --over ms (default 100: the brief's bar). Frames the walk marks heavy (its own scans) are listed as
`bot?` and never counted (they hold the bot's own cost). Exit 0 always (a table, not a gate); the last line counts the OVER rows.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path


def place_of(ctx: str) -> str:
    parts = ctx.split(":")
    return ":".join(parts[:2]) if len(parts) > 1 else parts[0]


def load(p: Path) -> dict:
    f = p / "walk_log.json" if p.is_dir() else p
    return json.loads(f.read_text(encoding="utf-8"))


def table(j: dict, over: float) -> tuple[list[dict], bool]:
    perf: dict = j.get("perf_uncapped_incl_captures", {}) or {}
    slow: list = j.get("r58f_slow", []) or []
    enters: list = j.get("r58f_enters", []) or []
    has_start = bool(enters)
    rows: dict[str, dict] = {}
    order: list[str] = []

    def row(pl: str) -> dict:
        if pl not in rows:
            rows[pl] = {"place": pl, "start": None, "start_tick": None, "start_rel": None, "enters": 0, "bot": 0.0}
            order.append(pl)
        return rows[pl]

    for e in enters:
        tick, ctx = int(e[0]), str(e[1])
        pl = place_of(ctx)
        r = row(pl)
        r["enters"] += 1
        worst, wt = 0.0, None
        for s in slow:
            st, ms = int(s[0]), float(s[1])
            heavy = len(s) > 3 and bool(s[3])
            if tick - 3 <= st <= tick + 60:
                if heavy:
                    r["bot"] = max(r["bot"], ms)
                    continue
                if ms > worst:
                    worst, wt = ms, st
        if r["start"] is None or worst > r["start"]:
            r["start"] = worst
            r["start_tick"] = wt
            r["start_rel"] = (wt - tick) if wt is not None else None
    if not has_start:  # an older walk: the places from the timeline's `enter` notes, in order
        for e in j.get("timeline", []):
            w = str(e.get("what", ""))
            if w.startswith("enter "):
                row(place_of(w[6:]))
    for pl, p in perf.items():
        r = row(pl)
        r["max"] = float(p.get("max_ms", 0))
        r["p95"] = float(p.get("p95_ms", 0))
        r["frames"] = int(p.get("frames", 0))
    out = [rows[k] for k in order]
    for r in out:
        r["over"] = has_start and r["start"] is not None and r["start"] > over
    return out, has_start


def render(rows: list[dict], has_start: bool, over: float, label: str, j: dict) -> str:
    lines = [f"### Worst frames per place: {label} (result {j.get('result')}, {j.get('seconds')} s; start = 3 ticks before `enter` to 60 after)",
             "| place | start ms | at (s, ticks after enter) | room max ms | p95 | frames | enters | |",
             "|---|---|---|---|---|---|---|---|"]
    n_over = 0
    for r in rows:
        st = "n/a" if not has_start or r["start"] is None else f"{r['start']:.0f}"
        at = "" if r.get("start_tick") is None else f"{r['start_tick'] / 60.0:.1f} s ({r['start_rel']:+d})"
        mark = "OVER" if r.get("over") else ""
        if r.get("bot"):
            mark += f" bot? {r['bot']:.0f}"
        n_over += 1 if r.get("over") else 0
        lines.append(f"| {r['place']} | {st} | {at} | {r.get('max', 0):.0f} | {r.get('p95', 0):.0f} | {r.get('frames', 0)} | {r['enters']} | {mark.strip()} |")
    lines.append(f"OVER {over:.0f} ms at the start: {n_over} of {len(rows)} places" + ("" if has_start else " (no start data: an older walk)"))
    return "\n".join(lines)


def main() -> int:
    if len(sys.argv) < 2:
        print(__doc__)
        return 0
    args = dict(a[2:].split("=", 1) for a in sys.argv[2:] if a.startswith("--") and "=" in a)
    p = Path(sys.argv[1])
    j = load(p)
    over = float(args.get("over", "100"))
    rows, has_start = table(j, over)
    text = render(rows, has_start, over, args.get("label", p.name if p.is_dir() else p.parent.name), j)
    print(text)
    if args.get("md"):
        Path(args["md"]).write_text(text + "\n", encoding="utf-8")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
