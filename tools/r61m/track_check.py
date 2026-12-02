#!/usr/bin/env python3
"""Run 61 lane M: tools/r60m/track_check.py for a walk with MUSIC > R61 SONGS ON (walk_log.json "r60m_music", which then carries "r61m").

  python tools/r61m/track_check.py <walk dir or walk_log.json> [--json]

Run 60's checks, with the R61 map:
  restarts   a song started again (start / loop_start) while its area never changed: must be 0. With the row ON the Deep is its own stretch
             (it has its own song, 17), and the Trials are one; "resume" and "loop" seams are not restarts; a danger song is started once per
             stretch and then runs on silent (a second "start" of it in one area is a restart)
  gaps       a "silence" in a zone whose rule wants a song, with no planned reason: must be 0
  r61        the new songs met (17 / 19 / 21 / 23 / 11 by place), danger swells and calms, overlays (shrine / exam), Music.r61_duck calls
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
AREA = {"title": "title", "title_out": "title", "home": "home", "evening": "home", "yard": "yard", "waking": "yard", "road": "road",
        "forest": "forest", "deep": "deep", "forest_boss": "forest", "climb": "forest", "snow": "snow", "snow_boss": "snow",
        "wasteland": "wasteland", "wasteland_boss": "wasteland", "cairnspire": "cairnspire", "final_boss": "cairnspire", "credits": "credits",
        "finale": "finale", "trials": "trials", "": "none"}
PLANNED_SILENT_ZONES = {"title_out", "finale", "climb", "", "home", "evening", "road", "waking"}
NEW = ("_el1", "_el2")


def main() -> int:
    p = Path(sys.argv[1])
    if p.is_dir():
        p = p / "walk_log.json"
    log = json.loads(p.read_text(encoding="utf-8"))
    m = log.get("r60m_music") or {}
    ost = json.loads((ROOT / "data" / "music" / "ost.json").read_text(encoding="utf-8"))
    zones = dict(ost["zones"])
    for z, over in (ost.get("r61", {}).get("zones", {}) or {}).items():
        zones[z] = {**zones.get(z, {}), **over}
    tl = m.get("track_log", [])
    restarts, gaps, rows = [], [], []
    seen_in_area: dict = {}
    last_area = None
    new_met: dict = {}
    swells = calms = 0
    for e in tl:
        z = e.get("zone", "")
        a = AREA.get(z, z)
        if a != last_area:
            seen_in_area = {}
            last_area = a
        tr, how = e.get("track", ""), e.get("how", "")
        rows.append(f"{e['t']:8.2f}  {z:15s} {how:10s} {tr} from {e.get('from')} xfade {e.get('xfade')}")
        if tr.endswith(NEW) and how in ("start", "resume", "loop_start", "swell"):
            new_met.setdefault(tr, []).append(z)
        swells += how == "swell"
        calms += how == "calm"
        if how in ("start", "loop_start") and tr:
            if tr in seen_in_area and zones.get(z, {}).get("boss") != tr:
                restarts.append(e)
            seen_in_area[tr] = True
        if how == "silence":
            spec = zones.get(z, {})
            if spec.get("track") and z not in PLANNED_SILENT_ZONES and not spec.get("quiet_s") and not spec.get("boss"):
                gaps.append(e)
    moments = m.get("moments", [])
    r61 = m.get("r61m", {})
    out = {"switches": len(tl), "restarts": len(restarts), "restart_rows": restarts, "unplanned_silences": len(gaps), "gap_rows": gaps,
           "new_songs_met": {k: sorted(set(v)) for k, v in new_met.items()}, "swells": swells, "calms": calms,
           "overlays": [x for x in moments if x.startswith("over_")], "ducks": [x for x in moments if x.startswith("duck")],
           "moments": moments, "r61m": r61, "cost_us_max": m.get("cost_us_max"), "cost_us_avg": m.get("cost_us_avg"),
           "stream_waits_ms": m.get("stream_waits_ms"), "zones": [(z["t"], z["zone"]) for z in m.get("zone_log", [])]}
    if "--json" in sys.argv:
        print(json.dumps(out, indent=1))
        return 0 if not restarts and not gaps else 1
    print("\n".join(rows))
    print(f"\nswitches {len(tl)} | restarts inside an area {len(restarts)} | unplanned silences {len(gaps)} | director cost max {m.get('cost_us_max')} us,"
          f" avg {m.get('cost_us_avg')} us | stream waits {m.get('stream_waits_ms')} ms")
    print(f"R61 SONGS: row record {'present' if r61 else 'ABSENT (row OFF?)'} | new songs met {out['new_songs_met']} | swells {swells}, calms {calms} |"
          f" overlays {out['overlays']} | ducks {out['ducks']}")
    print("zones:", " -> ".join(f"{z}@{t}" for t, z in out["zones"]))
    print("moments:", ", ".join(moments) if moments else "none")
    for e in restarts + gaps:
        print("  DEFECT", e)
    return 0 if not restarts and not gaps else 1


if __name__ == "__main__":
    raise SystemExit(main())
