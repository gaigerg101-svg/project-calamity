#!/usr/bin/env python3
"""Run 10 lane B (B1): numbers from tools/r10b_probe.gd --mode=feel (the FEEL_ROWS line in a log file).

  python tools/r10b_feel_report.py <log> [--json out.json]

Per tick the probe logs the hero's screen position (rounded hero - rounded camera), velocity, state and drawing. Printed:
  jitter      ticks where the hero's screen x moves although his speed did not change (steady run / steady air), and the screen-x
              direction reversals (a 1-0-1 or +1/-1 judder) over the whole script
  latency     ticks from each press in the script to the first velocity change and to the first moved pixel
  speed       vx per tick around each event
  drawings    drawing changes per second, and drawing changes on ticks where the state and speed did not change
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

PRESSES = [(0, "run R"), (120, "run L"), (151, "reverse R"), (230, "run R"), (240, "jump"), (345, "dash"), (430, "jump"), (484, "run L")]


def load(log: Path) -> list[dict]:
    for ln in log.read_text(encoding="utf-8", errors="replace").splitlines():
        if ln.startswith("FEEL_ROWS "):
            return json.loads(ln[len("FEEL_ROWS "):])
    raise SystemExit("no FEEL_ROWS line")


def main() -> int:
    rows = load(Path(sys.argv[1]))
    out: dict = {}
    # jitter: screen x deltas while vx is steady (same as previous tick, non-zero)
    steady_moves, reversals, steady_n = 0, 0, 0
    last_dir = 0
    deltas = []
    for i in range(1, len(rows)):
        a, b = rows[i - 1], rows[i]
        dsx = b["sx"] - a["sx"]
        deltas.append(dsx)
        if dsx != 0:
            d = 1 if dsx > 0 else -1
            if last_dir and d != last_dir:
                reversals += 1
            last_dir = d
        if abs(b["vx"]) > 1 and abs(b["vx"] - a["vx"]) < 0.5 and abs(b["vy"]) < 1 and b["st"] == a["st"]:
            steady_n += 1
            if dsx != 0:
                steady_moves += 1
    out["steady_ticks"] = steady_n
    out["steady_screen_moves"] = steady_moves
    out["screen_x_reversals"] = reversals
    out["max_screen_dx"] = max(abs(d) for d in deltas)
    # vertical: screen y changes per tick on the floor, and the biggest
    floor_dy = [rows[i]["sy"] - rows[i - 1]["sy"] for i in range(1, len(rows)) if rows[i]["st"] in ("run", "idle", "walk") and rows[i - 1]["st"] in ("run", "idle", "walk")]
    out["floor_screen_y_moves"] = sum(1 for d in floor_dy if d != 0)
    # camera: vertical travel during the standing jump (430-480) and horizontal travel while he stands and turns to aim (600-720)
    if "cy" in rows[0]:
        out["cam_y_travel_jump_px"] = sum(abs(rows[i]["cy"] - rows[i - 1]["cy"]) for i in range(431, min(500, len(rows))))
        out["cam_y_travel_runjump_px"] = sum(abs(rows[i]["cy"] - rows[i - 1]["cy"]) for i in range(241, min(320, len(rows))))
        out["cam_x_travel_aim_turns_px"] = sum(abs(rows[i]["cx"] - rows[i - 1]["cx"]) for i in range(601, min(721, len(rows))))
    # latency
    lat = []
    for t, name in PRESSES:
        if t >= len(rows):
            continue
        v0, x0 = rows[t - 1]["vx"] if t > 0 else rows[0]["vx"], rows[t - 1]["hx"] if t > 0 else rows[0]["hx"]
        fv = next((i - t for i in range(t, min(t + 20, len(rows))) if abs(rows[i]["vx"] - v0) > 0.5 or abs(rows[i]["vy"] - (rows[t - 1]["vy"] if t else 0)) > 0.5), None)
        fx = next((i - t for i in range(t, min(t + 20, len(rows))) if round(rows[i]["hx"]) != round(x0) or rows[i]["sy"] != rows[t - 1]["sy"]), None)
        fa = next((i - t for i in range(t, min(t + 20, len(rows))) if rows[i]["anim"] != rows[t - 1]["anim"]), None)
        lat.append({"event": name, "tick": t, "to_velocity": fv, "to_pixel": fx, "to_drawing": fa})
    out["latency"] = lat
    # drawings
    changes = sum(1 for i in range(1, len(rows)) if rows[i]["anim"].split(":")[0] != rows[i - 1]["anim"].split(":")[0])
    out["clip_changes"] = changes
    out["clip_changes_per_s"] = round(changes / (len(rows) / 60.0), 2)
    blips = []
    for i in range(1, len(rows) - 1):
        c0, c1, c2 = (rows[j]["anim"].split(":")[0] for j in (i - 1, i, i + 1))
        if c1 != c0 and c2 == c0:
            blips.append({"t": i, "clip": c1, "around": c0, "st": rows[i]["st"]})
    out["one_tick_clip_blips"] = blips
    # speed curves around events
    out["vx_run_start"] = [rows[i]["vx"] for i in range(0, 8)]
    out["vx_stop"] = [rows[i]["vx"] for i in range(88, 98)]
    out["vx_reverse"] = [rows[i]["vx"] for i in range(149, 160)]
    out["sx_run"] = [rows[i]["sx"] for i in range(0, 90, 3)]
    print(json.dumps(out, indent=1))
    if "--json" in sys.argv:
        Path(sys.argv[sys.argv.index("--json") + 1]).write_text(json.dumps({"summary": out, "rows": rows}, indent=0), encoding="utf-8")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
