#!/usr/bin/env python3
"""Run 25 lane C (C1): the props manifest. tools/r22/c_rooms.py places every piece of set dressing through a Manifest, which pastes it and writes
down what it placed: art/arenas/trials/<id>/props.json. tools/r25/c_props_check.py reads it back and checks the placement rules below; lane L
anchors the room's lights on the manifest's `light` entries (never on a hand list).

Coordinates: a `layer` "play" item is in room pixels (the play picture is 1 : 1 with the floor). A "far" / "mid" item is in its PLATE's pixels;
the plate is an IntroBackdrop: on screen at camera left edge L, plate pixel p is at world x = p + L * (1 - (plate_w - 640) / (room_w - 640))
(the `plates` block of the manifest gives plate_w per layer). Rects are [x, y, w, h] of the drawing's opaque pixels.
"""
from __future__ import annotations

import json
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "art" / "arenas" / "trials"

# The written rule per piece kind (Dead Cells: "torches near an alcove or a door"). The manifest's header carries them; every item names one.
RULES = {
    "niche": "a statue niche stands on the floor against the wall, between the door and the first ledge (never under a ledge)",
    "statue": "a statue stands on its own plinth on the floor, in the open between two ledges, one per screen",
    "candle_stand": "a candle stand stands on the floor beside the altar or between two ledges, never under one (its flames are a light source)",
    "pews": "pews stand on the floor only, in the open nave between ledges: never under a ledge, never on one",
    "altar": "the altar stands on the floor before the way on, clear of every ledge (the room's last thing before the door)",
    "lantern": "a lantern hangs on a chain from the ceiling, over open floor, above the fighters' lane (a light source)",
    "bell": "a bell hangs from the headstock beam that crosses the whole loft (no bell floats)",
    "fallen_bell": "a cracked bell set down on the floor against a wall gap, under a lantern, clear of the beams",
    "deck_item": "a thing painted on the deck's top (sacks, a rope coil): one of each per room, never two alike on one screen",
    "banner": "a banner hangs from its own rail high on the wall (mid plate)",
    "window": "a window is part of the wall plate (far): its glass is a light source for shafts",
    "door": "a door stands on the floor at the room's end (structure: not counted as a prop)",
    "shrine": "the shrine's plinth stands on the floor before the door (structure: not counted as a prop)",
    "platform": "a ledge is the room's geometry, drawn on its collision (structure: not counted, may repeat)",
    "fountain": "a dry fountain stands on open ground, clear of every ledge",
    "ruin": "a broken wall stub stands on the floor against the garden wall, clear of every ledge",
    "desk": "a reading desk stands on the floor under no balcony, near a shelf bay",
    "reward_altar": "the reward altar stands on the floor before the way on (beside the shrine where there is one), clear of every ledge; the item floats over it",
    "lamp": "a wall lamp painted on a door's frame (the Hall's portal): part of the door, a light source",
    "chandelier": "a chandelier hangs on its chain from the vault (mid plate), over the nave, above every balcony's lane",
    "pier": "a nave pier stands on the floor line of its plate (architecture: structure, its rhythm may repeat)",
    "brazier": "a brazier stands on the floor by the gate, clear of every ledge",
    "rods": "a free beam hangs from the roof on two iron rods (structure: the beam's hanger, from the ceiling)",
}
COUNTED = ("prop", "light")  # what the density rule counts (structure: door, shrine, platform, window, bay are not props)


def lum(rgb: np.ndarray) -> np.ndarray:
    return (0.299 * rgb[..., 0] + 0.587 * rgb[..., 1] + 0.114 * rgb[..., 2]) / 255.0


# where a piece's light comes from, in its own (bbox-cropped) pixels: x0, y0, x1, y1 (negative = from the far edge). The palette snap keeps the
# flames dim, so the anchor is the warm pixels INSIDE this region, not the brightest pixels of the piece (a candle's wax is brighter than its flame)
LIGHT_REGION = {
    "pl_candelabra": (0, 0, 9999, 30),      # the seven flames over the branches
    "pl24_chaltar_0": (0, 0, 9999, 14),     # the two candles on the altar cloth
    "pl_niche": (0, -46, 9999, -8),         # the candles at the foot of the niche's statue
}


def light_anchor(im: Image.Image, ox: int, oy: int, warm: bool = True, piece: str = "") -> dict | None:
    """The light a piece gives: the centroid of its light pixels (warm flames, or the brightest glass for a window) in layer coordinates, their
    box and mean colour."""
    a = np.asarray(im.convert("RGBA")).astype(int)
    h, w = a.shape[:2]
    op = a[..., 3] > 0
    if piece in LIGHT_REGION:
        x0, y0, x1, y1 = LIGHT_REGION[piece]
        x0, x1 = (x0 % w if x0 < 0 else min(x0, w)), (x1 % w if x1 < 0 else min(x1, w))
        y0, y1 = (y0 % h if y0 < 0 else min(y0, h)), (y1 % h if y1 < 0 else min(y1, h))
        reg = np.zeros_like(op)
        reg[y0:y1, x0:x1] = True
        op &= reg
    if not op.any():
        return None
    L = lum(a[..., :3])
    m = op
    if warm:
        wm = op & (a[..., 0] - a[..., 2] > 30) & (a[..., 0] >= a[..., 1])
        if wm.sum() >= 2:
            m = wm
    thr = float(np.percentile(L[m], 70 if warm else 95))
    m = m & (L >= thr)
    ys, xs = np.nonzero(m)
    if len(xs) == 0:
        return None
    col = a[m][:, :3].mean(0)
    return {"x": int(round(xs.mean())) + ox, "y": int(round(ys.mean())) + oy, "colour": "#%02x%02x%02x" % tuple(int(v) for v in col),
            "box": [int(xs.min()) + ox, int(ys.min()) + oy, int(xs.max() - xs.min() + 1), int(ys.max() - ys.min() + 1)], "px": int(m.sum())}


class Manifest:
    def __init__(self, rid: str, room: dict) -> None:
        self.rid = rid
        self.room = room
        self.items: list[dict] = []
        self.plates: dict[str, int] = {}
        self._n: dict[str, int] = {}

    def _id(self, kind: str) -> str:
        self._n[kind] = self._n.get(kind, 0) + 1
        return f"{kind}_{self._n[kind]}"

    def add(self, piece: str, kind: str, rule: str, layer: str, rect: list[int], surface: dict, light: dict | None = None, on: str | None = None,
            cls: str = "prop", note: str = "") -> dict:
        assert rule in RULES, rule
        e = {"id": self._id(rule), "piece": piece, "class": cls, "rule": rule, "layer": layer, "rect": [int(v) for v in rect], "surface": surface}
        if light:
            light["at"] = [int(light["x"]), int(light["y"])]  # lane L's key (same layer px as rect)
            e["light"] = light
        if on:
            e["on"] = on
        if note:
            e["note"] = note
        self.items.append(e)
        return e

    def stand(self, cv, im: Image.Image, piece: str, cx: int, surface_y: int, surface: str, rule: str, layer: str = "play", sink: int = 1,
              light: str | None = None, on: str | None = None, cls: str = "prop") -> dict:
        """Paste a piece standing on a surface (its lowest opaque row `sink` rows into it: a contact, never a gap), centred on cx."""
        bb = im.getchannel("A").getbbox()
        im = im.crop(bb)
        x, y = cx - im.width // 2, surface_y - im.height + sink
        cv.paste(im, x, y)
        la = light_anchor(im, x, y, warm=(light != "window"), piece=piece) if light else None
        if la:
            la["kind"] = light
        return self.add(piece, rule, rule, layer, [x, y, im.width, im.height], {"kind": surface, "y": surface_y}, la, on, "light" if light else cls)

    def hang(self, cv, im: Image.Image, piece: str, cx: int, top_y: int, hanger: str, rule: str, layer: str = "play", light: str | None = None) -> dict:
        """Paste a piece hanging from a hanger (a chain from the ceiling, a beam): its top opaque row on top_y."""
        bb = im.getchannel("A").getbbox()
        im = im.crop(bb)
        x = cx - im.width // 2
        cv.paste(im, x, top_y)
        la = light_anchor(im, x, top_y, piece=piece) if light else None
        if la:
            la["kind"] = light
        return self.add(piece, rule, rule, layer, [x, top_y, im.width, im.height], {"kind": hanger, "y": top_y}, la, None, "light" if light else "prop")

    def structure(self, piece: str, rule: str, layer: str, rect: list[int], surface: dict, light: dict | None = None) -> dict:
        return self.add(piece, rule, rule, layer, rect, surface, light, None, "structure")

    def write(self, extra: dict | None = None, fname: str = "props.json") -> Path:
        r = self.room
        used = sorted({e["rule"] for e in self.items})
        doc = {
            "room": self.rid,
            "made_by": f"tools/r22/c_rooms.py {self.rid} (Run 25 lane C1)",
            "room_w": int(r["width"]), "floor_y": int(r["floor_y"]),
            "plates": self.plates,
            "parallax": "plate pixel p is on screen at world x = p + L * (1 - (plate_w - 640) / (room_w - 640)), L = the camera's left edge",
            "rules": {k: RULES[k] for k in used},
            "checks": "tools/r25/c_props_check.py: grounded (<= 1 px gap), no undeclared overlap, one piece never twice within 320 px, <= 6 props "
                      "on any screen, nothing in the fighters' lane (the floor to 96 px above it) brighter than the calm band allows",
            "items": self.items,
        }
        if extra:
            doc.update(extra)
        p = OUT / self.rid / fname
        p.write_text(json.dumps(doc, indent=1), encoding="utf-8")
        return p
