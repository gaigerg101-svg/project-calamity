"""Run 63 A (A1, WORLD > R63 LIGHT): writes the "char" block (the place's light on the hero, R63CharLight) into data/light_<area>.json.

python tools/r63a/char_blocks.py  -> data/light_{home,forest,deep,snow,wasteland,cairnspire}.json gain / replace "char" (other keys untouched;
the three existing files keep their exact format: json.dumps(indent=1) round-trips them byte for byte).
The numbers are the lead-eyed version of the sheet tools/r63a/light_sheet.py makes; edit HERE and re-run, never by hand in the JSON.
Colours: art/palette.json names where one fits. No gold (ffc934 family): gold means parry only.
"""
from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]

NOTE = ("Run 63 A (A1, WORLD > R63 LIGHT): the place's light on the hero (game/world/lighting/r63_char_light.gd). ambient = his colour "
        "times this hue (brightest channel 1) ambient_k of the way; fill = LightRig.hero_fill (1 = full colour); key / key_k = the flat key "
        "tint; rim / rim_k = his 1 px rim (a lamp near him still turns it: PlaceLights); shade / shade2 = 1 px / 2 px core shadow away from "
        "the key; scenes = a scene file's own block (or a name in times); by_x = a block from a world x on (a streaming place). Written by "
        "tools/r63a/char_blocks.py")

CHAR: dict[str, dict] = {
    # the yard, an evening: warm lavender sky, lamp-warm rim
    "home": {"ambient": "ffc8d0", "ambient_k": 0.45, "fill": 1.0, "key": "ffb27a", "key_k": 0.12, "rim": "ffd0a0", "rim_k": 0.8,
             "shade": 0.22, "shade2": 0.10},
    # the Ichor Forest: a dark teal night lit by glowcaps
    # (the lead 02:05: the forest and the deep were too weak: the teal / cyan must be clear on his coat at 1x)
    "forest": {"ambient": "38f0e0", "ambient_k": 0.85, "fill": 0.94, "key": "2ed0be", "key_k": 0.24, "rim": "9af5dc", "rim_k": 1.0,
               "shade": 0.26, "shade2": 0.12},
    # the Deep: darker, bluer, the serpent's arena in it
    "deep": {"ambient": "38c8ff", "ambient_k": 0.90, "fill": 0.92, "key": "3aa8e0", "key_k": 0.24, "rim": "8ae8ff", "rim_k": 1.0,
             "shade": 0.28, "shade2": 0.14,
             "scenes": {"forest_boss.tscn": {"ambient": "b0d090", "ambient_k": 0.50, "rim": "c8e090", "key": "b8d070"}}},
    # the Snow by day: cold white light, a cold bright rim; Rimefang's den is a blue dark
    "snow": {"ambient": "c8dcff", "ambient_k": 0.55, "fill": 1.0, "key": "d8e8ff", "key_k": 0.16, "rim": "e8f0ff", "rim_k": 0.85,
             "shade": 0.20, "shade2": 0.10, "lift": 0.26,
             "scenes": {"arena49.tscn": {"ambient": "7898ff", "ambient_k": 0.65, "fill": 0.95, "key": "b5d0ff", "key_k": 0.14,
                                         "rim": "c8dcff", "rim_k": 0.9, "shade": 0.28, "shade2": 0.14, "lift": 0.24}}},
    # the Wasteland: an ochre day, a dusk past the railhead, a purple night with the burning sky behind (the Procession)
    "wasteland": {"ambient": "ffd0a0", "ambient_k": 0.50, "fill": 1.0, "key": "ffb070", "key_k": 0.14, "rim": "ffd0a0", "rim_k": 0.85,
                  "shade": 0.22, "shade2": 0.10,
                  "times": {"dusk": {"ambient": "ffa8a0", "ambient_k": 0.55, "fill": 0.96, "key": "ff9a6a", "key_k": 0.14, "rim": "ffb090",
                                     "rim_k": 0.85},
                            "night": {"ambient": "8070ff", "ambient_k": 0.65, "fill": 0.96, "key": "e8823a", "key_k": 0.08,
                                      "rim": "ffa878", "rim_k": 0.9, "shade": 0.30, "shade2": 0.16}},
                  "by_x": [{"from": 17000, "use": "dusk"}],
                  "scenes": {"wasteland_r57.tscn": "night", "wasteland_eye.tscn": "night"}},
    # Cairnspire: a violet hall lit by candles (crimson windows in phase 2 come from the room's own light)
    "cairnspire": {"ambient": "9888ff", "ambient_k": 0.60, "fill": 0.95, "key": "ffa070", "key_k": 0.12, "rim": "ffb890", "rim_k": 0.85,
                   "shade": 0.28, "shade2": 0.14,
                   # phase 2: the far wall's windows go crimson (r59_art_arena): a wine rim and a rose cast, never as bright as a danger mark
                   "times": {"crimson": {"ambient": "ff88b0", "ambient_k": 0.55, "key": "ff7090", "key_k": 0.16, "rim": "e05a7a", "rim_k": 0.8}},
                   "phase": {"group": "r59_boss", "at": {"2": "crimson"}},
                   # NOT RUN (r63next_a): the hall's painted candles (found as flame pixels in the stills, world px = screen + the camera's
                   # offset read from the hero's spot), 80 px above his chest: a longer reach than a lamp at his height
                   "scenes": {"cairnspire_r59.tscn": {"glows": [
                       {"x": 126, "y": 194, "colour": "ffb070", "reach": 96}, {"x": 484, "y": 190, "colour": "ffb070", "reach": 96},
                       {"x": 575, "y": 190, "colour": "ffb070", "reach": 96}, {"x": 676, "y": 193, "colour": "ffb070", "reach": 96},
                       {"x": 901, "y": 193, "colour": "ffb070", "reach": 96}, {"x": 931, "y": 192, "colour": "ffb070", "reach": 96}]}}},
}


def main() -> None:
    for area, block in CHAR.items():
        p = ROOT / f"data/light_{area}.json"
        if p.exists():
            s = p.read_text(encoding="utf-8")
            d = json.loads(s)
            assert json.dumps(d, indent=1) == s, f"{p} would change format"
        else:
            d = {"_note": "Run 63 A: this place has no place lights; only the hero's light (char)."}
        d["char"] = dict(block, _note=NOTE) if area == "home" else dict(block)
        with open(p, "w", encoding="utf-8", newline="\n") as f:
            f.write(json.dumps(d, indent=1))
        print("wrote", p)


if __name__ == "__main__":
    main()
