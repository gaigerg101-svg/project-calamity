#!/usr/bin/env python3
"""Renders and imports the rain room's weather effects (Night 02 block B1b, lane B) into data/fx_catalog_world.json.

  python tools/boss_art/weather_fx.py            # every effect below
  python tools/boss_art/weather_fx.py rain_far_1 # one

pixelfx forks in tools/pixelfx/src/fx/calamity/ (world_rain, world_drop_splash, world_leaf), exported with
tools/pixelfx/tools/game-export.mjs (solid pixels, alpha 0/255, snapped to master-palette colours), then imported by
tools/fx_import.py into assets/approved/fx/<id>/ (the catalog is the world one, so lane A's data/fx_catalog.json is never touched).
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

ROOT = Path(__file__).resolve().parent.parent.parent
WIP = ROOT / "assets" / "wip" / "fx"
EXPORTER = ROOT / "tools" / "pixelfx" / "tools" / "game-export.mjs"
CATALOG = "data/fx_catalog_world.json"

COOL = "night,dusk,cloth_mid,lavender,steel,white"
RUST = {"palette": ["#3b221f", "#8a4410", "#bf5700", "#e8823a", "#ffc890"]}
STRAW = {"palette": ["#3b221f", "#6b4230", "#9c6a42", "#b8a58a", "#f8f2e0"]}
WINE = {"palette": ["#1a1526", "#7a3f48", "#9a1d3c", "#e0314a", "#ff7a66"]}

# id -> pixelfx effect, options, fps, kind, snap, ramp, max cell side
SPECS: dict[str, dict] = {}
# three pre-rendered leans (dx per dy; x 320 is a whole number, so a tile below at x + lean * 320 continues every streak), the room
# mirrors them with flip_h for the other wind. far = behind the world, near = in front of it.
for layer in ("far", "near"):
    for i, slant in enumerate((-0.125, -0.25, -0.5)):
        SPECS[f"rain_{layer}_{i}"] = {"effect": "calamity/world_rain", "opts": {"layer": layer, "slant": slant}, "fps": 30, "kind": "boss",
                                      "snap": COOL, "ramp": "steel", "max": 320, "gid": f"world_rain_{layer}_{i}"}
SPECS["splash_s"] = {"effect": "calamity/world_drop_splash", "opts": {"size": 0.3}, "fps": 30, "kind": "spark", "snap": COOL, "ramp": "steel", "max": 24, "gid": "world_splash_s"}
SPECS["splash_l"] = {"effect": "calamity/world_drop_splash", "opts": {"size": 0.85}, "fps": 30, "kind": "spark", "snap": COOL, "ramp": "steel", "max": 24, "gid": "world_splash_l"}
for k, (seed, dx) in {"a": (3, -24), "b": (5, 20), "c": (9, 0)}.items():
    SPECS[f"bolt_{k}"] = {"effect": "calamity/world_lightning_bolt", "opts": {"seed": seed, "dx": dx}, "fps": 30, "kind": "boss", "snap": COOL, "ramp": "steel",
                          "max": 320, "gid": f"world_bolt_{k}"}
# fire/candle at 10 fps (40 frames x 56 px = 2240 px): the pitch-black room's lanterns
SPECS["candle"] = {"effect": "fire/candle", "opts": {}, "fps": 10, "kind": "charged", "snap": "outline,ichor,umbra,bone,steel,hero_leather,sagitta,white", "ramp": "ichor",
                   "max": 128, "gid": "world_candle"}
SPECS["leaf_rust"] = {"effect": "calamity/world_leaf", "opts": RUST, "fps": 12, "kind": "spark", "snap": "leather_dark,leather_mid,leather_tan,umbra_2,umbra_3,umbra_4,ichor_1,bone_tan,white", "ramp": "umbra", "max": 24, "gid": "world_leaf_rust"}
SPECS["leaf_straw"] = {"effect": "calamity/world_leaf", "opts": STRAW, "fps": 12, "kind": "spark", "snap": "leather_dark,leather_mid,leather_tan,bone_tan,white", "ramp": "bone", "max": 24, "gid": "world_leaf_straw"}
SPECS["leaf_wine"] = {"effect": "calamity/world_leaf", "opts": WINE, "fps": 12, "kind": "spark", "snap": "night,skin_shade,ferrum_1,ferrum_2,ferrum_3,ferrum_4", "ramp": "ferrum", "max": 24, "gid": "world_leaf_wine"}


def run(cmd: list[str], cwd: Path | None = None) -> str:
    r = subprocess.run(cmd, cwd=cwd, capture_output=True, text=True)
    if r.returncode != 0:
        sys.stderr.write(r.stdout + r.stderr)
        raise SystemExit(f"command failed: {' '.join(cmd[:6])}")
    return r.stdout


def build(key: str, spec: dict) -> None:
    gid = spec["gid"]
    out = WIP / gid
    if out.exists():
        shutil.rmtree(out)
    out.mkdir(parents=True)
    cmd = ["node", str(EXPORTER), spec["effect"], "--name", gid, "--out", str(out), "--opts", json.dumps(spec["opts"]), "--angles", "0",
           "--snap", spec["snap"], "--ramp", spec["ramp"], "--fps", str(spec["fps"]), "--pad", "0", "--max", str(spec["max"]), "--keep-tail"]
    sys.stdout.write(run(cmd, cwd=ROOT / "tools" / "pixelfx"))
    png, js = out / f"{gid}.png", out / f"{gid}.json"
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
