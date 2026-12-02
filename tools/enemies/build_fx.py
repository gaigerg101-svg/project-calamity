#!/usr/bin/env python3
"""build_fx: render the enemy effects of tools/enemies/fx_recipes.json with pixelfx (tools/arcs/build_arcs.render: the same exporter,
palette snap and ramp as every effect in the game), check alpha 0/255, and copy each sheet + json to assets/enemies/fx/<id>/ (lane B's
folder once picked; candidates stay in assets/wip/fx/<id>, which the game never reads). A render that fails is reported and skipped.
    python tools/enemies/build_fx.py [id ...]
"""
import json, shutil, sys
from pathlib import Path
from PIL import Image
ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
sys.path.insert(0, str(ROOT / "tools" / "arcs"))
import build_arcs  # noqa: E402

rec = {k: v for k, v in json.loads((ROOT / "tools/enemies/fx_recipes.json").read_text(encoding="utf-8")).items() if not k.startswith("_")}
ids = [a for a in sys.argv[1:] if not a.startswith("--")] or list(rec)
for gid in ids:
    try:
        png, js = build_arcs.render(gid, rec[gid])
    except Exception as ex:  # noqa: BLE001
        print("FAILED", gid, ex)
        continue
    im = Image.open(png).convert("RGBA")
    al = sorted(set(a for (_, _, _, a) in im.get_flattened_data()))
    if "--approve" in sys.argv:
        dst = ROOT / "assets/enemies/fx" / gid
        dst.mkdir(parents=True, exist_ok=True)
        shutil.copy2(png, dst / f"{gid}.png")
        shutil.copy2(js, dst / f"{gid}.json")
    print(gid, im.size, "alpha", al)
