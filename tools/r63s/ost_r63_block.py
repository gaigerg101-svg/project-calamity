#!/usr/bin/env python3
"""Run 63 lane S: writes ost.json's "r63" block (MUSIC > R63 SMOOTH / R63 SONGS). Every other key is kept as it is.

  python tools/r63s/ost_r63_block.py
"""
from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
P = ROOT / "data" / "music" / "ost.json"

R63 = {
    "_about": "Run 63 lane S (GG 1 Dec night: \"sometimes the music transition happens a lot very fast and harsh ... more seamless\"). "
              "MUSIC > R63 SMOOTH (R63Audio.smooth()) reads xfade / danger / the waits / zones below over Run 60's and Run 61's; MUSIC > R63 SONGS "
              "(R63Audio.songs()) reads songs. OFF: this block is never read. Measured before / after in docs/goal63/MUSIC_SWITCHES.md "
              "(tools/r63s/music_switches.py on a whole-route walk).",
    "xfade": {
        "area_s": 4.0,
        "cutscene_s": 1.5,
        "title_out_s": 1.5,
        "danger_in_s": 1.5,
        "danger_out_s": 5.0,
        "danger_hold_s": 8.0,
        "resume_window_s": 100000.0,
        "kill_fade_s": 1.5,
        "victory_in_s": 1.5,
        "_why": "area crossfades 4 s equal-power; nothing under 1.5 s but a death's 0.6 s and a boss start's 1.0 s; a tune always comes back where it was (never from its top again)",
    },
    "danger": {
        "in_s": 1.5,
        "in_grid_s": 1.5,
        "out_s": 5.0,
        "calm_s": 8.0,
        "min_on_s": 8.0,
        "_why": "the danger song in 1.5 s (on a bar line too), out 5 s after 8 s with no enemy near; it flips only 20 s after the last switch (gap_s) and only for an enemy on screen",
    },
    "area_stay_s": 8.0,
    "room_stay_s": 10.0,
    "gap_s": 20.0,
    "_waits": "an area's tune starts only after area_stay_s in the area AND room_stay_s in one room AND gap_s since the last switch (a boss start, a death, a cutscene and the finale never wait); "
              "until then what plays carries at the zone's carry_db (else xfade.carry_db, -6 dB), never louder than it was",
    "zones": {
        "forest": {"danger_mode": "near", "quiet_s": 0.0,
                   "_why": "the Forest's danger by the near rule (an awake enemy near him and on screen), not Run 60's 'any enemy in an attack state anywhere in the room'; no 4 s of ambience between the carried tune and the Forest's (the walk heard silence, then the tune and the swell in the same instant)"},
    },
    "aurora_paths": ["res://rooms/snow/ridge.tscn"],
    "_aurora": "the room(s) whose sky is the aurora (data/config.json r37a_aurora level: the ridge 0.25 -> 1.0 from camera x 900; the trail's last screens 0.16-0.3 stay the Snow's): zone snow_aurora (MUSIC > R63 SONGS)",
    "songs": {
        "snow_aurora": {"track": "ost_34_aurora_el1", "danger": "ost_19_snow_danger_el1", "danger_mode": "near", "trim_db": -2.0, "xfade": "area",
                        "_why": "GG's aurora song on the ridge (4 s crossfade from the Snow's tune with R63 SMOOTH, 2 s without); no danger song of its own: the Snow's swells over it when an enemy is near. Swap the take: _el2"},
        "climb": {"track": "ost_35_climb_el1", "under_victory": True,
                  "_why": "the climb out of the Forest (join rooms) was ambience; GG's climb song comes in under the Victory's last 3 s (the Victory is never cut for it). Swap the take: _el2"},
        "home": {"track": "ost_03_home_el1", "_why": "GG's home song (was the town tune); Run 60's min_stay 20 s and Run 61's -15 dB carry of the title stay"},
        "evening": {"track": "ost_08_evening_el1", "_why": "GG's evening song (was the town tune); min_stay 20 s and carry_previous stay"},
    },
}


def main() -> int:
    raw = P.read_text(encoding="utf-8")
    d = json.loads(raw)
    d["r63"] = R63
    out = json.dumps(d, indent=1, ensure_ascii=False) + "\n"
    P.write_text(out, encoding="utf-8", newline="\n")
    print("ost.json r63 block written;", len(raw), "->", len(out), "chars")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
