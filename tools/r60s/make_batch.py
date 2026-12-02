#!/usr/bin/env python3
"""Run 60 lane S: make every picked take of the batch from the raw PixelLab clips (C:/Users/gaige/calamity-r60s-raw/<event>_<n>.wav) into
audio/r60/sfx/<event>_0<k>.wav at the event's own level (TARGETS below: rms50 dBFS of the loudest 50 ms, never over the locked median), peak <= -3 dBFS.

  python tools/r60s/make_batch.py [--only=<event,event>] [--sheet=<png>]
Prints one line per file and the takes used. Takes: TAKES[event] = the raw take numbers in order (default 1, 2, 3).
"""
from __future__ import annotations

import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
RAW = Path("C:/Users/gaige/calamity-r60s-raw")

# event -> (rms50 target dBFS, fade-out s). The lead approved UI -24, world -20, tells -16 (01:19); the rest sit between, by role.
TARGETS: dict = {
    "ui_back": (-24.0, 0.03),
    "lamp_lit": (-20.0, 0.08), "gate_open": (-20.0, 0.06), "plate_show": (-26.0, 0.05), "plank_drop": (-22.0, 0.04),
    "parry_throw": (-19.0, 0.05), "parry_return": (-18.0, 0.06),
    "seren_tell_thrust": (-17.0, 0.04), "seren_tell_overhead": (-17.0, 0.04), "seren_blow": (-17.0, 0.03),
    "kit_moment": (-18.0, 0.1), "hero_heal": (-19.0, 0.08),
    "boss_tell_crook_sweep": (-16.0, 0.04), "boss_tell_lantern_motes": (-16.0, 0.06), "boss_tell_gold_question": (-16.0, 0.06),
    "boss_tell_blink_step": (-16.0, 0.03), "boss_tell_ichor_rain": (-18.0, 0.06), "boss_tell_hall_sweep": (-16.0, 0.05),
    "boss_strike": (-15.05, 0.04), "boss_mote": (-22.0, 0.03), "boss_gold_chime": (-16.0, 0.1), "boss_hurt": (-17.0, 0.04),
    "boss_phase": (-15.05, 0.15), "boss_kill": (-16.0, 0.15), "boss_spare": (-18.0, 0.15), "boss_door": (-17.0, 0.12),
    # P2
    "enemy_tell_root": (-18.0, 0.06), "enemy_tell_crow": (-18.0, 0.06), "enemy_tell_thrall": (-18.0, 0.06), "enemy_tell_moth": (-19.0, 0.06),
    "enemy_hurt_root": (-19.0, 0.04), "enemy_hurt_flesh": (-19.0, 0.04), "enemy_hurt_spirit": (-20.0, 0.05), "enemy_hurt_armor": (-19.0, 0.04),
    "hero_low": (-24.0, 0.06), "upgrade_ready": (-22.0, 0.08), "room_fade": (-26.0, 0.08), "shrine_rest": (-20.0, 0.15), "area_card": (-24.0, 0.2),
    # batch 3 (the lead, 03:05)
    "enemy_die_root": (-18.0, 0.12), "boss_kneel": (-19.0, 0.12), "class_pick_sword": (-20.0, 0.1), "class_pick_magic": (-20.0, 0.1),
    "class_pick_bow": (-20.0, 0.1), "game_start": (-24.0, 0.25),
}
TAKES: dict = {"boss_tell_blink_step": ["4@0.96", "4", "4@1.05"], "boss_hurt": [4, 5, 6], "boss_tell_lantern_motes": [1, "1@0.95", "1@1.05"]}  # "<take>@<rate>": a variant of one take
GLINT: dict = {"boss_tell_gold_question": 0.7}
ONSET: set = {"enemy_die_root", "boss_kneel", "boss_hurt", "boss_strike", "enemy_hurt_root", "enemy_hurt_flesh", "enemy_hurt_spirit", "enemy_hurt_armor", "seren_blow", "plank_drop",
              "parry_return", "hero_low", "boss_phase", "boss_kill", "gate_open", "boss_door", "ui_back", "boss_mote", "lamp_lit", "seren_tell_thrust"}  # impacts start on their tick
MAXLEN: dict = {"boss_hurt": 0.45, "boss_mote": 0.3, "boss_tell_blink_step": 0.45, "seren_blow": 0.3, "ui_back": 0.35,
          "enemy_tell_root": 0.7, "enemy_tell_crow": 0.6, "enemy_tell_thrall": 0.7, "enemy_tell_moth": 0.6, "enemy_hurt_root": 0.35, "enemy_hurt_flesh": 0.35,
          "enemy_hurt_spirit": 0.4, "enemy_hurt_armor": 0.35, "hero_low": 0.6, "upgrade_ready": 0.8, "room_fade": 0.6}


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    only = set(args["only"].split(",")) if "only" in args else None
    made: list = []
    for ev, (db, fade) in TARGETS.items():
        if only and ev not in only:
            continue
        for k, n in enumerate(TAKES.get(ev, [1, 2, 3]), start=1):
            take, _, rate = str(n).partition("@")
            src = RAW / f"{ev}_{take}.wav"
            if not src.exists():
                print(f"MISSING {src.name}")
                continue
            dst = ROOT / "audio" / "r60" / "sfx" / f"{ev}_0{k}.wav"
            r = subprocess.run([sys.executable, str(ROOT / "tools" / "r60s" / "sfx_tool.py"), "make", str(src), str(dst), f"--db={db}", f"--fade={fade}", f"--max={MAXLEN.get(ev, 0.0)}", f"--glint={GLINT.get(ev, 0.0)}", f"--rate={rate or '1'}", f"--onset={1 if ev in ONSET else 0}"],
                               capture_output=True, text=True)
            print((r.stdout or r.stderr).strip())
            made.append(str(dst.relative_to(ROOT)).replace("\\", "/"))
    if "sheet" in args and made:
        subprocess.run([sys.executable, str(ROOT / "tools" / "r60s" / "sfx_tool.py"), "sheet", args["sheet"]] + made)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
