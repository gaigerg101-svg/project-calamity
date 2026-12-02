#!/usr/bin/env python3
"""Renders and imports the Golem's effects (Night 02 block B2, lane B) into data/fx_catalog_world.json.

  python tools/boss_art/world_fx.py            # every effect below
  python tools/boss_art/world_fx.py slam       # one

Each effect is a pixelfx effect exported with tools/pixelfx/tools/game-export.mjs (solid pixels, alpha 0/255, glow not baked)
at a low fps and cropped to its first N frames (a sheet is one row of frames and may be 2560 px wide at most), snapped to
master-palette colours, then imported by tools/fx_import.py into assets/approved/fx/<id>/ (the catalog is the world one, so
lane A's data/fx_catalog.json is never touched). Gold = the Golem's Ichor (golem_ichor ramp), stone = the golem ramp.
After a run: python tools/godot_slot.py -- --headless --path . --import   (the shared slot), then
CALAMITY_GODOT_SLOT=... python tools/godot_slot.py -- --headless --path . --script res://tools/fx_import.gd -- --catalog=res://data/fx_catalog_world.json
(it exits 1 at the end because it also checks every attack's fx_id against the catalog it was given; the SpriteFrames are built).
"""
from __future__ import annotations

import json
import shutil
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from relic_fx import crop_sheet  # noqa: E402  (the same crop that fitted the relic effects)

ROOT = Path(__file__).resolve().parent.parent.parent
WIP = ROOT / "assets" / "wip" / "fx"
EXPORTER = ROOT / "tools" / "pixelfx" / "tools" / "game-export.mjs"
CATALOG = "data/fx_catalog_world.json"

STONE = ["#23202b", "#4a4e5c", "#766c98", "#d9cbb0", "#f8f2e0"]  # golem ramp + white
GOLD = ["#7a2e3a", "#8a4410", "#f2a93b", "#fff08a", "#f8f2e0"]    # rust, ichor_1, golem gold, ichor_4, white
STONE_SPARKS = ["#f8f2e0", "#d9cbb0", "#766c98", "#4a4e5c"]
GOLD_SPARKS = ["#f8f2e0", "#fff08a", "#f2a93b", "#8a4410"]

# id -> pixelfx effect, options, fps, frames kept, kind, snap, ramp
SPECS: dict[str, dict] = {
    # impacts/ground-slam: the floor flashes and cracks, two crescent shock waves race out, dust, rocks: the Open Arms Slam
    "slam": {"effect": "impacts/ground-slam", "opts": {"palette": STONE, "reach": 70}, "fps": 15, "keep": 12, "kind": "boss", "snap": "golem,white", "ramp": "golem", "max": 213},
    # impacts/blunt-hit: a heavy soft thud, inked wedges, a squashed ring of dust: the fist, rubble and boulder landing
    "blunt": {"effect": "impacts/blunt-hit", "opts": {"palette": STONE}, "fps": 20, "keep": 14, "kind": "charged", "snap": "golem,white", "ramp": "golem", "max": 128},
    # melee/claw-swipe: three claw marks rake down (gold: the Golem's phase 2 hand)
    "claw": {"effect": "melee/claw-swipe", "opts": {"palette": GOLD, "sparks": GOLD_SPARKS}, "fps": 15, "keep": 12, "kind": "charged", "snap": "golem_ichor,golem,white", "ramp": "golem_ichor", "max": 128},
    # calamity/charge-motes: motes spiral in to a small orb (the chest cracking open, and the gold flying into the hero)
    "motes": {"effect": "calamity/charge-motes", "opts": {"palette": GOLD, "r": 3, "seed": 5}, "fps": 30, "keep": 24, "kind": "impact", "snap": "golem_ichor,white", "ramp": "golem_ichor", "max": 48},
    "absorb": {"effect": "calamity/charge-motes", "opts": {"palette": GOLD, "r": 5, "seed": 9}, "fps": 30, "keep": 24, "kind": "charged", "snap": "golem_ichor,white", "ramp": "golem_ichor", "max": 64},
    # fire/flame-pillar recoloured gold: the floor cracks and glows, a column erupts (phase 2)
    "pillar": {"effect": "fire/flame-pillar", "opts": {"palette": GOLD, "height": 70}, "fps": 12, "keep": 12, "kind": "boss", "snap": "golem_ichor,golem,white", "ramp": "golem_ichor", "max": 213},
    # impacts/hit-spark: a sharp cross flare and sparks: a tap that clinks off the plea
    "clink": {"effect": "impacts/hit-spark", "opts": {"palette": STONE}, "fps": 20, "keep": 8, "kind": "charged", "snap": "golem,golem_ichor,white", "ramp": "golem", "max": 96},
}


def run(cmd: list[str], cwd: Path | None = None) -> str:
    r = subprocess.run(cmd, cwd=cwd, capture_output=True, text=True)
    if r.returncode != 0:
        sys.stderr.write(r.stdout + r.stderr)
        raise SystemExit(f"command failed: {' '.join(cmd[:6])}")
    return r.stdout


def build(key: str, spec: dict) -> None:
    gid = f"world_golem_{key}"
    out = WIP / gid
    if out.exists():
        shutil.rmtree(out)
    out.mkdir(parents=True)
    cmd = ["node", str(EXPORTER), spec["effect"], "--name", gid, "--out", str(out), "--opts", json.dumps(spec["opts"]), "--angles", "0",
           "--snap", spec["snap"], "--ramp", spec["ramp"], "--fps", str(spec["fps"]), "--pad", "1"]
    sys.stdout.write(run(cmd, cwd=ROOT / "tools" / "pixelfx"))
    png, js = out / f"{gid}.png", out / f"{gid}.json"
    crop_sheet(png, js, int(spec["keep"]))
    sys.stdout.write(run([sys.executable, str(ROOT / "tools" / "fx_import.py"), str(png), str(js), "--id", gid, "--kind", spec["kind"], "--ramp",
                          spec["ramp"], "--catalog", CATALOG], cwd=ROOT))


def main() -> int:
    keys = sys.argv[1:] or list(SPECS)
    for k in keys:
        if k not in SPECS:
            raise SystemExit(f"unknown effect {k} (known: {', '.join(SPECS)})")
        print(f"== {k}")
        build(k, SPECS[k])
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
