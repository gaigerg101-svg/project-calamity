#!/usr/bin/env python3
"""Run 60 O: data/story/r60_tutorial.json from Run 59's table (data/story/r59_tutorial.json, never edited), so every change is one line here.

  python tools/r60o/make_table.py        # writes data/story/r60_tutorial.json and prints the room order

docs/goal60/OPENING_PAPER.md section 2 (the order: the first blow and the first living foe early) and section 7 (the readers' repairs).
"""
from __future__ import annotations

import copy
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "data" / "story" / "r59_tutorial.json"
OUT = ROOT / "data" / "story" / "r60_tutorial.json"
# 01:40 film: with the home and town talk cut, Run 59's ORDER already meets every beat (first blow ~1:08, parry ~2:00, spar ~2:35), and the
# re-order stalled the novice in HOLD JUMP (its late jump at L3) and left AIR ATTACK's high sack before HOLD JUMP (the critic's H1): kept as Run 59.
ORDER = ["move", "jump", "hold_jump", "drop", "attack", "air_attack", "dash", "parry", "touch", "spar", "weapon"]
ENTRY_X = {"attack": 160, "air_attack": 160, "jump": 28, "weapon": 40}  # repair 1: his entry spot LEFT of every plate (a plate is 72 px wide)


def main() -> int:
    t = json.loads(SRC.read_text(encoding="utf-8"))
    by = {r["id"]: r for r in t["rooms"]}
    assert sorted(by) == sorted(ORDER), sorted(by)
    rooms = []
    for i, rid in enumerate(ORDER):
        r = copy.deepcopy(by[rid])
        r["lesson"] = i + 1
        if rid in ENTRY_X:
            r["entry"][0] = ENTRY_X[rid]
        if rid == "attack":  # the first LIVING foe (paper section 3; the critic's B3): T1, the post's string, the Root Thrall felled; T2 and the bag go
            r["entry"] = [60, 320]
            r["things"] = [{"kind": "target", "id": "T1", "at": [210, 320]}, {"kind": "post", "id": "post", "at": [350, 320]},
                           {"kind": "thrall", "id": "thrall", "at": [540, 320]}]
            r["steps"] = [["T1", "strike"], ["post", "string"], ["thrall", "felled"]]
            r["plates"] = [{"cap": "attack", "action": "attack_a", "picto": "attack", "at": [130, 320]},
                           {"cap": "combo", "action": "attack_a", "picto": "combo", "at": [284, 320]}]
        if rid == "drop":  # the readers (b1): "the sign is two floors above him": the DROP plate on every layer, beside its lit trapdoor
            r["plates"] = [{"cap": "drop", "action": "move_down", "picto": "drop", "at": [200, 169]},
                           {"cap": "drop", "action": "move_down", "picto": "drop", "at": [430, 249]}]
        if rid == "parry":  # repair 2: its first gold tell starts 10 ticks after the room opens (was 50): something to parry is on screen at entry
            for th in r["things"]:
                if th.get("kind") == "thrower":
                    th["first_gap_f"] = 10
        if rid == "weapon":  # repair 4: the ATTACK plate stands beside the Hollow, clear of the red bag's rest (pivot x 260)
            for p in r.get("plates", []):
                if p.get("cap") == "attack":
                    p["at"][0] = 380
        rooms.append(r)
    t["rooms"] = rooms
    t["_about"] = ("Run 60 O (STORY > R60 OPENING, docs/goal60/OPENING_PAPER.md): Run 59's 11 rooms in Run 59's order (the talk cut before the yard brings every beat in), "
                   "with the first living foe in ATTACK and the readers' repairs (entry spots left of every plate; the weapon room's ATTACK plate off the bag). Written by tools/r60o/make_table.py from "
                   "data/story/r59_tutorial.json (never edited). Read by tutorial58.gd ONLY while R60 OPENING and R59 TUTORIAL PASS are ON. " + t.get("_about", ""))
    OUT.write_text(json.dumps(t, indent=1) + "\n", encoding="utf-8")
    for r in rooms:
        pl = r.get("plates") or ([r["plate"]] if "plate" in r else [])
        print(r["lesson"], r["id"], "entry", r["entry"], "plates", [p.get("at") for p in pl])
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
