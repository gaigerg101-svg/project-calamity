"""Run 15 lane D: the Ichor Thrall's sheet = the Hollow Acolyte's drawings (same cells and clips), re-dyed: the khaki hood and the brown
robe go to the wine ramp (desire_wine + palette darks), so it reads as a different body under Desire's sway, not the acolyte.
Run from the repo root: python tools/r15d/make_thrall.py"""
import json, shutil
from PIL import Image

MAP = {"#3b221f": "#2e2742", "#6b4230": "#4e1030", "#9c6a42": "#5a1e2e", "#b08d57": "#7a3f48", "#d9cbb0": "#b8a58a",
       "#b8a58a": "#766c98", "#bf5700": "#9a1d3c"}
def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))
M = {rgb(k): rgb(v) for k, v in MAP.items()}
im = Image.open("assets/enemies/hollow_acolyte/hollow_acolyte.png").convert("RGBA")
px = im.load()
for y in range(im.height):
    for x in range(im.width):
        p = px[x, y]
        if p[3] and p[:3] in M:
            px[x, y] = M[p[:3]] + (255,)
im.save("assets/enemies/ichor_thrall/ichor_thrall.png")
meta = json.load(open("assets/enemies/hollow_acolyte/hollow_acolyte.json"))
meta["id"] = "ichor_thrall"
json.dump(meta, open("assets/enemies/ichor_thrall/ichor_thrall.json", "w"), indent=1)
print("ok", im.size)
