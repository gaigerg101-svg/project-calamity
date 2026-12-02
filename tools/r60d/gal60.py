"""Run 60 lane D: the three stone balconies cut from ONE in-context drawing (batch H5 seed 6332: a carved balcony on two columns, drawn with the
hall's slice as its context). The alcove wall it drew between the columns is cut away (the far band shows through: nothing opaque behind the
fighters but the columns); the columns are carried down to the floor (their base rows repeated); the slab's lit top edge (row 18) sits on the
gallery's walk line y 208. A = as drawn, centred on 440..620; B = 14 px taken out of the middle of the balustrade (160 wide, 1100..1260);
C = A mirrored on 1720..1900.  python tools/r60d/gal60.py -> tools/r60d/src/hall/gallery_<A|B|C>.png + .json"""
from __future__ import annotations

import json
from pathlib import Path

import numpy as np
from PIL import Image

SRC = Path(__file__).resolve().parent / "src/hall"
WALK_ROW = 18
FLOOR_Y, GALLERY_Y = 296, 208
COL_L, COL_R = (10, 21), (168, 184)


def base() -> np.ndarray:
    a = np.array(Image.open(SRC / "gal_6332.png").convert("RGBA"))
    a[..., 3] = np.where(a[..., 3] > 0, 255, 0)
    h = FLOOR_Y - GALLERY_Y + WALK_ROW + 1  # rows down to the floor
    out = np.zeros((h, a.shape[1], 4), np.uint8)
    out[:96] = a[:96]
    out[28:, COL_L[1]:COL_R[0]] = 0  # the alcove's back wall between the columns
    out[96:, :] = 0
    for x0, x1 in (COL_L, COL_R):  # the columns reach the floor: their shaft rows repeated, the base kept at the bottom
        shaft = out[70:80, x0:x1].copy()
        basep = out[86:96, x0:x1].copy()
        y = 86
        while y < h - 10:
            out[y:y + 10, x0:x1] = shaft[: min(10, h - 10 - y)]
            y += 10
        out[h - 10:h, x0:x1] = basep
    out[:, :COL_L[0]] = np.where(np.arange(h)[:, None, None] < 28, out[:, :COL_L[0]], 0)
    out[:, COL_R[1]:] = np.where(np.arange(h)[:, None, None] < 28, out[:, COL_R[1]:], 0)
    return out


def main() -> None:
    a = base()
    bb = Image.fromarray(a).getbbox()
    pieces = {"A": (a, 440, 620), "C": (a[:, ::-1].copy(), 1720, 1900)}
    mid = a.shape[1] // 2
    b = np.concatenate([a[:, :mid - 7], a[:, mid + 7:]], axis=1)
    pieces["B"] = (b, 1100, 1260)
    for gid, (img, x0, x1) in pieces.items():
        im = Image.fromarray(img)
        box = im.getbbox()
        cx = (box[0] + box[2]) / 2.0
        x = int(round((x0 + x1) / 2.0 - cx))
        im.save(SRC / f"gallery_{gid}.png")
        (SRC / f"gallery_{gid}.json").write_text(json.dumps({"x": x, "y": GALLERY_Y - WALK_ROW, "drawn_w": box[2] - box[0], "walk": [x0, x1]}))
        print(gid, "x", x, "drawn", box[2] - box[0], "walk", x1 - x0)


if __name__ == "__main__":
    main()
