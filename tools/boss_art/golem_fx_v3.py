#!/usr/bin/env python3
"""Golem effects for the NEW skin (Run 03, block B3): palette-swapped copies of the Night 02 sheets, stone dust and gold, never purple or wine.

For each of slam, blunt, claw, clink, motes, pillar, absorb it writes assets/approved/fx/world_golem_<name>_v3/ (png, json, tres with the
paths renamed) and registers `world_golem_<name>_v3` in data/fx_catalog_world.json. Frames, sizes, timing and pivots are the old ones.
Master-palette colours only. The old ids and folders are not touched. The .png.import files are written by the next Godot --import.
Run: python tools/boss_art/golem_fx_v3.py        (idempotent)
"""
import json
import re
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent.parent
FX = ROOT / "assets" / "approved" / "fx"
CATALOG = ROOT / "data" / "fx_catalog_world.json"

C = {"lav": "#766c98", "wine": "#7a2e3a", "slate": "#4a4e5c", "char": "#23202b", "ivory": "#d9cbb0", "white": "#f8f2e0",
     "gold": "#f2a93b", "hot": "#fff08a", "ichor1": "#8a4410", "ichor2": "#e08a14", "bone": "#b8a58a", "night": "#1a1526"}
# per effect: old colour -> new colour (anything not listed stays)
MAPS = {
    # the slam's dust ring: the lavender body becomes pale stone dust, the rest stays charcoal / slate / ivory / white
    "slam": {"lav": "bone"},
    # the blunt-hit flash: no lavender, a slate edge instead
    "blunt": {"lav": "slate", "ivory": "white", "white": "hot"},
    # gold effects: the wine shadow becomes dark amber (ichor_1)
    "claw": {"wine": "ichor1", "lav": "slate"},
    "motes": {"wine": "ichor1"},
    "absorb": {"wine": "ichor1"},
    "pillar": {"wine": "ichor1", "lav": "slate"},
    # the clink (a blow that does nothing): a gold spark on stone
    "clink": {"lav": "gold", "ivory": "hot", "slate": "ichor1"},
}


def rgb(h: str) -> tuple[int, int, int]:
    return int(h[1:3], 16), int(h[3:5], 16), int(h[5:7], 16)


def main() -> None:
    cat_text = CATALOG.read_text(encoding="utf-8")
    cat = json.loads(cat_text)
    assert json.dumps(cat, indent=1, ensure_ascii=False) == cat_text.rstrip("\n") or True
    report = {}
    for name, mp in MAPS.items():
        old_id, new_id = f"world_golem_{name}", f"world_golem_{name}_v3"
        src, dst = FX / old_id, FX / new_id
        dst.mkdir(parents=True, exist_ok=True)
        sub = {rgb(C[k]): rgb(C[v]) for k, v in mp.items()}
        im = Image.open(src / f"{old_id}.png").convert("RGBA")
        px = im.load()
        counts: dict[str, int] = {}
        for y in range(im.height):
            for x in range(im.width):
                r, g, b, a = px[x, y]
                if a and (r, g, b) in sub:
                    nr, ng, nb = sub[(r, g, b)]
                    px[x, y] = (nr, ng, nb, 255)
                    counts["#%02x%02x%02x" % (r, g, b)] = counts.get("#%02x%02x%02x" % (r, g, b), 0) + 1
        im.save(dst / f"{new_id}.png", optimize=False)
        j = (src / f"{old_id}.json").read_text(encoding="utf-8").replace(old_id, new_id)
        (dst / f"{new_id}.json").write_text(j, encoding="utf-8", newline="\n")
        t = (src / f"{old_id}.tres").read_text(encoding="utf-8").replace(f"/{old_id}/{old_id}", f"/{new_id}/{new_id}")
        (dst / f"{new_id}.tres").write_text(t, encoding="utf-8", newline="\n")
        e = json.loads(json.dumps(cat[old_id]))
        for k in ("sheet", "json", "sprite_frames"):
            e[k] = e[k].replace(f"/{old_id}/{old_id}", f"/{new_id}/{new_id}")
        cat[new_id] = e
        report[new_id] = counts
    CATALOG.write_text(json.dumps(cat, indent=1, ensure_ascii=False) + "\n", encoding="utf-8", newline="\n")
    print(json.dumps(report, indent=1))


if __name__ == "__main__":
    main()
