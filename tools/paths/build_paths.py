#!/usr/bin/env python3
"""build_paths: render lane-C upgrade-path effects (finishers path_*, statuses status_*, tools/pixelfx/calamity-recipes-proj.json) with lane B's arc exporter
(tools/arcs/export_arc.mjs: a single-angle sheet wraps into a grid under the 2560x2048 lint cap), validate like tools/fx_import.py, write the sheets to
assets/wip/fx/<id>/, move them to assets/approved/fx/<id>/ and write the entries to data/fx_catalog_proj.json, then merge the per-frame hit boxes of the path_* finishers into data/arc_rects.json.

  python tools/paths/build_paths.py path_blood path_ember     render + validate + catalog (+ rects)
  python tools/paths/build_paths.py all                       every recipe whose id starts with path_ or status_
  python tools/paths/build_paths.py ID --no-write             render and validate only

Why a wrapper: lane B's build_arcs.py and arc_rects.py read constants for recipe file, catalog and output. This file sets them to lane C's files and calls
their code unchanged (neither file is edited). data/arc_rects.json is rebuilt from fx_catalog_arcs.json only by tools/arcs/arc_rects.py, so after a
lane B rebuild run this once more to put the path finisher rects back (the Finisher falls back to its plain box without them).
"""
from __future__ import annotations

import argparse
import json
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
sys.path.insert(0, str(ROOT / "tools" / "arcs"))
import build_arcs  # noqa: E402
import arc_rects  # noqa: E402

RECIPES = ROOT / "tools" / "pixelfx" / "calamity-recipes-proj.json"
CATALOG = ROOT / "data" / "fx_catalog_proj.json"
RECT_FILE = ROOT / "data" / "arc_rects.json"
build_arcs.RECIPES = RECIPES
build_arcs.CATALOG = CATALOG


def approve(ids: list[str]) -> None:
    """Move each built sheet from assets/wip/fx/<id>/ to assets/approved/fx/<id>/ (like tools/fx_import.py does) and point the catalog entry there."""
    cat = json.loads(CATALOG.read_text(encoding="utf-8"))
    for gid in ids:
        src, dst = ROOT / "assets" / "wip" / "fx" / gid, ROOT / "assets" / "approved" / "fx" / gid
        dst.mkdir(parents=True, exist_ok=True)
        for ext in (".png", ".json"):
            shutil.copy2(src / f"{gid}{ext}", dst / f"{gid}{ext}")
        shutil.rmtree(src, ignore_errors=True)
        for key, ext in (("sheet", ".png"), ("json", ".json"), ("sprite_frames", ".tres")):
            cat[gid][key] = f"res://assets/approved/fx/{gid}/{gid}{ext}"
    CATALOG.write_text(json.dumps(dict(sorted(cat.items())), indent=1) + chr(10), encoding="utf-8", newline=chr(10))
    print(f"approved: {len(ids)} sheets -> assets/approved/fx (lint-clean, validated by build_arcs)")


def merge_rects(ids: list[str]) -> None:
    """Hit boxes of the finishers in `ids` (path_*) into data/arc_rects.json, other entries untouched."""
    cat = json.loads(CATALOG.read_text(encoding="utf-8"))
    sub = {k: v for k, v in cat.items() if k in ids and k.startswith("path_")}
    if not sub:
        return
    tmp_cat = ROOT / "assets" / "wip" / "fx" / "_paths_catalog_tmp.json"
    tmp_out = ROOT / "assets" / "wip" / "fx" / "_paths_rects_tmp.json"
    tmp_cat.write_text(json.dumps(sub), encoding="utf-8")
    arc_rects.CATALOG, arc_rects.OUT = tmp_cat, tmp_out
    try:
        arc_rects.build(False)
        new = json.loads(tmp_out.read_text(encoding="utf-8"))
    finally:
        tmp_cat.unlink(missing_ok=True)
        tmp_out.unlink(missing_ok=True)
    cur = json.loads(RECT_FILE.read_text(encoding="utf-8")) if RECT_FILE.exists() else {}
    cur.update(new)
    RECT_FILE.write_text(json.dumps(dict(sorted(cur.items())), indent=1) + "\n", encoding="utf-8", newline="\n")
    print(f"arc_rects: {len(new)} path finisher entries merged into {RECT_FILE.relative_to(ROOT)}")


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("ids", nargs="*")
    ap.add_argument("--no-write", action="store_true")
    ap.add_argument("--rects-only", action="store_true", help="only put the path finisher hit boxes back into data/arc_rects.json (after tools/arcs/arc_rects.py rebuilt it)")
    a = ap.parse_args()
    if a.rects_only:
        merge_rects(list(json.loads(CATALOG.read_text(encoding="utf-8"))))
        return 0
    recipes = build_arcs.load_recipes()
    ids = [k for k in recipes if k.startswith(("path_", "status_"))] if a.ids == ["all"] else a.ids
    bad = 0
    done: list[str] = []
    for gid in ids:
        if gid not in recipes:
            print(f"no recipe {gid}", file=sys.stderr)
            bad += 1
        elif build_arcs.build(gid, recipes[gid], not a.no_write):
            done.append(gid)
        else:
            bad += 1
    if done and not a.no_write:
        approve(done)
        merge_rects(done)
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
