#!/usr/bin/env python3
"""Run 57 lead: the run's entries in feature_list.json (one per feature; `passes` true ONLY for a test that ran green in the final gate).
  python tools/r57/features.py --red=<suite,suite>      (the suites that were red in the gate: their entries get passes false)
  python tools/r57/features.py --check                   (print what would be written, write nothing)
Idempotent: an id that exists is updated in place; nothing else in the file is touched. A test file that does not exist is an error."""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
F = ROOT / "feature_list.json"

ENTRIES: list[tuple[str, str, str]] = [
    ("r57.lead.rows", "Four R57 rows behind one scope (BOSSES > R57 WASTELAND BOSS, STORY > R57 NO FALL, WORLD > R57 MOONSHOT, STORY > R57 WASTELAND LINES); every hunk in a shared file asks R57Scope", "tests/r57_lead_wiring_test.gd"),
    ("r57.lead.migration", "MIGRATIONS[20] / SAVE_VERSION 20: the rows the lead turned ON reach GG's saved settings once", "tests/r57_lead_migration_test.gd"),
    ("r57.lead.off", "The OFF proof: with every R57 row OFF the route's rooms and the Warden's Eye arena are exactly Run 56's (structural dumps against recorded baselines)", "tests/r57_off_test.gd"),
    ("r57.lead.balance", "The balance stage for the new boss: a person bot that reads only what is drawn, at real damage, health 5; the three claims read on 24 fights", "tests/r57_lead_balance_test.gd"),
    ("r57.w.arena", "The new Wasteland boss in its own arena: a walking machine with a solid hull, a belly he can stand under, piles and a tower; a move keeps its id and live marks two ticks past its end; the roof's throw never lands him on a pile", "tests/r57_w_arena_test.gd"),
    ("r57.w.data", "Every move's tell, timing and colour by data (data/bosses/r57_boss.json): first-met tells >= 30 ticks, colour from tick 8, movement <= 7.5 px/tick", "tests/r57_w_data_test.gd"),
    ("r57.w.sealed", "The new arena is sealed at both ends to above the view: the fight cannot be skipped (BUGS L5: the Warden's Eye could be)", "tests/r57_w_sealed_test.gd"),
    ("r57.w.swap", "The row swaps the fight at EyeArena.take(): ON = the new boss, OFF = the Warden's Eye; a JUMP TO into the arena marks the route passed", "tests/r57_w_swap_test.gd"),
    ("r57.w.no_early_hurt", "No move hurts before its first live tick (no hit without a drawn mark)", "tests/r57_w_no_early_hurt_test.gd"),
    ("r57.w.probe.sweep", "The lamp's sweep: a deterministic probe of its tell, its live ticks and its escape", "tests/r57_w_probe_sweep_test.gd"),
    ("r57.w.probe.bolt", "The turret's gold bolt: aimed, parried home, its hit tick marked", "tests/r57_w_probe_bolt_test.gd"),
    ("r57.w.probe.mortar", "The mortar: shells harmless in flight, only the ring's landing hurts", "tests/r57_w_probe_mortar_test.gd"),
    ("r57.w.probe.ram", "The ram: makes its own distance, a line on the floor where it stops, gold for the last 14 ticks on every run", "tests/r57_w_probe_ram_test.gd"),
    ("r57.w.probe.stomp", "The stomp and its floor waves", "tests/r57_w_probe_stomp_test.gd"),
    ("r57.w.probe.belly_drop", "The belly drop: a floor bracket warns, then the hull comes down on whoever stands under it", "tests/r57_w_probe_belly_drop_test.gd"),
    ("r57.w.probe.vent_burst", "The vent burst (phase 2)", "tests/r57_w_probe_vent_burst_test.gd"),
    ("r57.w.probe.leg_sweep", "The leg sweep (phase 2)", "tests/r57_w_probe_leg_sweep_test.gd"),
    ("r57.w.probe.leap_slam", "The leap: a coil of 30+ ticks, its landing waves drawn from the lock", "tests/r57_w_probe_leap_slam_test.gd"),
    ("r57.w.probe.vent_fan", "The vent fan (phase 3)", "tests/r57_w_probe_vent_fan_test.gd"),
    ("r57.w.moonshot", "WORLD > R57 MOONSHOT: a broken turret or pod falls and stays as a solid low piece; nothing with the row OFF; a restart clears it; no perch the machine cannot reach", "tests/r57_w_moonshot_test.gd"),
    ("r57.d.rig", "The machine drawn on a rig with rigid parts (no redraw per frame): 12 drawings a stride, clean / worn / bare hulls by phase, the plea and the wreck", "tests/r57_d_rig_test.gd"),
    ("r57.d.arena", "The painted trench (far, mid and play layers), the watch tower, the seals; the boss bar with two phase notches and two part bars", "tests/r57_d_arena_test.gd"),
    ("r57.s.nofall", "STORY > R57 NO FALL: Desire wakes at the spar's end and the class is picked there; the bridge holds, steps lead down, he walks into the Forest armed", "tests/r57_s_nofall_test.gd"),
    ("r57.s.hooks", "Eight empty, named places for the partner's words (StoryHook): a hook with no words adds nothing; words in the line file are said at their moment", "tests/r57_s_hooks_test.gd"),
    ("r57.s.lines", "STORY > R57 WASTELAND LINES (OFF): the Wasteland's eight written lines said where each belongs", "tests/r57_s_lines_test.gd"),
    ("r57.s.odd", "The class pick under odd input: no pick for 30 s, each class through to the Forest, mashing (a confirm counts only after 30 calm ticks), a pause, an early death", "tests/r57_s_odd_test.gd"),
]


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    red = {r.strip() for r in args.get("red", "").split(",") if r.strip()}
    check = "--check" in sys.argv
    j = json.loads(F.read_text(encoding="utf-8"))
    feats = j["features"]
    by_id = {f["id"]: f for f in feats}
    missing = [t for _i, _d, t in ENTRIES if not (ROOT / t).exists()]
    if missing and not check:
        print("MISSING test files (nothing written):", missing)
        return 1
    n_new = n_upd = 0
    for fid, desc, test in ENTRIES:
        if not (ROOT / test).exists():
            print("  skip (no test file yet):", fid, test)
            continue
        ok = Path(test).stem not in red
        row = {"id": fid, "desc": desc, "test": test, "passes": ok, "gg_ok": False}
        if fid in by_id:
            by_id[fid].update(row)
            n_upd += 1
        else:
            feats.append(row)
            n_new += 1
    print(f"features: {n_new} new, {n_upd} updated, red: {sorted(red) or 'none'}; total {len(feats)}")
    if not check:
        F.write_text(json.dumps(j, ensure_ascii=False, indent=1) + "\n", encoding="utf-8", newline="\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
