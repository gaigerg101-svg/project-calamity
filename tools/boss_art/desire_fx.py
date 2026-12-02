#!/usr/bin/env python3
"""Renders and imports Desire's effects (Night 02 block B3, lane B) into data/fx_catalog_world.json.

  python tools/boss_art/desire_fx.py            # every effect below
  python tools/boss_art/desire_fx.py feather    # one

pixelfx forks in tools/pixelfx/src/fx/calamity/ (world_blink, world_palm_light, world_feather, world_holy_column, world_sigil, world_time_stop_in/out = arcane/time-stop cut in two) and pixelfx impacts/hit-spark, exported with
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

GOLD = ["#3b221f", "#8a4410", "#e08a14", "#ffc934", "#fff08a", "#f8f2e0", "#ffffff"]
SNAP_GOLD = "ichor,white,leather_dark"
SNAP_VIOLET = "arcanum,white,night"  # retired: Run 03 B2 recoloured every Desire effect to gold, ivory and white
GOLD5 = ["#8a4410", "#e08a14", "#ffc934", "#fff08a", "#f8f2e0"]

# id -> pixelfx effect, options, fps, kind, snap, ramp, max cell side, angles
SPECS: dict[str, dict] = {
    "blink_out": {"effect": "calamity/world_blink", "opts": {"dir": "out", "palette": GOLD5}, "fps": 30, "kind": "charged", "snap": SNAP_GOLD, "ramp": "ichor", "max": 128, "gid": "world_desire_blink_out"},
    "blink_in": {"effect": "calamity/world_blink", "opts": {"dir": "in", "palette": GOLD5}, "fps": 30, "kind": "charged", "snap": SNAP_GOLD, "ramp": "ichor", "max": 128, "gid": "world_desire_blink_in"},
    "smite": {"effect": "calamity/world_palm_light", "opts": {}, "fps": 30, "kind": "charged", "snap": SNAP_GOLD, "ramp": "ichor", "max": 128, "gid": "world_desire_smite"},
    "smite_hit": {"effect": "impacts/hit-spark", "opts": {"palette": GOLD}, "fps": 30, "kind": "charged", "snap": SNAP_GOLD, "ramp": "ichor", "max": 128, "gid": "world_desire_smite_hit", "keep": 10},
    "feather": {"effect": "calamity/world_feather", "opts": {}, "fps": 15, "kind": "impact", "snap": SNAP_GOLD, "ramp": "ichor", "max": 48, "gid": "world_desire_feather", "angles": "-45,-30,-15,0,15,30,45"},
    "pillar": {"effect": "calamity/world_holy_column", "opts": {}, "fps": 30, "kind": "boss", "snap": SNAP_GOLD, "ramp": "ichor", "max": 320, "gid": "world_desire_pillar"},
    "sigil_burst": {"effect": "calamity/world_holy_column", "opts": {"palette": GOLD5, "half": 17}, "fps": 30, "kind": "boss",
                    "snap": SNAP_GOLD, "ramp": "ichor", "max": 320, "gid": "world_desire_sigil_burst"},
    "clock_in": {"effect": "calamity/world_time_stop_in", "opts": {"palette": GOLD}, "fps": 20, "kind": "boss", "snap": SNAP_GOLD, "ramp": "ichor", "max": 200, "gid": "world_desire_clock_in"},
    "clock_out": {"effect": "calamity/world_time_stop_out", "opts": {"palette": GOLD}, "fps": 20, "kind": "boss", "snap": SNAP_GOLD, "ramp": "ichor", "max": 200, "gid": "world_desire_clock_out"},
    # Run 03 B2: phase 1 shield, its break, the phase 2 wings, floor columns and sunburst, the completed halo
    "shield": {"effect": "holy/divine-shield", "opts": {"radius": 36, "actor": 0}, "fps": 10, "kind": "charged", "snap": SNAP_GOLD, "ramp": "ichor", "max": 128, "gid": "world_desire_shield"},
    "sunburst": {"effect": "calamity/world_sunburst", "opts": {}, "fps": 30, "kind": "charged", "snap": SNAP_GOLD, "ramp": "ichor", "max": 128, "gid": "world_desire_sunburst"},
    "column_low": {"effect": "calamity/world_holy_column", "opts": {"height": 88}, "fps": 30, "kind": "boss", "snap": SNAP_GOLD, "ramp": "ichor", "max": 128, "gid": "world_desire_column_low"},
    "wings_open": {"effect": "calamity/world_wings", "opts": {}, "fps": 30, "kind": "charged", "snap": SNAP_GOLD, "ramp": "ichor", "max": 128, "gid": "world_desire_wings_open"},
    "wings_flap": {"effect": "calamity/world_wings_flap", "opts": {}, "fps": 30, "kind": "charged", "snap": SNAP_GOLD, "ramp": "ichor", "max": 128, "gid": "world_desire_wings_flap"},
    "halo": {"effect": "holy/halo", "opts": {}, "fps": 15, "kind": "charged", "snap": SNAP_GOLD, "ramp": "ichor", "max": 64, "gid": "world_desire_halo"},
    "sigil": {"effect": "calamity/world_sigil", "opts": {"palette": GOLD5}, "fps": 12, "kind": "arc", "snap": SNAP_GOLD, "ramp": "ichor", "max": 96, "gid": "world_desire_sigil"},
}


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
    cmd = ["node", str(EXPORTER), spec["effect"], "--name", gid, "--out", str(out), "--opts", json.dumps(spec["opts"]), "--angles", spec.get("angles", "0"),
           "--snap", spec["snap"], "--ramp", spec["ramp"], "--fps", str(spec["fps"]), "--pad", "1", "--max", str(spec["max"]), "--keep-tail"]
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
