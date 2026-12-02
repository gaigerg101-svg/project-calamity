#!/usr/bin/env python3
"""Run 56 lane B: home's outside (WORLD > R56 BACKGROUNDS, data/world_r56/bands/home.json).

    python tools/r56b/home_bands.py [--sky=b38_homesky_0]

Writes art/arenas/home56/play_r56.png (tools/r56b/home_cut.py: the cottage with its flat sky and its window glass cut out),
art/arenas/home56/far_r56.png (the cool evening outside, palette-snapped, opaque, 688x384) and home.json: the space's play picture swapped for
the cut-out one, the outside drawn behind it at 1/4 (48 px of camera travel -> 12 px: the outside moves a little, the room does not).
The brief: warm light inside (the hearth) against a cool outside. Since 18:12 (the lead): the town's red dusk (the Mill Yard's far), so
the hour holds from home to the town to the yard; the cool evening (b38) broke it and is kept only as an APPROVE alternative.
"""
from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def main() -> int:
    opts = {k.lstrip("-"): v for k, _, v in (a.partition("=") for a in sys.argv[1:] if a.startswith("--"))}
    sky = opts.get("sky", "town")
    subprocess.run([sys.executable, str(ROOT / "tools/r56b/home_cut.py")], check=True)
    if sky == "town":  # the lead 18:12: the same red dusk behind the cottage, the town and the yard (the Mill Yard's far, no generation)
        import numpy as np
        from PIL import Image
        far = np.asarray(Image.open(ROOT / "art/arenas/training56/far.png").convert("RGBA"))
        xo, yo = 120, 60  # the face sits behind the roof's ridge (its top under y 60), the snowy ridge and the pink horizon at the sides
        c = np.zeros((yo + 360, 688, 4), np.uint8)
        c[yo:, :] = far[:, xo:xo + 688]
        c[:yo] = far[0, 50]  # the sky's top colour, flat (the far's own top rows are flat bands)
        Image.fromarray(c, "RGBA").save(ROOT / "art/arenas/home56/far_r56.png")
    else:
        subprocess.run([sys.executable, str(ROOT / "tools/r56b/tone.py"), "snap", str(ROOT / f"proofs/r56/b/raw/{sky}.png"),
                        str(ROOT / "art/arenas/home56/far_r56.png"), "--max=0.60"], check=True)
    entry = {"swap": {"play": "res://art/arenas/home56/play_r56.png"},
             "bands": [{"name": "outside", "png": "res://art/arenas/home56/far_r56.png", "rate": 0.25, "x": 0, "y": 0, "z": -24}]}
    data = {"_about": "Run 56 lane B: home's outside (R56Bands; WORLD > R56 BACKGROUNDS). Built by tools/r56b/home_bands.py; do not edit by hand.",
            "_rule": "the cottage's flat sky cut out; the town's red dusk (the Mill Yard's far) behind it at 1/4, the face hidden by the roof",
            "spaces": {"home31": entry, "home56": entry}}
    p = ROOT / "data/world_r56/bands/home.json"
    p.write_text(json.dumps(data, indent=1) + "\n", newline="\n")
    print(p)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
