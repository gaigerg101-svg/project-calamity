"""Run 41 lane A: the ridge's bands for the 10560 px R38 layout (the exam yard appended, rooms/snow/_build/build_snow.py exam_yard_r41). A band must be 640 + (room_w - 640) * scroll wide
(far 1882, mid 3618, near 6098). Built from tools/r40b/ridge_bands_r40.py's *_r40.png (never the Run 37 / Run 40 files, which stay for the OFF side):
  far (0.125)  120 px are INSERTED at band x 1000, just before the mountain's massif and mouth: they sit 960 world px further on, so the mouth is ahead of him at the yard's far end (not behind him);
  mid (0.30)   288 px appended from far back in the band;   near (0.55)  528 px appended from far back.
Each seam is a 32 px Bayer dissolve of the two pictures (WORLD_RULES R5), never mirrored.
  python tools/r41a/ridge_bands_r41.py -> art/arenas/snow/ridge/{far,mid,near}_r41.png + layers_r41.json
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
D = ROOT / "art" / "arenas" / "snow" / "ridge"
ROOM_W = 10560
BAY = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], dtype=np.float32) / 16.0
FADE = 32


def dissolve(old: np.ndarray, new: np.ndarray, x0: int) -> np.ndarray:
    """A Bayer dissolve from `old` to `new` across their FADE columns (one threshold per pixel)."""
    h = old.shape[0]
    ys, xs = np.mgrid[0:h, 0:old.shape[1]]
    k = (xs + 0.5) / old.shape[1]
    take = BAY[ys % 4, (xs + x0) % 4] < k
    return np.where(take[..., None], new, old)


def insert(a: np.ndarray, at: int, add: int, src0: int) -> np.ndarray:
    h, w = a.shape[:2]
    out = np.zeros((h, w + add, 4), dtype=np.uint8)
    out[:, :at] = a[:, :at]
    block = a[:, src0:src0 + add + 2 * FADE]
    assert block.shape[1] == add + 2 * FADE
    out[:, at:at + add] = block[:, FADE:FADE + add]
    out[:, at:at + add + 0] = out[:, at:at + add]
    out[:, at + add:] = a[:, at:]
    # seam 1 (old | block): the last FADE columns before `at` dissolve into the block's own first columns
    s1 = dissolve(a[:, at - FADE:at], block[:, 0:FADE], at - FADE)
    out[:, at - FADE:at] = s1
    # seam 2 (block | old): the first FADE columns after the block dissolve from the block's own last columns into the old picture
    s2 = dissolve(block[:, FADE + add:FADE + add + FADE], a[:, at:at + FADE], at + add)
    out[:, at + add:at + add + FADE] = s2
    return out


def append(a: np.ndarray, need: int, src0: int) -> np.ndarray:
    h, w = a.shape[:2]
    add = need - w
    src = a[:, src0:src0 + add + FADE]
    assert src.shape[1] == add + FADE, (src.shape, add)
    out = np.zeros((h, need, 4), dtype=np.uint8)
    out[:, :w] = a
    out[:, w - FADE:w] = dissolve(a[:, w - FADE:w], src[:, :FADE], w - FADE)
    out[:, w:] = src[:, FADE:FADE + add]
    return out


def main() -> int:
    lj = json.loads((D / "layers_r40.json").read_text(encoding="utf-8"))
    for L in lj["layers"]:
        nm = L["id"]
        if nm not in ("far", "mid", "near"):
            continue
        src = D / f"{nm}_r40.png"
        a = np.array(Image.open(src).convert("RGBA"))
        need = int(np.ceil(640 + (ROOM_W - 640) * float(L["scroll"]))) + 2
        if nm == "far":
            out = insert(a, 1000, need - a.shape[1], 430)
        elif nm == "mid":
            out = append(a, need, 1700)
        else:
            out = append(a, need, 2500)
        out[..., 3] = np.where(out[..., 3] > 127, 255, 0).astype(np.uint8)
        fn = f"{nm}_r41.png"
        Image.fromarray(out).save(D / fn, optimize=True)
        L["path"] = f"res://art/arenas/snow/ridge/{fn}"
        print(nm, a.shape[1], "->", out.shape[1], "need", need)
    lj["_about"] = "Run 41 A: the ridge bands for the 10560 px layout (tools/r41a/ridge_bands_r41.py); the sky bands as they were."
    (D / "layers_r41.json").write_text(json.dumps(lj, indent=1) + "\n", encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())
