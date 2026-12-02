#!/usr/bin/env python3
"""build_r6b_sounds: Run 06 lane B (B3). Adds the sound ids of the ten right-click alternates, the accessories and the landings to data/attack_sounds.json
(appends the ids; to re-run, `git checkout data/attack_sounds.json` first) and writes data/fx_sounds_r6b.json (sheet id -> sound id, played when FxSpawner spawns the sheet).

    python tools/sound/build_r6b_sounds.py

Only files that are already imported and licensed (audio/sfx: Pixel Combat, CC BY 4.0 Helton Yan, credited in CREDITS.md). Nothing new is recorded or
bought. Picked by name, family and length; NOBODY LISTENED. Magic comes from the Pixel Combat magic folder first (fx_cast_magic_*, fx_hit_magic_*).
Each layer = a pool of bare file names played round robin (never the same twice in a row), db gain; the code adds +/-5% pitch.
"""
from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
REG = ROOT / "data" / "attack_sounds.json"
OUT_MAP = ROOT / "data" / "fx_sounds_r6b.json"


def pool(prefix: str, n: int) -> list[str]:
    return [f"{prefix}_{i:02d}" for i in range(1, n + 1)]


def layer(files: list[str], db: float) -> dict:
    return {"files": files, "db": db}


W_LIGHT, W_MED, W_HEAVY = pool("fx_whoosh_sword_light", 4), pool("fx_whoosh_sword_medium", 4), pool("fx_whoosh_sword_heavy", 4)
H_MED, H_FIN, H_CRACK, H_BODYH = pool("fx_hit_sword_medium", 4), pool("fx_hit_sword_finisher", 4), pool("fx_hit_sword_crack", 4), pool("fx_hit_sword_bodyheavy", 3)
M_AIR, M_BURST, M_BEAM, M_BOLT = pool("fx_cast_magic_air", 4), pool("fx_cast_magic_burst", 3), pool("fx_cast_magic_beam", 4), pool("fx_cast_magic_bolt", 5)
M_ZAP, M_HBOLT = pool("fx_hit_magic_zap", 4), pool("fx_hit_magic_bolt", 5)
D_HEAVY, D_CRIT = pool("fx_whoosh_dagger_heavy", 3), pool("fx_hit_dagger_crit", 4)
VINE, SNARE, SPIKE = pool("fx_hit_vine", 4), pool("fx_hit_snare", 4), pool("fx_tail_spike", 4)
BOW_CH = pool("fx_hit_bow_charged", 4)
CLOTH_J, CLOTH_L = pool("fx_cloth_jump", 3), pool("fx_cloth_land", 3)
THUMP, CRACK = ["layer_body_thump_01"], pool("fx_hit_sword_crack", 4)
LAND_HARD = ["sfx_move_land_hard_01", "sfx_move_land_hard_02"]
JUMP_DBL = ["sfx_move_jump_double_01"]

SOUNDS: dict[str, list[dict]] = {
    # --- the ten alternates (frames are in data/alt_fx_r6b.json "events")
    "alt_spin_whoosh": [layer(W_MED, -8.0), layer(W_LIGHT, -13.0)],
    "alt_spin_hit": [layer(H_MED, -6.0)],
    "alt_cleave_whoosh": [layer(W_HEAVY, -7.0)],
    "alt_cleave_slam": [layer(H_FIN, -5.0), layer(THUMP, -8.0), layer(CRACK, -12.0)],
    "alt_reaper_whoosh": [layer(W_HEAVY, -9.0), layer(W_LIGHT, -15.0)],
    "alt_reaper_hit": [layer(H_BODYH, -6.0)],
    "alt_rune_circle": [layer(M_AIR, -9.0)],
    "alt_rune_pillar": [layer(M_BURST, -6.0), layer(M_ZAP, -11.0), layer(THUMP, -14.0)],
    "alt_star_cast": [layer(M_AIR, -10.0)],
    "alt_star_land": [layer(M_HBOLT, -9.0)],
    "alt_void_cast": [layer(M_BEAM, -11.0), layer(M_AIR, -13.0)],
    "alt_hands_rise": [layer(VINE, -8.0), layer(SPIKE, -13.0)],
    "alt_hands_clench": [layer(SNARE, -9.0)],
    "alt_life_cut": [layer(D_HEAVY, -8.0)],
    "alt_life_hit": [layer(D_CRIT, -7.0)],
    "alt_life_drain": [layer(M_ZAP, -13.0), layer(CLOTH_J, -15.0)],
    "alt_ice_shatter": [layer(BOW_CH, -8.0), layer(CRACK, -11.0)],
    # --- accessories and landings (played when the sheet spawns: data/fx_sounds_r6b.json)
    "acc_wings_flap": [layer(CLOTH_J, -9.0), layer(JUMP_DBL, -11.0)],
    "acc_storm_clap": [layer(M_ZAP, -5.0), layer(M_BURST, -8.0), layer(THUMP, -8.0)],
    "acc_lantern_slam": [layer(LAND_HARD, -5.0), layer(THUMP, -7.0), layer(CRACK, -12.0)],
    "acc_feathers": [layer(CLOTH_J, -16.0)],
    "land_hard_dust": [layer(LAND_HARD, -9.0), layer(CLOTH_L, -12.0)],
}

# sheet id -> sound id, played once when FxSpawner spawns the sheet (not for ember flames: they come every 5 ticks)
FX_SOUNDS = {
    "lightning_thunderclap": "acc_storm_clap",
    "impacts_ground_slam": "acc_lantern_slam",
    "holy_feather_burst": "acc_feathers",
    "land_hard": "land_hard_dust",
    "alt_ice_shatter": "alt_ice_shatter",
}


def main() -> int:
    """Text insertion: the registry keeps its own formatting; the new ids are appended just before the closing braces."""
    text = REG.read_text(encoding="utf-8")
    base = json.loads(text)
    clash = [k for k in SOUNDS if k in base["sounds"]]
    if clash:
        raise SystemExit("ids already in the registry (git checkout data/attack_sounds.json first): " + ", ".join(clash))
    parts = []
    for sid, layers in SOUNDS.items():
        body = json.dumps({"layers": layers}, indent=2).replace("\n", "\n    ")
        parts.append('    "%s": %s' % (sid, body))
    tail = "\n  }\n}"
    stripped = text.rstrip()
    assert stripped.endswith(tail), "unexpected registry ending"
    REG.write_text(stripped[: -len(tail)] + ",\n" + ",\n".join(parts) + tail + "\n", encoding="utf-8", newline="\n")
    json.loads(REG.read_text(encoding="utf-8"))
    about = "Run 06 lane B (B3): FxSpawner plays this sound id when it spawns the sheet (game/fx/fx_sounds.gd; F2 FX > FX SOUNDS NEW). Built by tools/sound/build_r6b_sounds.py."
    OUT_MAP.write_text(json.dumps({"_about": about, **FX_SOUNDS}, indent=1) + "\n", encoding="utf-8", newline="\n")
    print(f"{len(SOUNDS)} sound ids -> {REG.name}; {len(FX_SOUNDS)} sheet sounds -> {OUT_MAP.name}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
