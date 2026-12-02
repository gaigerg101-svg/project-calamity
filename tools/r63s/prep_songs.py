#!/usr/bin/env python3
"""Run 63 lane S (M1, MUSIC > R63 SONGS): GG's new songs through Run 60's prep (tools/r60m/prep.py: loudnorm two-pass to -16 LUFS,
OGG Vorbis q6 48 kHz, the bar-aligned loop window and its seam simulation), ONLY the six new files, so no OGG on main is re-encoded.
Offline only: no Godot.

  python tools/r63s/prep_songs.py

ost_34_aurora (el1 / el2), ost_35_climb (el1 / el2), ost_03_home_el1, ost_08_evening_el1. Each row in data/music/ost.json "tracks" gets
"r63": true (the director loads it only with MUSIC > R63 SONGS ON) and its kind's gain (calm -9, area -7). `_el1` is the default take,
`_el2` the spare: ONE string in ost.json "r63"."songs".
"""
from __future__ import annotations

import json
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

HERE = Path(__file__).resolve()
sys.path.insert(0, str(HERE.parents[1] / "r60m"))
import prep as p60  # noqa: E402

p60.TARGET_TP = -2.0  # Run 61's setting (every track under -1.4 dBTP)

ROOT = HERE.parents[2]
SRC = ROOT / "audio" / "mus" / "ost"
OUT = SRC / "norm"
MEASURE = ROOT / "data" / "music" / "ost_measure.json"
OST_JSON = ROOT / "data" / "music" / "ost.json"
NAMES = ["ost_03_home_el1", "ost_08_evening_el1", "ost_34_aurora_el1", "ost_34_aurora_el2", "ost_35_climb_el1", "ost_35_climb_el2"]
KIND = {"ost_03_home": "calm", "ost_08_evening": "calm", "ost_34_aurora": "calm", "ost_35_climb": "area"}
GAIN = {"calm": -9.0, "area": -7.0, "danger": -5.0}


def main() -> int:
    data = json.loads(MEASURE.read_text(encoding="utf-8")) if MEASURE.exists() else {"tracks": {}}
    tracks = data.setdefault("tracks", {})
    files = [SRC / f"{n}.mp3" for n in NAMES]
    with ThreadPoolExecutor(max_workers=3) as ex:
        rows = list(ex.map(p60.loud_one, files))
    for r in rows:
        tracks.setdefault(r["name"], {}).update(r)
        print(f"{r['name']:24s} before {r['before']['lufs']:6.1f} LUFS {r['before']['tp']:5.1f} TP -> {r['after']['lufs']:6.1f} LUFS {r['after']['tp']:5.1f} TP", flush=True)
    with ThreadPoolExecutor(max_workers=3) as ex:
        res = list(ex.map(lambda nm: (nm, p60.loop_one(OUT / f"{nm}.ogg", False)), NAMES))
    ost = json.loads(OST_JSON.read_text(encoding="utf-8"))
    for nm, r in res:
        tracks[nm]["loop_window"] = r
        kind = KIND[nm.rsplit("_el", 1)[0]]
        a = tracks[nm]["after"]
        ost["tracks"][nm] = {"file": f"res://audio/mus/ost/norm/{nm}.ogg", "src": f"res://audio/mus/ost/{nm}.mp3", "kind": kind, "gain_db": GAIN[kind],
                             "loop": True, "loop_start": r["loop_start"], "loop_end": r["loop_end"], "duration_s": r["duration_s"], "lufs": a["lufs"],
                             "tp": a["tp"], "seam_mode": r.get("seam_mode", "-"), "r63": True}
        print(f"{nm:24s} {r['duration_s']:7.1f}s tempo {r['tempo']:6.1f} loop {r['loop_start']:6.2f}-{r['loop_end']:7.2f} {r.get('seam_mode', '-'):5s}"
              f" seam min {r.get('seam_min_db_vs_body', 0):+5.1f} dB max {r.get('seam_max_db_vs_body', 0):+5.1f}", flush=True)
    OST_JSON.write_text(json.dumps(ost, indent=1, ensure_ascii=False) + "\n", encoding="utf-8", newline="\n")
    MEASURE.write_text(json.dumps(data, indent=1) + "\n", encoding="utf-8", newline="\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
