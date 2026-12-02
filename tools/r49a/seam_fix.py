"""Run 49 lane A: repair a join of the den's painted wall with PixelLab inpaint (the shaft's method, tools/r46r/seam_fix.py): cut a crop of the joined, UN-graded picture
(art/wip/r49a/mid_raw.png, which already holds every earlier fix), have the model repaint a band across the join, paste the result back as a fix patch that grid.py lays over the
join before the grade.

  python tools/r49a/seam_fix.py crop <x> <y> <w> <h>            -> art/wip/r49a/crops/crop_<x>_<y>.png (w x h of mid_raw.png) + the mask rows to ask for
  python tools/r49a/seam_fix.py paste <x> <y> <downloaded.png> [mx my mw mh]  -> art/wip/r49a/panels/fix_<x>_<y>.png (the whole crop, or only the mask rectangle: a source with a hole comes back flattened on white)
  then: python tools/r49a/grid.py build
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
WIP = ROOT / "art" / "wip" / "r49a"


def main() -> int:
    cmd = sys.argv[1]
    x, y = int(sys.argv[2]), int(sys.argv[3])
    if cmd == "crop":
        w, h = int(sys.argv[4]), int(sys.argv[5])
        src = Image.open(WIP / "mid_raw.png").convert("RGBA")
        out = WIP / "crops"
        out.mkdir(parents=True, exist_ok=True)
        c = src.crop((x, y, x + w, y + h))
        c.save(out / f"crop_{x}_{y}.png")
        print(f"crop {w} x {h} at ({x}, {y}) -> {out / f'crop_{x}_{y}.png'}")
        return 0
    if cmd == "paste":
        im = Image.open(sys.argv[4]).convert("RGBA")
        if len(sys.argv) >= 9:  # only the MASK rectangle of the result is the patch (anything else may have been flattened onto white where the source had a hole)
            mx, my, mw, mh = (int(v) for v in sys.argv[5:9])
            patch = Image.new("RGBA", im.size, (0, 0, 0, 0))
            patch.paste(im.crop((mx, my, mx + mw, my + mh)), (mx, my))
            im = patch
        im.save(WIP / "panels" / f"fix_{x}_{y}.png")
        print(f"fix {im.size} at ({x}, {y})")
        return 0
    print(__doc__)
    return 1


if __name__ == "__main__":
    sys.exit(main())
