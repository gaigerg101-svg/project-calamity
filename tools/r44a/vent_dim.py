"""Run 44 A (NEXT item 8): the Wasteland's vent steam one grey step DIMMER, below the tells at 1x. Every shipped steam strip (assets/fx/r43/vent_*) is recoloured one step
down its own cool-grey ramp (#b5b4d0 -> #8f8aa0, #8f8aa0 -> #767f9e, #767f9e -> #5e6a90; all art/palette.json) into assets/fx/r44/r44_<name>/ with the same frames and meta.
usage: python tools/r44a/vent_dim.py"""
import json, os
import numpy as np
from PIL import Image
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
STEP = {"#b5b4d0": "#8f8aa0", "#8f8aa0": "#767f9e", "#767f9e": "#5e6a90"}


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))


for nm in ("vent_tell", "vent_burst", "vent_loop", "vent_loop2", "vent_loop3", "vent_end"):
    src = os.path.join(ROOT, "assets", "fx", "r43", nm, nm)
    a = np.array(Image.open(src + ".png").convert("RGBA"))
    o = a.copy()
    seen = set()
    for f, t in STEP.items():
        m = (a[..., 3] > 0) & np.all(a[..., :3] == np.array(rgb(f), np.uint8), axis=-1)
        o[m, :3] = rgb(t)
        if m.any():
            seen.add(f)
    left = {"#%02x%02x%02x" % tuple(c) for c in a[a[..., 3] > 0][:, :3]} - set(STEP)
    k = "r44_" + nm
    od = os.path.join(ROOT, "assets", "fx", "r44", k)
    os.makedirs(od, exist_ok=True)
    Image.fromarray(o, "RGBA").save(os.path.join(od, k + ".png"))
    meta = json.load(open(src + ".json"))
    meta["kind"] = k
    json.dump(meta, open(os.path.join(od, k + ".json"), "w"), indent=1)
    print(k, "stepped", sorted(seen), "untouched colours", sorted(left))
