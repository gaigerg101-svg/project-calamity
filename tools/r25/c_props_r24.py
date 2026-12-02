#!/usr/bin/env python3
"""Run 25 lane C: props_r24.json, the props manifest of the Run 24 pictures (<layer>_r24.png, shown with F2 WORLD > R25 ROOM PROPS OFF), in
the same format as props.json, so lane L's lights have anchors with ROOM LIGHTS ON + ROOM PROPS OFF. The placements are the Run 24 code's own
numbers (tools/r22/c_rooms.py at v3-r24-final), each piece re-measured from the kit at the same gain (rects are its opaque pixels).

    python tools/r25/c_props_r24.py         writes art/arenas/trials/<id>/props_r24.json for the six rooms
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r22"))
import c_rooms as cr  # noqa: E402
from c_props import Manifest, light_anchor  # noqa: E402


class _Null:
    """A canvas that only measures (the Run 24 pictures are already drawn and frozen)."""
    w = 99999
    h = 360

    def paste(self, *a, **k) -> None:
        pass


N = _Null()


def platforms(man: Manifest, r: dict, gain_of, flip_odd: bool = True) -> None:
    for i, (px_, py_, pw, kind) in enumerate(r["platforms"]):
        im, ox, oy = cr.platform_art(kind, px_, py_, pw, i, flip=((i % 2 == 1) if flip_odd else (i % 2 == 0)), gain=gain_of(kind))
        cr.man_platform(man, im, ox, oy, py_, kind)


def doors(man: Manifest, r: dict, exit_piece: str, exit_gain: float, entry_piece: str, entry_gain: float, entry_flip: bool, entry_x: int,
          exit_is_leaf: bool = False) -> None:
    fy = int(r["floor_y"])
    cr.man_door(man, N, cr.door_piece(exit_piece, exit_gain), exit_piece, int(r["exit_x"]) + 8, fy, True)
    cr.man_door(man, N, cr.door_piece(entry_piece, entry_gain, entry_flip), entry_piece + "_entry", entry_x, fy, False)


def window(man: Manifest, far: Image.Image, piece: str, x: int, y: int, w: int, h: int, warm: bool = False) -> None:
    la = light_anchor(far.crop((x, y, x + w, y + h)), x, y, warm=warm)
    if la:
        la["kind"] = "window"
    man.add(piece, "window", "window", "far", [x, y, w, h], {"kind": "wall", "y": y + h}, la, None, "structure")


def far_of(rid: str) -> Image.Image:
    return Image.open(cr.OUT / rid / "far_r24.png").convert("RGBA")


def yard() -> Manifest:
    r = cr.room_of("yard")
    fy = int(r["floor_y"])
    man = Manifest("yard", r)
    man.plates = {"far": 920, "mid": 1200}
    platforms(man, r, lambda k: 0.62 if k == "column" else 0.85)
    for name, cx, g in (("pl22_ywall_0", 150, 0.7), ("pl22_yfount_0", 690, 0.75), ("pl22_ywall_2", 1010, 0.7), ("pl22_ywall_3", 1180, 0.7)):
        man.stand(N, cr.sn(name, gain=g, gamma=1.05), name, cx, fy, "floor", "fountain" if "fount" in name else "ruin", sink=2)
    doors(man, r, "pl19_double_door_0", 0.8, "pl19_arch_bay_3", 0.7, False, 28)
    cr.man_shrine(man, int(r["shrine_x"]), fy)
    return man


def gallery() -> Manifest:
    r = cr.room_of("gallery")
    fy = int(r["floor_y"])
    man = Manifest("gallery", r)
    man.plates = {"far": 880, "mid": 1060}
    far = far_of("gallery")
    for k, kind in enumerate(["shelves", "window", "shelves", "shelves", "window"]):
        if kind == "window":
            window(man, far, "pl_lancet", 24 + k * 172 + 8, 256 - 204, 96, 200)
    for i, (x, ln) in enumerate(((246, 46), (548, 64), (846, 40))):  # the chandeliers on the mid plate (candles: light sources)
        ch = cr.bbox_crop(cr.sn(f"pl20_chand_{(i * 3 + 1) % 8}", gain=0.75, gamma=1.05))
        e = man.hang(N, ch, f"pl20_chand_{(i * 3 + 1) % 8}", x, ln, "chain", "lantern", layer="mid", light="candle")
        e["rule"] = "lantern"
    platforms(man, r, lambda k: 0.8)
    for name, cx in (("pl22_ldesk_0", 470), ("pl22_ldesk_3", 1010)):
        man.stand(N, cr.sn(name, gain=0.7, gamma=1.05), name, cx, fy, "floor", "desk", sink=2, light="candle")
    doors(man, r, "pl19_double_door_2", 0.8, "pl19_double_door_1", 0.7, True, 34)
    cr.man_shrine(man, int(r["shrine_x"]), fy)
    return man


def cistern() -> Manifest:
    r = cr.room_of("cistern")
    fy = int(r["floor_y"])
    man = Manifest("cistern", r)
    man.plates = {"far": 860, "mid": 1000}
    for k, x in enumerate((70, 316, 566)):  # the sky shafts through the vault's grates (far plate, slant 0.35 px per row, 34 wide, y 0..262)
        man.add("code:light_shaft", "window", "window", "far", [x, 0, 34 + int(0.35 * 262), 262], {"kind": "wall", "y": 262},
                {"kind": "shaft", "x": x + 17, "y": 0, "colour": cr.c("hollow_08" if k != 1 else "hollow_07") and "#%02x%02x%02x" % cr.c("hollow_08" if k != 1 else "hollow_07")[:3],
                 "box": [x, 0, 34, 8], "px": 0, "slant": 0.35, "length": 262}, None, "structure")
    platforms(man, r, lambda k: 0.9)
    doors(man, r, "pl19_double_door_3", 0.8, "pl19_arch_bay_0", 0.7, True, 28)
    cr.man_shrine(man, int(r["shrine_x"]), fy)
    return man


def loft() -> Manifest:
    r = cr.room_of("loft")
    fy = int(r["floor_y"])
    man = Manifest("loft", r)
    man.plates = {"far": 800, "mid": 1000}
    far = far_of("loft")
    for k, x in enumerate((38, 228, 418, 608)):
        lv = cr.bbox_crop(cr.sn(f"pl22_tlouvre_{(k * 3 + 1) % 4}", gain=0.7, gamma=1.05, flip=(k % 2 == 1)))
        window(man, far, f"pl22_tlouvre_{(k * 3 + 1) % 4}", x, 76 + (k % 2) * 14, lv.width, lv.height)
    for lx in (330, 700):  # the two lanterns on the MID plate in Run 24 (chains from the beam at y 56)
        man.add("lantern", "lantern", "lantern", "mid", [lx - 5, 56, 11, 105], {"kind": "beam", "y": 56},
                {"kind": "lantern", "x": lx, "y": 155, "colour": "#9b4f17", "box": [lx - 3, 152, 7, 7], "px": 0}, None, "light")
    order = [0, 2, 4, 1, 3, 0, 2, 3, 4]  # the deck strips' own lanterns (strips 0 and 2), lying on the floor in Run 24
    for slot, strip in enumerate(order):
        if strip in (0, 2):
            im = Image.open(cr.SRC / f"pl22_tfloor_{strip}.png").convert("RGBA")
            box = (84, 0, 104, 22)
            la = light_anchor(im.crop(box), slot * 128 + box[0], fy + box[1])
            if la:
                la["kind"] = "lantern"
            man.add(f"deck:lantern_{strip}", "deck_item", "deck_item", "play", [slot * 128 + box[0], fy, 20, 22], {"kind": "deck", "y": fy}, la, None, "light")
    platforms(man, r, lambda k: 0.85)
    doors(man, r, "pl19_door_leaf", 0.7, "pl19_door_leaf", 0.6, True, 40)
    return man


def chapel() -> Manifest:
    r = cr.room_of("chapel")
    fy = int(r["floor_y"])
    man = Manifest("chapel", r)
    man.plates = {"far": 960, "mid": 1180}
    far = far_of("chapel")
    for k, kind in enumerate(["lancet", "arcade", "warm", "arcade", "lancet", "arcade"]):
        if kind in ("lancet", "warm"):
            gw = 96 if kind == "lancet" else 112
            window(man, far, "pl_lancet" if kind == "lancet" else "pl_glass_c", 12 + k * 156 + 30, 256 - 226, gw, 220, warm=(kind == "warm"))
    cand = cr.sn("pl_candelabra", gain=0.62, gamma=1.05)
    statue = cr.sn("pl_statue", gain=0.5, gamma=1.1)
    for i, x in enumerate(range(150, 1180, 290)):  # the mid plate's stand / statue pairs (bottom row 321)
        if i % 2 == 0:
            man.stand(N, cand, "pl_candelabra", x, 322, "floor", "candle_stand", layer="mid", sink=0, light="candelabrum")
        else:
            man.stand(N, statue, "pl_statue", x, 322, "floor", "statue", layer="mid", sink=0)
    platforms(man, r, lambda k: 0.85)
    for name, cx, g in (("pl24_chpews_0", 330, 0.62), ("pl24_chpews_0", 610, 0.6), ("pl24_chpews_1", 900, 0.6), ("pl24_chaltar_0", 1290, 0.72)):
        man.stand(N, cr.sn(name, gain=g, gamma=1.05, flip=(cx == 610)), name, cx, fy, "floor", "altar" if "altar" in name else "pews", sink=2,
                  light="candle" if "altar" in name else None)
    doors(man, r, "pl19_double_door_1", 0.8, "pl19_arch_bay_3", 0.7, True, 28)
    return man


def processional() -> Manifest:
    r = cr.room_of("processional")
    fy = int(r["floor_y"])
    man = Manifest("processional", r)
    man.plates = {"far": 820, "mid": 1000}
    platforms(man, r, lambda k: 0.6, flip_odd=False)
    man.stand(N, cr.sn("pl22_yfount_0", gain=0.7, gamma=1.05), "pl22_yfount_0", 300, fy, "floor", "fountain", sink=2)
    man.stand(N, cr.sn("pl22_ywall_2", gain=0.66, gamma=1.05, flip=True), "pl22_ywall_2", 560, fy, "floor", "ruin", sink=2)
    for x in (140, 440):  # the walk roof's lanterns on the posts (play layer)
        lx = x + 6
        man.add("lantern", "lantern", "lantern", "play", [lx - 5, 150, 12, 21], {"kind": "beam", "y": 150},
                {"kind": "lantern", "x": lx, "y": 165, "colour": "#9b4f17", "box": [lx - 3, 162, 7, 7], "px": 0}, None, "light")
    gx = int(r["exit_x"]) + 8
    man.structure("pl19_portal", "door", "play", [gx - 128, fy - 198, 256, 198], {"kind": "floor", "y": fy},
                  {"kind": "door", "x": gx, "y": fy - 60, "colour": "#e8b070", "box": [gx - 30, fy - 120, 60, 120], "px": 0})
    x0 = gx - 128
    for lx, ly, box in cr.PORTAL_LAMPS:
        man.structure("pl19_portal:lamp", "lamp", "play", [x0 + box[0], fy - 198 + box[1], box[2], box[3]], {"kind": "wall", "y": fy},
                      {"kind": "lamp", "x": x0 + lx, "y": fy - 198 + ly, "colour": "#ca9166", "box": [x0 + box[0], fy - 198 + box[1], box[2], box[3]], "px": 0})
    cr.man_door(man, N, cr.door_piece("pl19_arch_bay_3", 0.7), "pl19_arch_bay_3_entry", 28, fy, False)
    if "shrine_x" in r:
        cr.man_shrine(man, int(r["shrine_x"]), fy)
    return man


def main() -> None:
    for fn in (yard, gallery, cistern, loft, chapel, processional):
        man = fn()
        p = cr.OUT / man.rid / "props_r24.json"
        man.write({"made_by": "tools/r25/c_props_r24.py (the Run 24 placements, for F2 WORLD > R25 ROOM PROPS OFF)", "pictures": "<layer>_r24.png"}, p.name)
        print(man.rid, len(man.items), "items,", sum(1 for e in man.items if "light" in e), "lights")


if __name__ == "__main__":
    main()
