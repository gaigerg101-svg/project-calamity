#!/usr/bin/env python3
"""Run 61 lane M (GG's five new songs, 1 Dec 10:35): the same prep as Run 60's 18 takes (tools/r60m/prep.py: loudnorm two-pass to
-16 LUFS / -1.5 dBTP, OGG Vorbis q6 48 kHz; the bar-aligned loop window and the 10-loop seam simulation), run ONLY on the ten new files
(`audio/mus/ost/ost_*_el1.mp3` and `_el2.mp3`), so the 18 OGGs already on main are never re-encoded. Offline only: no Godot.

  python tools/r61m/prep.py          # loud + loops for the ten, then their rows in data/music/ost_measure.json and data/music/ost.json "tracks"
  python tools/r61m/prep.py table    # print the ten rows

Each new track in ost.json gets "r61": true (MUSIC > R61 SONGS: the director loads it only with that row ON) and its kind's gain.
`_el1` is the default take; `_el2` is the spare: swapping a zone's take is ONE string in ost.json "r61_zones".
"""
from __future__ import annotations

import json
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

HERE = Path(__file__).resolve()
sys.path.insert(0, str(HERE.parents[1] / "r60m"))
import prep as p60  # noqa: E402  (tools/r60m/prep.py: measure, loud_one, loop_one)

p60.TARGET_TP = -2.0  # one of GG's new takes (11 el2) came out at -1.3 dBTP with -1.5: the Run 60 suite holds every track under -1.4

ROOT = HERE.parents[2]
SRC = ROOT / "audio" / "mus" / "ost"
OUT = SRC / "norm"
MEASURE = ROOT / "data" / "music" / "ost_measure.json"
OST_JSON = ROOT / "data" / "music" / "ost.json"
KIND = {"ost_11_shrine": "calm", "ost_17_deep_forest": "area", "ost_19_snow_danger": "area", "ost_21_wasteland_danger": "area",
        "ost_23_trials": "danger"}
GAIN = {"calm": -9.0, "area": -7.0, "danger": -5.0}


def new_files() -> list[Path]:
    return sorted(f for f in SRC.glob("ost_*_el[12].mp3"))


def main() -> int:
    what = sys.argv[1] if len(sys.argv) > 1 else "all"
    data = json.loads(MEASURE.read_text(encoding="utf-8")) if MEASURE.exists() else {"tracks": {}}
    tracks = data.setdefault("tracks", {})
    files = new_files()
    if what == "all":
        with ThreadPoolExecutor(max_workers=4) as ex:
            rows = list(ex.map(p60.loud_one, files))
        for r in rows:
            tracks.setdefault(r["name"], {}).update(r)
            print(f"{r['name']:30s} before {r['before']['lufs']:6.1f} LUFS {r['before']['tp']:5.1f} TP  ->  "
                  f"{r['after']['lufs']:6.1f} LUFS {r['after']['tp']:5.1f} TP  ({r['normalization']})", flush=True)
        names = [f.stem for f in files]
        with ThreadPoolExecutor(max_workers=4) as ex:
            res = list(ex.map(lambda nm: (nm, p60.loop_one(OUT / f"{nm}.ogg", False)), names))
        ost = json.loads(OST_JSON.read_text(encoding="utf-8"))
        for nm, r in res:
            tracks[nm]["loop_window"] = r
            base = nm.rsplit("_el", 1)[0]
            kind = KIND[base]
            a = tracks[nm]["after"]
            ost["tracks"][nm] = {"file": f"res://audio/mus/ost/norm/{nm}.ogg", "src": f"res://audio/mus/ost/{nm}.mp3", "kind": kind,
                                 "gain_db": GAIN[kind], "loop": True, "loop_start": r["loop_start"], "loop_end": r["loop_end"],
                                 "duration_s": r["duration_s"], "lufs": a["lufs"], "tp": a["tp"], "seam_mode": r.get("seam_mode", "-"),
                                 "r61": True}
            print(f"{nm:30s} {r['duration_s']:7.1f}s tempo {r['tempo']:6.1f} loop {r['loop_start']:6.2f}-{r['loop_end']:7.2f}"
                  f" {r.get('seam_mode', '-'):5s} seam min {r.get('seam_min_db_vs_body', 0):+5.1f} dB (vs neighbours "
                  f"{r.get('seam_min_db_vs_neighbours', 0):+5.1f}) max {r.get('seam_max_db_vs_body', 0):+5.1f} peak {r.get('seam_peak', 0)}",
                  flush=True)
        OST_JSON.write_text(json.dumps(ost, indent=1) + "\n", encoding="utf-8", newline="\n")
        MEASURE.write_text(json.dumps(data, indent=1) + "\n", encoding="utf-8", newline="\n")
    print("\n| track | before LUFS / TP | after LUFS / TP | dur s | loop | seam min vs body dB |")
    for f in files:
        t = tracks.get(f.stem, {})
        if "after" in t:
            lw = t.get("loop_window", {})
            print(f"| {f.stem} | {t['before']['lufs']:.1f} / {t['before']['tp']:.1f} | {t['after']['lufs']:.1f} / {t['after']['tp']:.1f} | "
                  f"{t['duration_s']:.0f} | {lw.get('loop_start', 0):.2f}-{lw.get('loop_end', 0):.2f} | {lw.get('seam_min_db_vs_body', 0):+.1f} |")
    return 0


if __name__ == "__main__":
    sys.exit(main())
