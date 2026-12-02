"""Run 40 lane A: fit the trail's band layers to the place's width (art/arenas/snow/trail/layers_r38.json): scroll = (picture width - 640) / (place width - 640) so every
picture spans the place exactly; y keeps Run 37's screen rows at the middle of the climb (cam top -131: y = y37 + 131 * (f37 - f)); the sky starts 6 px up (the view's top at
cam top -560 never shows the air).  python tools/r40a/fit_bands.py [place width, default from data/snow/trail_r38.json]"""
import json
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
R37 = {"sky_warm": (0.0117, -4), "sky_cool": (0.0117, -4), "far": (0.125, -115), "mid": (0.3, -110), "near": (0.55, -150)}


def main() -> int:
    tw = int(sys.argv[1]) if len(sys.argv) > 1 else int(json.loads((ROOT / "data/snow/trail_r38.json").read_text())["room_w"])
    p = ROOT / "art/arenas/snow/trail/layers_r38.json"
    d = json.loads(p.read_text(encoding="utf-8"))
    for ly in d["layers"]:
        w = Image.open(ROOT / ly["path"].replace("res://", "")).size[0]
        f = round((w - 640) / (tw - 640), 6)
        f37, y37 = R37[ly["id"]]
        ly["scroll"] = f
        ly["y"] = -6 if ly["id"].startswith("sky") else int(round(y37 + 131 * (f37 - f)))
        print(ly["id"], w, f, ly["y"])
    p.write_text(json.dumps(d, indent=1), encoding="utf-8", newline="\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
