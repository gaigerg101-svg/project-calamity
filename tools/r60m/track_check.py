#!/usr/bin/env python3
"""Run 60 lane M (M4): read a walk's music record (walk_log.json "r60m_music", written by tools/bots/walkthrough.gd with MUSIC > R60 MUSIC ON).

  python tools/r60m/track_check.py <walk dir or walk_log.json> [--json]

Checks (M4 of docs/kickoff/V3_RUN_60_MUSIC.md):
  restarts   a track started again (start / loop_start) while its area never changed (a door, a fade to black, a room restart): must be 0
             ("resume" after a cutscene and "loop" seams are not restarts)
  gaps       a "silence" in a zone whose rule wants a tune, with no planned reason (min_stay_s ambience, quiet_s, title_out, finale, the climb,
             a death, a kill's 2 s): must be 0
  overlaps   by construction every switch is an equal-power crossfade; the audio check is render_seam.py's max_rise_db
  bosses     moments: fight / plea / spared or killed / victory per boss zone met
  cost       the director's worst and average frame (budget 0.3 ms average)
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
AREA = {"title": "title", "title_out": "title", "home": "home", "evening": "home", "yard": "yard", "waking": "yard", "road": "road",
        "forest": "forest", "deep": "forest", "forest_boss": "forest", "climb": "forest", "snow": "snow", "snow_boss": "snow",
        "wasteland": "wasteland", "wasteland_boss": "wasteland", "cairnspire": "cairnspire", "final_boss": "cairnspire", "credits": "credits",
        "finale": "finale", "": "none"}
PLANNED_SILENT_ZONES = {"title_out", "finale", "climb", "", "home", "evening", "road", "waking"}


def main() -> int:
    p = Path(sys.argv[1])
    if p.is_dir():
        p = p / "walk_log.json"
    log = json.loads(p.read_text(encoding="utf-8"))
    m = log.get("r60m_music") or {}
    ost = json.loads((ROOT / "data" / "music" / "ost.json").read_text(encoding="utf-8"))
    zones = ost["zones"]
    tl = m.get("track_log", [])
    restarts, gaps, rows = [], [], []
    seen_in_area: dict = {}
    last_area = None
    for e in tl:
        z = e.get("zone", "")
        a = AREA.get(z, z)
        if a != last_area:
            seen_in_area = {}
            last_area = a
        tr, how = e.get("track", ""), e.get("how", "")
        rows.append(f"{e['t']:8.2f}  {z:15s} {how:10s} {tr} from {e.get('from')} xfade {e.get('xfade')}")
        if how in ("start", "loop_start") and tr:
            if tr in seen_in_area and zones.get(z, {}).get("boss") != tr:
                restarts.append(e)
            seen_in_area[tr] = True
        if how == "silence":
            spec = zones.get(z, {})
            if spec.get("track") and z not in PLANNED_SILENT_ZONES and not spec.get("quiet_s") and not spec.get("boss"):
                gaps.append(e)
    moments = m.get("moments", [])
    out = {"switches": len(tl), "restarts": len(restarts), "restart_rows": restarts, "unplanned_silences": len(gaps), "gap_rows": gaps,
           "moments": moments, "cost_us_max": m.get("cost_us_max"), "cost_us_avg": m.get("cost_us_avg"), "stream_waits_ms": m.get("stream_waits_ms"),
           "zones": [(z["t"], z["zone"]) for z in m.get("zone_log", [])]}
    if "--json" in sys.argv:
        print(json.dumps(out, indent=1))
        return 0
    print("\n".join(rows))
    print(f"\nswitches {len(tl)} | restarts inside an area {len(restarts)} | unplanned silences {len(gaps)} | director cost max {m.get('cost_us_max')} us,"
          f" avg {m.get('cost_us_avg')} us | stream waits {m.get('stream_waits_ms')} ms")
    print("moments:", ", ".join(moments) if moments else "none")
    for e in restarts + gaps:
        print("  DEFECT", e)
    return 0 if not restarts and not gaps else 1


if __name__ == "__main__":
    raise SystemExit(main())
