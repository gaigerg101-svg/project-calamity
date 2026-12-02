#!/usr/bin/env python3
"""After tools/r22/a_fx_build.py: the SpriteFrames .tres for data/fx_catalog_r22a.json need the sheets imported FIRST (fx_import.gd loads the imported PNGs), so: import, fx_import, import.
The `fx_import: ... attack-timing errors` it prints are harmless (it also walks the attack tables), as for every catalog (tools/arcs/build_arcs.py run_godot_steps)."""
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
sys.path.insert(0, str(ROOT / "tools" / "arcs"))
import fx_import  # noqa: E402
from godot_slot import run_godot  # noqa: E402

r = run_godot(["--headless", "--path", str(ROOT), "--import"], exe=str(fx_import.GODOT), timeout_s=600)
print("import 1:", r.returncode)
fx_import.CATALOG = (ROOT / "data" / "fx_catalog_r22a.json").resolve()
rc = fx_import.run_godot()
r = run_godot(["--headless", "--path", str(ROOT), "--import"], exe=str(fx_import.GODOT), timeout_s=600)
print("fx_import rc", rc, "| import 2:", r.returncode)
