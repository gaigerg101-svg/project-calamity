"""Run 57 lane D: the game's body ATLASES. The rig bakes one 240 x 176 cell per drawing (tools/r57d/src/sheets/body_*.png: 2,640 x 3,168 each, four
of them = 134 MB of RGBA mostly empty, 109 ms of the arena's load frame); this packs every drawing cropped to its opaque box into a shelf atlas
(assets/bosses/wasteland/r57/body_*.png) and writes data "packed": {sheet: {"<row>_<col>": [x, y, w, h, ox, oy]}} (ox, oy = the crop's place in
its cell). The rig player reads the rect and places the sprite at -origin + (ox, oy) (mirrored about the origin for flip_h): the same pixels, no
scale. Run after rig57.py --export and death57.py.
python tools/r57d/pack57.py"""
import json
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
FULL = ROOT / "tools/r57d/src/sheets"
A = ROOT / "assets/bosses/wasteland/r57"
DATA = ROOT / "data/bosses/r57_boss_rig.json"
WIDTH = 2048
NAMES = ["body_front", "body_back", "body_front_bare", "body_back_bare", "body_front_worn"]


def main() -> None:
    d = json.loads(DATA.read_text(encoding="utf-8"))
    cw, ch = d["cell"]
    packed = {}
    for name in NAMES:
        p = FULL / f"{name}.png"
        if not p.exists():
            continue
        sheet = np.array(Image.open(p).convert("RGBA"))
        rows, cols = sheet.shape[0] // ch, sheet.shape[1] // cw
        items = []
        for r in range(rows):
            for c in range(cols):
                cell = sheet[r * ch:(r + 1) * ch, c * cw:(c + 1) * cw]
                ys, xs = np.nonzero(cell[..., 3] > 0)
                if len(xs) == 0:
                    continue
                x0, y0, x1, y1 = xs.min(), ys.min(), xs.max() + 1, ys.max() + 1
                items.append((f"{r}_{c}", cell[y0:y1, x0:x1], int(x0), int(y0)))
        items.sort(key=lambda it: -it[1].shape[0])
        x = y = shelf = 0
        rects = {}
        placed = []
        for key, img, ox, oy in items:
            h, w = img.shape[:2]
            if x + w > WIDTH:
                x, y, shelf = 0, y + shelf + 1, 0
            placed.append((x, y, img))
            rects[key] = [x, y, w, h, ox, oy]
            x += w + 1
            shelf = max(shelf, h)
        H = y + shelf
        atlas = np.zeros((H, WIDTH, 4), np.uint8)
        for x, y, img in placed:
            atlas[y:y + img.shape[0], x:x + img.shape[1]] = img
        Image.fromarray(atlas).save(A / f"{name}.png")
        packed[name] = rects
        print(f"{name}: {len(rects)} drawings -> {WIDTH} x {H} ({WIDTH * H * 4 / 1e6:.1f} MB, was {sheet.shape[1] * sheet.shape[0] * 4 / 1e6:.1f})")
    d["packed"] = packed
    DATA.write_text(json.dumps(d, indent=1), encoding="utf-8", newline="\n")


if __name__ == "__main__":
    main()
