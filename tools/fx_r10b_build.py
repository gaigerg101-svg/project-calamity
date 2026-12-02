#!/usr/bin/env python3
"""fx_r6b_build: Run 10 lane B effect sheets (rows land in data/fx_catalog_r6b.json). Same pipeline as tools/arcs/build_arcs.py (pixelfx render via tools/arcs/export_arc.mjs, validate
like tools/fx_import.py, copy to assets/approved/fx/<id>/, catalog entries) with its own recipes and catalog:

  tools/pixelfx/calamity-recipes-r10b.json  ->  data/fx_catalog_r6b.json  (FxSpawner merges it, EXTRA_CATALOGS)

  python tools/fx_r6b_build.py all [--godot]          build everything
  python tools/fx_r6b_build.py dash_blink_out         one id
  python tools/fx_r6b_build.py ID --no-write          render + validate only (assets/wip/fx/ID)
  --godot  run tools/fx_import.gd for the catalog (SpriteFrames .tres) and `--import`, through the Godot slot
"""
from __future__ import annotations

import argparse
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
sys.path.insert(0, str(ROOT / "tools" / "arcs"))
import build_arcs  # noqa: E402
import fx_import  # noqa: E402

build_arcs.RECIPES = ROOT / "tools" / "pixelfx" / "calamity-recipes-r10b.json"
build_arcs.CATALOG = ROOT / "data" / "fx_catalog_r6b.json"


_render = build_arcs.render


def _render_and_strip(gid: str, r: dict):
    """build_arcs.render, then (recipe keys) post-process the sheet; it stays alpha 0/255:
      strip_colors  delete every pixel of those colours
      erase_rel     [[dx0, dy0, dx1, dy1], ...] rectangles relative to the sheet pivot, erased in every cell (the part of a pixelfx effect we do not want)
      despeckle     delete pixels with no opaque 4-neighbour (the dithered shaft of light, isolated sparks) in every cell
    """
    png, js = _render(gid, r)
    if r.get("once"):  # a looping pixelfx effect played once (recipe key once): the sheet says loop false
        import json as _j
        m = _j.loads(js.read_text(encoding="utf-8"))
        m["meta"]["pixelfx"]["loop"] = False
        js.write_text(_j.dumps(m, indent=1), encoding="utf-8")
    if not (r.get("strip_colors") or r.get("erase_rel") or r.get("despeckle")):
        return png, js
    import json
    from PIL import Image
    meta = json.loads(js.read_text(encoding="utf-8"))
    pv = meta["meta"]["pixelfx"]["pivot"]
    gone = {tuple(int(c[i:i + 2], 16) for i in (1, 3, 5)) for c in r.get("strip_colors", [])}
    im = Image.open(png).convert("RGBA")
    px = im.load()
    for fr in meta["frames"]:
        f = fr["frame"]
        x0, y0, w, h = f["x"], f["y"], f["w"], f["h"]
        for y in range(h):
            for x in range(w):
                if px[x0 + x, y0 + y][3] and px[x0 + x, y0 + y][:3] in gone:
                    px[x0 + x, y0 + y] = (0, 0, 0, 0)
        for dx0, dy0, dx1, dy1 in r.get("erase_rel", []):
            for y in range(max(0, pv[1] + dy0), min(h, pv[1] + dy1 + 1)):
                for x in range(max(0, pv[0] + dx0), min(w, pv[0] + dx1 + 1)):
                    px[x0 + x, y0 + y] = (0, 0, 0, 0)
        if r.get("despeckle"):
            kill = []
            for y in range(h):
                for x in range(w):
                    if px[x0 + x, y0 + y][3]:
                        n = sum(1 for ax, ay in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)) if 0 <= ax < w and 0 <= ay < h and px[x0 + ax, y0 + ay][3])
                        if n == 0:
                            kill.append((x, y))
            for x, y in kill:
                px[x0 + x, y0 + y] = (0, 0, 0, 0)
    im.save(png)
    return png, js


build_arcs.render = _render_and_strip


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("ids", nargs="+")
    ap.add_argument("--no-write", action="store_true")
    ap.add_argument("--godot", action="store_true")
    a = ap.parse_args()
    recipes = build_arcs.load_recipes()
    ids = list(recipes) if a.ids == ["all"] else a.ids
    bad = 0
    for gid in ids:
        if gid not in recipes:
            print(f"no recipe {gid}", file=sys.stderr)
            bad += 1
        elif not build_arcs.build(gid, recipes[gid], not a.no_write):
            bad += 1
    if a.godot and not a.no_write:
        build_arcs.run_godot_steps()
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
