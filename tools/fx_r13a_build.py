#!/usr/bin/env python3
"""fx_r13a_build: Run 13 lane A: the finale's effects (data/fx_picks.json rows 60-71). The pipeline of tools/fx_r6b_build.py with its own recipes and catalog:
tools/pixelfx/calamity-recipes-r13a.json -> data/fx_catalog_r13a.json. python tools/fx_r13a_build.py all [--godot]"""
from __future__ import annotations

import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
sys.path.insert(0, str(ROOT / "tools" / "arcs"))
import build_arcs  # noqa: E402
import fx_r6b_build  # noqa: E402

build_arcs.RECIPES = ROOT / "tools" / "pixelfx" / "calamity-recipes-r13a.json"
build_arcs.CATALOG = ROOT / "data" / "fx_catalog_r13a.json"

if __name__ == "__main__":
    raise SystemExit(fx_r6b_build.main())
