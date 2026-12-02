"""Run 38 U: the ten new skill-tree icons. Raw PixelLab pixflux 32 px takes (assets/ui/r38/icons_raw/) are snapped to art/palette.json (master colours, no gold: gold means parry),
alpha 0/255, and written to assets/ui/r38/icons/<id>.png. One id, one picture; MAP says which raw take was kept.
    python tools/r38u/icons.py   (writes the icons + proofs/r38/u/icons_set.png)"""
import json, os, sys
from PIL import Image
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools", "r36"))
import k_icons
RAW = os.path.join(ROOT, "assets", "ui", "r38", "icons_raw")
OUT = os.path.join(ROOT, "assets", "ui", "r38", "icons")
MAP = {"ledge": "ledge_v1", "leap": "leap_v1", "reach": "reach_v1", "pull": "pull_v1", "drift": "drift_v2",
       "heart": "heart_v1", "ward": "ward_v1", "parry": "parry_v1", "well": "well_v1", "magnet": "magnet_v1"}

def main() -> int:
    os.makedirs(OUT, exist_ok=True)
    pal = k_icons.palette()
    S = Image.new("RGBA", (5 * 132, 2 * 132), (40, 36, 52, 255))
    for n, (i, raw) in enumerate(MAP.items()):
        im = k_icons.snap(Image.open(os.path.join(RAW, raw + ".png")), pal)
        im.save(os.path.join(OUT, i + ".png"))
        S.alpha_composite(im.resize((128, 128), Image.NEAREST), ((n % 5) * 132, (n // 5) * 132))
    os.makedirs(os.path.join(ROOT, "proofs", "r38", "u"), exist_ok=True)
    S.convert("RGB").save(os.path.join(ROOT, "proofs", "r38", "u", "icons_set.png"))
    print(len(MAP), "icons")
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
