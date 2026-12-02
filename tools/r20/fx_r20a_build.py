#!/usr/bin/env python3
"""fx_r20a_build: Run 20 lane A's effect sheets (the warm hit spark). The pipeline of tools/fx_r6b_build.py (pixelfx render, fx_import validation,
assets/approved/fx/<id>/, catalog) with its own recipes and catalog, plus a 1 px ink outline round every opaque pixel of every cell (alpha stays
0/255; the outline keeps the spark readable on Desire's pale body):

  tools/pixelfx/calamity-recipes-r20a.json -> data/fx_catalog_r20a.json   python tools/r20/fx_r20a_build.py all [--godot]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
sys.path.insert(0, str(ROOT / "tools" / "arcs"))
sys.path.insert(0, str(ROOT / "tools" / "r20"))
import build_arcs  # noqa: E402
import fx_r6b_build  # noqa: E402
from spark_cands import outline  # noqa: E402

build_arcs.RECIPES = ROOT / "tools" / "pixelfx" / "calamity-recipes-r20a.json"
build_arcs.CATALOG = ROOT / "data" / "fx_catalog_r20a.json"
_inner = build_arcs.render


def _render_outlined(gid: str, r: dict):
    png, js = _inner(gid, r)
    outline(png, json.loads(js.read_text(encoding="utf-8")))
    return png, js


build_arcs.render = _render_outlined

if __name__ == "__main__":
    raise SystemExit(fx_r6b_build.main())
