#!/usr/bin/env python3
"""Run 26 lane L (L3, the Loft's signature light): the bells lit from below by the lanterns.

For every bell of the Loft's props manifest (art/arenas/trials/loft/props.json, items whose piece is pl22_tbell_*, on the mid plate), its exact
silhouette (the piece as tools/r22/c_rooms.py snapped and placed it: same name, flip and crop) becomes a LIGHT texture: inside the silhouette
a few flat bands by height, brightest at the mouth and the lip (the light comes from the lanterns below), nothing outside it. The game hangs
one Light2D per bell on the mid plate at the bell's rect (it rides the bell's parallax), so the light lands on the bronze and never on the wall
behind it: no oval, no pool, no orb. Writes art/arenas/trials/loft/bell_light_<item id>.png (RGB = level, A = 255) + a provenance row.

    python tools/r26/l_bells.py [--room=loft|gallery] [--variant=lip]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r22"))
import c_rooms  # noqa: E402

# per room: the pieces exactly as c_rooms.py placed them (name -> the snapped, flipped, cropped image), where the light comes from, the
# texture's name. The Loft's bells are lit from BELOW (the lanterns); the Gallery's reading desks from ABOVE (the chandeliers).
ROOMS = {
    "loft": {"from": "faces_below", "name": "bell_light", "pieces": {
        "pl22_tbell_2": lambda: c_rooms.sn("pl22_tbell_2", gain=0.7, gamma=1.05, flip=True),
        "pl22_tbell_1": lambda: c_rooms.sn("pl22_tbell_1", gain=0.85, gamma=1.05),
        "pl22_tbell_0": lambda: c_rooms.sn("pl22_tbell_0", gain=0.7, gamma=1.05).crop((8, 11, 88, 116)),
    }},
    # the Build 1 critic: the Loft's lanterns "dead orange squares" once their halos went: their own housing and chain take a faint warm
    # light, brightest at the housing (the lantern is drawn by code on the play picture: its silhouette is that picture's opaque pixels)
    "loft_lanterns": {"room": "loft", "from": "below", "name": "lantern_light", "bands": [(0.12, 0.8), (0.3, 0.35), (1.0, 0.12)],
                      "pieces": {"lantern": "plate"}},
    "gallery": {"from": "faces", "name": "desk_light", "pieces": {
        "pl22_ldesk_0": lambda: c_rooms.sn("pl22_ldesk_0", gain=0.7, gamma=1.05),
        "pl22_ldesk_3": lambda: c_rooms.sn("pl22_ldesk_3", gain=0.7, gamma=1.05),
    }},
}
# bands inside the silhouette, from the lit edge (its lowest row for "below", its top row for "above") in (fraction of its height -> level)
BANDS = [(0.22, 1.0), (0.42, 0.55), (0.62, 0.25)]
FACES = [1.0, 1.0, 0.55, 0.55, 0.25]  # "faces": rows under an up-facing edge
FACES_BELOW = [1.0, 1.0, 0.7, 0.7, 0.45, 0.45, 0.25, 0.25, 0.12, 0.12]  # "faces_below": rows over a down-facing edge (a bell's lip and mouth)
# --variant=lip (the judge on the kept Loft: "reads a bit flat"): a narrow bright lip, then steeper steps up the waist
VARIANTS = {"lip": [(0.10, 1.0), (0.24, 0.6), (0.42, 0.3), (0.62, 0.12)]}


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    room = args.get("room", "loft")
    variant = args.get("variant", "")
    bands = VARIANTS.get(variant, BANDS)
    cfg = ROOMS[room]
    room = cfg.get("room", room)
    art = ROOT / "art" / "arenas" / "trials" / room
    if "bands" in cfg and not variant:
        bands = cfg["bands"]
    man = json.loads((art / "props.json").read_text(encoding="utf-8"))
    rows = []
    for it in man.get("items", []):
        mk = cfg["pieces"].get(str(it.get("piece", "")))
        if mk is None:
            continue
        x, y, w, h = (int(v) for v in it["rect"])
        if mk == "plate":  # drawn by code on its layer: the layer's own opaque pixels in the rect (the polished picture where there is one)
            lay = str(it.get("layer", "play"))
            src = art / f"{lay}_r26.png" if (art / f"{lay}_r26.png").exists() else art / f"{lay}.png"
            im = Image.open(src).convert("RGBA").crop((x, y, x + w, y + h))
        else:
            im = mk().convert("RGBA")
        if im.size != (w, h):
            im = c_rooms.bbox_crop(im)  # Manifest.hang records the piece's opaque bounds
        if im.size != (w, h):
            print(f"L BELLS {it['id']}: piece {im.size} != rect {(w, h)}: skipped")
            continue
        a = im.getchannel("A").load()
        ys = [yy for yy in range(h) for xx in range(w) if a[xx, yy] >= 128]
        top, bot = min(ys), max(ys)
        span = max(1, bot - top + 1)
        out = Image.new("RGBA", (w, h), (0, 0, 0, 255))
        px = out.load()
        lit = 0
        if cfg["from"] == "faces_below":
            # the judge on the kept bell light (both orders, every stop): "a pale, hard-edged translucent rectangle across the lower half
            # of every bell, the top edge of the lighter block showing against the bell body": bands by height cut a straight line across
            # the bronze. Light from the lanterns below lands on the faces that look DOWN: each opaque pixel by its height above the first
            # transparent pixel under it in its column (the lip, the mouth's rim), the first face from the bottom only; it follows the curve
            for xx in range(w):
                depth = -1
                for yy in range(h - 1, -1, -1):
                    if a[xx, yy] < 128:
                        if depth >= 0:
                            break
                        continue
                    depth += 1
                    lv = FACES_BELOW[depth] if depth < len(FACES_BELOW) else 0.0
                    if lv > 0.0:
                        g = round(lv * 255)
                        px[xx, yy] = (g, g, g, 255)
                        lit += 1
        if cfg["from"] == "faces":
            # the Build 1 critic ("a translucent pale hard-edged rectangle" on the desks): bands by height filled the desk's slab flat. Light
            # from above lands on the faces that look up: each opaque pixel by its depth under the nearest transparent pixel above it in its
            # column (the book's pages, the lectern's slope, the shelf's top), FACES levels; nothing deeper
            for xx in range(w):
                depth = -1
                for yy in range(h):
                    if a[xx, yy] < 128:
                        if depth >= 0:
                            break  # only the first face from the top in each column (an edge under the desk is in its own shadow)
                        continue
                    depth += 1
                    lv = FACES[depth] if depth < len(FACES) else 0.0
                    if lv > 0.0:
                        g = round(lv * 255)
                        px[xx, yy] = (g, g, g, 255)
                        lit += 1
        for yy in range(h if cfg["from"] not in ("faces", "faces_below") else 0):
            up = (bot - yy) / span if cfg["from"] == "below" else (yy - top) / span  # 0 at the lit edge
            lv = 0.0
            for lim, v in bands:
                if up <= lim:
                    lv = v
                    break
            if lv <= 0.0:
                continue
            for xx in range(w):
                if a[xx, yy] >= 128:
                    g = round(lv * 255)
                    px[xx, yy] = (g, g, g, 255)
                    lit += 1
        dst = art / (f"{cfg['name']}_{variant}_{it['id']}.png" if variant else f"{cfg['name']}_{it['id']}.png")
        out.save(dst)
        c_rooms.kit.record(dst, "tools/r26/l_bells.py", [f"derived: {it['piece']} silhouette (c_rooms.py {room}), bands from {cfg['from']}"])
        rows.append({"id": it["id"], "rect": [x, y, w, h], "lit_px": lit})
        print(f"L SILHOUETTE {room} {it['id']} rect {[x, y, w, h]} lit px {lit}")
    return 0 if rows else 1


if __name__ == "__main__":
    sys.exit(main())
