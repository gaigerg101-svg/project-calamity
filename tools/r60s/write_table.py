#!/usr/bin/env python3
"""Run 60 lane S: writes data/audio/r60_sfx.json from the made files (audio/r60/sfx/<event>_0N.wav) and the event rows below.

  python tools/r60s/write_table.py
"""
from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]

# id -> (gap_ms, voices, pitch range, extra db, hook)
OWN: dict = {
    "ui_back": (334, 1, [0.97, 1.03], 0.0, "F: every menu's back / close"),
    "lamp_lit": (334, 1, [1.0, 1.0], 0.0, "R58Gate.rep_lit(n), SerenSpar.r59_third(n): pitch +2 semitones per lamp n"),
    "gate_open": (500, 1, [0.97, 1.03], 0.0, "R58Gate.opened"),
    "plate_show": (1000, 1, [0.96, 1.04], 0.0, "O hunk: a lesson plate appears"),
    "plank_drop": (334, 1, [0.95, 1.05], 0.0, "O hunk: Down through the DROP lesson's plank"),
    "parry_throw": (400, 1, [0.97, 1.03], 0.0, "O hunk: the parry room's thrower releases"),
    "parry_return": (400, 1, [0.97, 1.03], 0.0, "O hunk: the sent-back shot hits its thrower"),
    "seren_tell_thrust": (500, 1, [0.97, 1.03], 0.0, "O hunk: her thrust's wind-up starts"),
    "seren_tell_overhead": (500, 1, [0.97, 1.03], 0.0, "O hunk: her overhead's wind-up starts"),
    "seren_blow": (334, 2, [0.94, 1.06], 0.0, "O hunk: her blade meets his body or guard"),
    "kit_moment": (2000, 1, [1.0, 1.0], 0.0, "a KitMoment enters the tree"),
    "hero_heal": (1000, 1, [0.98, 1.02], 0.0, "his HP rises (polled)"),
    "boss_tell_crook_sweep": (600, 1, [0.98, 1.02], 0.0, "R59Boss.move_started(crook_sweep)"),
    "boss_tell_lantern_motes": (600, 1, [0.98, 1.02], 0.0, "R59Boss.move_started(lantern_motes)"),
    "boss_tell_gold_question": (600, 1, [0.99, 1.01], 0.0, "R59Boss.move_started(gold_question)"),
    "boss_tell_blink_step": (600, 1, [0.98, 1.02], 0.0, "R59Boss.move_started(blink_step)"),
    "boss_tell_ichor_rain": (600, 1, [0.98, 1.02], 0.0, "R59Boss.move_started(ichor_rain)"),
    "boss_tell_hall_sweep": (600, 1, [0.98, 1.02], 0.0, "R59Boss.move_started(hall_sweep)"),
    "boss_strike": (334, 2, [0.94, 1.06], 0.0, "B hunk: a move's release tick"),
    "boss_mote": (334, 2, [0.92, 1.08], 0.0, "B hunk: a lantern mote leaves"),
    "boss_gold_chime": (600, 1, [1.0, 1.0], 0.0, "B hunk: the gold shot leaves (its parry keeps the locked parry_gold)"),
    "boss_hurt": (334, 1, [0.94, 1.06], 0.0, "Events.hit_feedback with an R59Boss victim"),
    "boss_phase": (2000, 1, [1.0, 1.0], 0.0, "R59Boss.phase_changed(phase >= 2)"),
    "boss_kill": (3000, 1, [1.0, 1.0], 0.0, "R59Boss.fight_ended(killed)"),
    "boss_spare": (3000, 1, [1.0, 1.0], 0.0, "R59Boss.fight_ended(spared)"),
    "boss_door": (3000, 1, [1.0, 1.0], 0.0, "B hunk: the side door opens"),
    # P2
    "enemy_tell_root": (400, 2, [0.94, 1.06], 0.0, "an IchorEnemy of the root family enters &\"tell\" and its data names no tell (outside R53's Snow / Wasteland)"),
    "enemy_tell_crow": (400, 2, [0.94, 1.06], 0.0, "the same, crow family"),
    "enemy_tell_thrall": (400, 2, [0.94, 1.06], 0.0, "the same, thrall family"),
    "enemy_tell_moth": (400, 2, [0.94, 1.06], 0.0, "the same, moth family"),
    "enemy_hurt_root": (334, 2, [0.92, 1.08], 0.0, "Events.hit_feedback on an IchorEnemy whose data names no hurt (outside R53's scope), root family"),
    "enemy_hurt_flesh": (334, 2, [0.92, 1.08], 0.0, "the same, flesh family (the default)"),
    "enemy_hurt_spirit": (334, 2, [0.92, 1.08], 0.0, "the same, spirit family"),
    "enemy_hurt_armor": (334, 2, [0.92, 1.08], 0.0, "the same, armour family"),
    "hero_low": (1200, 1, [0.98, 1.02], 0.0, "his HP under 25 %, alive, not paused: one beat every 1.2 s (polled); the one repeating event"),
    "upgrade_ready": (4000, 1, [1.0, 1.0], 0.0, "F hunk: U7's TAB: UPGRADE READY shows"),
    "room_fade": (800, 1, [0.97, 1.03], 0.0, "ChainVeil.r59_fades grows (a door, a story step, a reload: the R59 FADES veil begins); not within 1 s of game_start"),
    "shrine_rest": (3000, 1, [1.0, 1.0], 0.0, "Shrine.touched"),
    "area_card": (5000, 1, [1.0, 1.0], 0.0, "a ChapterCard enters the tree (the per-room name cards stay silent)"),
    # batch 3 (the lead, 03:05)
    "enemy_die_root": (334, 2, [0.95, 1.05], 0.0, "Events.enemy_died, a root-family kind whose data names no death (the yard's Root Thrall)"),
    "boss_kneel": (3000, 1, [1.0, 1.0], 0.0, "B hunk: the boss kneels (the plea at 1 HP); the music falls away there too"),
    "class_pick_sword": (2000, 1, [1.0, 1.0], 0.0, "O hunk: the class pick confirmed, sword"),
    "class_pick_magic": (2000, 1, [1.0, 1.0], 0.0, "O hunk: the class pick confirmed, magic"),
    "class_pick_bow": (2000, 1, [1.0, 1.0], 0.0, "O hunk: the class pick confirmed, bow"),
    "game_start": (5000, 1, [1.0, 1.0], 0.0, "F hunk: NEW GAME or CONTINUE confirmed on the title (under the fade, quiet)"),
}
# enemy kind -> family (tell, hurt); a kind not listed: flesh hurt, no family tell
FAMILY: dict = {
    "forest_root_thrall": ["root", "root"], "forest_mawroot": ["root", "root"], "snow_stump": ["root", "root"],
    "forest_rot_crow": ["crow", "flesh"], "wl_kite": ["crow", "flesh"],
    "ichor_thrall": ["thrall", "flesh"], "hollow_acolyte": ["thrall", "spirit"],
    "mote_moth": ["moth", "spirit"], "snow_wisp": ["moth", "spirit"], "snow_bell": ["", "spirit"], "lens_warden": ["", "spirit"],
    "snow_warden": ["", "armor"], "snow_pilgrim": ["", "armor"], "snow_tortoise": ["", "armor"], "ox_carrier": ["", "armor"], "wl_mule": ["", "armor"],
}
# id -> (SoundCues id, gap_ms, voices, extra db, booked length s, hook). The plea at 1 HP has NO sound: the music falls away there (M3); plea_toll is the KILL bell
REUSE: dict = {
    "ui_move": ("menu_move", 90, 1, 0.0, 0.08, "F: every menu's up / down (the locked tick, unchanged; 90 ms = its own gate in the Tab tree, never faster)"),
    "ui_confirm": ("menu_confirm", 334, 1, 0.0, 0.2, "F: every menu's accept (locked, unchanged)"),
    "ui_blocked": ("cant_afford", 334, 1, 0.0, 0.25, "F: a dim or locked entry (locked, unchanged)"),
    "ui_slider": ("menu_move", 90, 1, -8.0, 0.06, "F / M: a Settings slider step (the locked tick, 8 dB quieter, its own 90 ms gate: never faster than in the Tab tree)"),
    "seren_chip": ("enemy_duelist_guard", 334, 1, 0.0, 0.25, "O hunk: his blow on her guard"),
    "enemy_die_missing": ("enemy_die", 334, 2, 0.0, 0.5, "Events.enemy_died for a kind whose data names no death (the existing generic death)"),
}
ABOUT = ("Run 60 lane S (SOUND > R60 SFX, R60Scope.sfx()): the NEW effect events. R60Sfx.play(&\"<id>\") does nothing while the row is OFF. "
         "files: 3 takes, round robin (never the same twice), pitch in `pitch`, volume +/- vary_db, `db` on top; reuse: an EXISTING SoundCues id played "
         "through SoundCues.play_id unchanged (its own files, pitch and gate: a locked sound is never louder or more frequent than where GG approved it). "
         "gap_ms = the least time between two starts of the event (90 ms for the menu tick and the slider: the locked tick's own gate in the Tab tree, never faster; >= 334 for the rest: nothing over 3 a second); "
         "voices = at most that many sounding at once (<= 2); max_live = this layer's sounds at once. Every file: rms50 at or under the median of the 267 locked "
         "files (-15.05 dBFS), peak <= -3 dBFS (tools/r60s/sfx_tool.py check). Source: PixelLab create_sound_effect (docs/pixellab_log_r60_s.md; licence lines in "
         "docs/elevenlabs_log_r60.md); ElevenLabs refused the key (HTTP 401).")


def main() -> int:
    ev: dict = {}
    for k, (gap, v, pr, db, hook) in OWN.items():
        fs = sorted(p.relative_to(ROOT).as_posix() for p in (ROOT / "audio" / "r60" / "sfx").glob(f"{k}_0*.wav"))
        if len(fs) != 3:
            print(f"FAIL {k}: {len(fs)} files")
            return 1
        ev[k] = {"files": ["res://" + f for f in fs], "db": db, "gap_ms": gap, "voices": v, "pitch": pr, "vary_db": 1.0, "hook": hook}
    for k, (rid, gap, v, db, ln, hook) in REUSE.items():
        ev[k] = {"reuse": rid, "db": db, "gap_ms": gap, "voices": v, "len_s": ln, "hook": hook}
    out = {"_about": ABOUT, "max_live": 4, "low_health": {"below": 0.25, "every_ms": 1200}, "enemy_family": FAMILY, "events": ev}
    (ROOT / "data" / "audio" / "r60_sfx.json").write_text(json.dumps(out, indent=1) + "\n", encoding="utf-8", newline="\n")
    print(f"data/audio/r60_sfx.json: {len(ev)} events ({len(OWN)} own, {len(REUSE)} reuse)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
