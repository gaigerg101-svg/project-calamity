#!/usr/bin/env python3
"""set_layers: write the Run 06 body fields (layer, dirs, plant) into the AttackData .tres files (Run 06, lane A, rule 16 and 18).

    python -I tools/pixellab/set_layers.py          # idempotent; run again after data/attacks/make_attacks.py (it does not know these fields)

upper = torso + arms + weapon on the upper layer while the legs keep the locomotion clip (light hits, air hits, up, casts, shots);
full  = one committed full-body drawing (hit 3 / finishers, RMB specials, slams, parry); plant = the feet plant (speed eases to 0 in 6 ticks).
dirs: 1 forward only, 5 melee (forward, up-forward, up; in the air also down-forward and down), 8 ranged.
The `_pl` twin of a move gets the same values as the move it stands in for.
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ATTACKS = Path(__file__).resolve().parent.parent.parent / "data" / "attacks"

# id (without _pl) -> (layer, dirs, plant)
UPPER5 = {"ferrum_slash_1", "ferrum_slash_2", "ferrum_air_slash", "ferrum_up_slash",
          "umbra_flurry_l", "umbra_flurry_r", "umbra_air_l", "umbra_air_r", "umbra_up"}
UPPER8 = {"arcanum_bolt_l", "arcanum_bolt_r", "arcanum_air_l", "arcanum_air_r",
          "arcanum_beam", "arcanum_beam_small", "arcanum_beam_air", "arcanum_beam_small_air",
          "sagitta_quick", "sagitta_quick_air", "sagitta_draw", "sagitta_draw_air", "sagitta_heavy", "sagitta_heavy_air"}
FULL_PLANT = {"ferrum_slash_3", "ferrum_parry", "ferrum_parry_catch", "umbra_flurry_3", "umbra_parry", "umbra_parry_catch",
              "arcanum_parry", "arcanum_parry_catch",
              "sagitta_plasma", "sagitta_plasma_small", "sagitta_charge", "sagitta_parry", "sagitta_parry_catch"}
FULL_AIR = {"ferrum_pogo", "umbra_air_3", "umbra_dive", "umbra_blink", "sagitta_down", "sagitta_plasma_air", "sagitta_plasma_small_air", "sagitta_charge_air", "ferrum_dash_slash", "umbra_dash",
            "sagitta_backstep", "arcanum_fizzle"}


# Run 06 A (session 2): moves drawn by an upper-layer clip of data/anim/hero_pl/ (tools/pixellab/adopt_upper.py): upper cut + plant, and the clip id (body_clip).
# The clip's `for` table (tools/pixellab/recipes/upper_clips.json) ties it to the move's sprite_anim name with the holds that fit the move.
UPPER_PLANT = {"arcanum_burst", "arcanum_beam_charge"}  # layer upper + plant (the ground version; the air one does not plant, see plant_of)
UPPER_1 = {"arcanum_down", "arcanum_beam_charge_air"}  # layer upper, one direction (no plant)
BODY_CLIP = {
    "arcanum_bolt_r": "cast_r", "arcanum_air_r": "cast_r", "arcanum_bolt_l": "cast_l", "arcanum_air_l": "cast_l", "arcanum_down": "cast_r",
    "arcanum_burst": "cast_two", "arcanum_beam": "beam_fire", "arcanum_beam_small": "beam_fire", "arcanum_beam_air": "beam_fire",
    "arcanum_beam_small_air": "beam_fire", "arcanum_beam_charge": "beam_charge", "arcanum_beam_charge_air": "beam_charge",
    # Run 06 A s3: full-body parry clips (the plant needs a body_clip; the drawing comes from the move's fallback_anim and drawing_map)
    "ferrum_parry": "parry_ferrum", "ferrum_parry_catch": "parry_ferrum", "arcanum_parry": "parry_arcanum", "arcanum_parry_catch": "parry_arcanum",
}
PLANT_UPPER8 = {"arcanum_beam", "arcanum_beam_small"}  # ground beams plant


def values(base: str) -> tuple[str, int, bool] | None:
    if base in UPPER_PLANT:
        return "upper", 1, True
    if base in UPPER_1:
        return "upper", 1, False
    if base in PLANT_UPPER8:
        return "upper", 8, True
    if base in UPPER5:
        return "upper", 5, False
    if base in UPPER8:
        return "upper", 8, False
    if base in FULL_PLANT:
        return "full", 1, True
    if base in FULL_AIR:
        return "full", 1, False
    return None


def main() -> int:
    n = 0
    for f in sorted(ATTACKS.glob("*.tres")):
        text = f.read_text(encoding="utf-8")
        m = re.search(r'^id = &"([^"]+)"', text, re.M)
        if not m:
            continue
        base = m.group(1).removesuffix("_pl")
        v = values(base)
        if v is None:
            print("no rule for", m.group(1))
            continue
        text = re.sub(r"^(layer|dirs|plant) = .*\n", "", text, flags=re.M).rstrip("\n")
        if base in BODY_CLIP:  # an upper-layer clip draws this move (the _pl twin of a sword move already has its own body_clip)
            text = re.sub(r"^body_clip = .*(\n|$)", "", text, flags=re.M).rstrip("\n")  # (\n|$): the last line has no newline after the rstrip above
            text += f'\nbody_clip = &"{BODY_CLIP[base]}"'
        text += f'\nlayer = &"{v[0]}"\ndirs = {v[1]}\nplant = {"true" if v[2] else "false"}\n'
        f.write_text(text, encoding="utf-8", newline="\n")
        n += 1
    print("set layer/dirs/plant on", n, "attacks")
    return 0


if __name__ == "__main__":
    sys.exit(main())
