#!/usr/bin/env python3
"""fx_r12a_build: Run 12 lane A effect sheets. The same import pipeline as tools/fx_r6b_build.py, its recipes in
tools/pixelfx/calamity-recipes-r12a.json, its entries in data/fx_catalog_r6b.json (FxSpawner already reads that catalog).

  python tools/fx_r12a_build.py loco_wall_dust [--godot]
"""
from __future__ import annotations

import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
import fx_r6b_build  # noqa: E402  (sets up build_arcs and the strip post-process)

fx_r6b_build.build_arcs.RECIPES = ROOT / "tools" / "pixelfx" / "calamity-recipes-r12a.json"

if __name__ == "__main__":
    sys.exit(fx_r6b_build.main())
