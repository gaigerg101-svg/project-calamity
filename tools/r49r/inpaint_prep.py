"""Run 49 R: prepare the ONE PixelLab inpaint call that paints the body plate where limbs covered it.
input = the approved drawing with transparent pixels inside the fill polygons flattened to fur grey; mask = the fill polygons (white = regenerate).
tools/r49r/inpaint_post.py takes the result (only pixels inside the mask), snaps it to the drawing's own 21 colours and redraws the outline."""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
W, H = 256, 176


def main() -> None:
    out = ROOT / "work49r"
    fills = json.loads((ROOT / "tools/r49r/fills49.json").read_text(encoding="utf-8"))["fills"]
    src = np.array(Image.open(ROOT / "assets/bosses/rimefang_r46/idle.png").convert("RGBA").crop((0, 0, W, H)))
    mask = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(mask)
    only = [a[7:] for a in sys.argv[1:] if a.startswith("--only=")]
    tag = next((a[6:] for a in sys.argv[1:] if a.startswith("--tag=")), "r1")
    for f in fills:
        if f.get("inpaint", True) and (not only or f["name"] in only):
            d.polygon([tuple(p) for p in f["poly"]], fill=255)
    m = np.array(mask) > 0
    img = src.copy()
    flat = m & (src[..., 3] == 0)
    img[flat] = (118, 127, 158, 255)
    # opaque everywhere: the model must not keep the empty background inside the mask
    Image.fromarray(img).save(out / f"inp_{tag}_in.png")
    mask.save(out / f"inp_{tag}_mask.png")
    print(int(m.sum()), "mask px;", int(flat.sum()), "flattened")


if __name__ == "__main__":
    main()
