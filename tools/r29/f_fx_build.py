#!/usr/bin/env python3
"""Run 29 lane F: bake the pixelfx picks (data/fx_picks.json rows F01-F24, picked by eye on proofs/fx_pick/) into game sheets.
The pipeline of tools/r22/a_fx_build.py (pixelfx render via tools/arcs/export_arc.mjs, fx_import validation, assets/approved/fx/<id>/,
a catalog) with its own recipes and catalog; colours snap to master colours by NAME (the Forest ramps are master colours, never ivory).

  python tools/r29/f_fx_build.py all [--godot]      -> tools/pixelfx/calamity-recipes-r29f.json, data/fx_catalog_r29f.json
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
sys.path.insert(0, str(ROOT / "tools" / "arcs"))
sys.path.insert(0, str(ROOT / "tools" / "r20"))
sys.path.insert(0, str(ROOT / "tools" / "r22"))
sys.path.insert(0, str(ROOT / "tools" / "r29"))
import build_arcs  # noqa: E402
import fx_r6b_build  # noqa: E402
from f_fx_pick import FOREST_RAMPS  # noqa: E402

RECIPES = ROOT / "tools" / "pixelfx" / "calamity-recipes-r29f.json"
CATALOG = ROOT / "data" / "fx_catalog_r29f.json"

# game id -> (pixelfx effect, ramp, extra recipe keys). Pick rows in data/fx_picks.json ("row": "F..").
PICKS: dict[str, tuple[str, str, dict]] = {
    "r29f_hit_light": ("impacts/hit-spark", "steel", {}),
    "r29f_hit_heavy": ("calamity/big-hit", "ferrum", {}),
    "r29f_hit_kill": ("calamity/crit-hit", "steel", {}),
    "r29f_punch": ("impacts/blunt-hit", "bone", {"last": 5}),  # the thud only: its dithered dust tail (frames 10+) read as a screen-door cloud
    "r29f_kick_rise": ("calamity/dash-wind", "bone", {"angles": [-90]}),
    "r29f_kick_land": ("impacts/heavy-landing", "f_ground", {}),
    "r29f_dash_dust": ("calamity/dust-puff", "f_dust", {}),  # f_ground vanished on the dark floor (strip): lifted dirt, a step lighter
    "r29f_dash_wind": ("calamity/dash-wind", "steel", {}),
    "r29f_ricochet": ("impacts/ricochet", "steel", {}),
    "r29f_drip": ("water/drip", "f_mould", {}),
    "r29f_leaf": ("calamity/world_leaf", "f_leaf", {}),  # weather/falling-leaves is a 322 x 182 x 150-frame screen: over every budget; one leaf, spawned sparsely
    "r29f_spore_flare": ("impacts/hit-spark", "f_danger", {}),
    "r29f_root_burst": ("nature/root-snare", "f_bark", {"speed": 2, "last": 9}),  # strip: crimson piles stayed 2.7 s after the root stopped hurting (danger colour on no danger): bark debris, short
    "r29f_pod_thorns": ("nature/thorns", "f_danger", {"crop": [40, 70, 40, 8], "speed": 2, "last": 8}),  # its hit is one tick: the thorns are gone before the dither tail  # the burst's hit box is 64 wide: the look no wider than ~80
    "r29f_tear": ("nature/vine-whip", "f_bark", {}),
    "r29f_kill_leaves": ("nature/leaf-storm", "f_bark", {}),
    "r29f_spare_bloom": ("nature/healing-bloom", "f_teal", {"speed": 2}),
    "r29f_maw_bite": ("melee/claw-swipe", "f_danger", {}),
    "r29f_log_land": ("nature/quake", "f_bark", {"speed": 2, "crop": [56, 16, 56, 10]}),  # the rubble row only: its dithered dust cloud covered his body (strip)
    "r29f_crow_dive": ("calamity/dash-wind", "f_bark", {}),
    "r29f_bark_death": ("nature/leaf-storm", "f_bark", {"speed": 2, "last": 10}),  # the Forest enemies' deaths: bark flakes thrown (take 2; take 1 dirt-explosion = a dithered dome; shatter-death / disintegrate are actor effects)
    "r29f_husk_burst": ("nature/acid-splash", "f_danger", {"speed": 2, "last": 10}),  # its hit is the landing tick: no crimson pool left lying (danger colour on no danger)
}


def master_names() -> dict[str, str]:
    pal = json.loads((ROOT / "art" / "palette.json").read_text(encoding="utf-8"))
    return {c["hex"].lower(): c["name"] for c in pal["master"]}


def ramp_hex(ramp: str) -> list[str]:
    if ramp in FOREST_RAMPS:
        return list(FOREST_RAMPS[ramp])
    pal = json.loads((ROOT / "art" / "palette.json").read_text(encoding="utf-8"))
    r = list(pal["ramps"][ramp])
    if r[-1].lower() != "#f8f2e0":
        r.append("#f8f2e0")
    return r


def recipes() -> dict:
    names = master_names()
    out: dict = {"_about": "Run 29 lane F: the pixelfx pass (tools/r29/f_fx_build.py writes this; picks in data/fx_picks.json rows F..)."}
    for gid, (eff, ramp, extra) in PICKS.items():
        hexes = ramp_hex(ramp)
        snap = ramp if ramp not in FOREST_RAMPS else ",".join(names[h.lower()] for h in hexes)
        if ramp not in FOREST_RAMPS:
            snap += ",white"
        r = {"effect": eff, "opts": {"palette": hexes}, "angles": extra.get("angles", [0]), "angle_opt": "angle", "pad": 1,
             "snap": snap, "ramp": ramp, "fps": 30 if eff.split("/")[0] in ("impacts", "calamity", "melee") else 15, "tail_min": 4,
             "outline": False}
        for k in ("crop", "speed", "last"):
            if k in extra:
                r[k] = extra[k]
        out[gid] = r
    return out


_inner = build_arcs.render
_trim = None


def _render(gid: str, r: dict):
    png, js = _inner(gid, r)
    _trim(png, js)
    return png, js


def main() -> int:
    global _trim
    from a_fx_build import _trim as t  # (importing it points build_arcs at r22a's files: everything is set back to ours below)
    _trim = t
    RECIPES.write_text(json.dumps(recipes(), indent=1) + "\n", encoding="utf-8")
    build_arcs.RECIPES = RECIPES
    build_arcs.CATALOG = CATALOG
    build_arcs.render = _render
    return fx_r6b_build.main()


if __name__ == "__main__":
    raise SystemExit(main())
