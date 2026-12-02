"""Run 30 F item 1 (GG notes 14, 16; the lead's contrast check): the Forest's blacks lifted. One grade for every Forest picture (the far and
mid paintings, the brush, the front trunks, the play strips): a pixel's luma L below LIFT_T is lifted by FLOOR * (1 - L / LIFT_T) in the painting's own
hollow teal (black -> FLOOR, LIFT_T unchanged), then the whole picture's contrast is eased round its mid (k = SQUEEZE). Hue kept: the lift
adds the same cool dark to r, g, b. Alpha untouched. Run 29's art stays as the OFF side (F2 WORLD > R30 FOREST CLEAN).
  python tools/r30/f_grade.py sim <frames dir>     the grade applied to captured frames, scored by tools/r30/checks30.py's stats
  python tools/r30/f_grade.py bake                 writes <layer>_r30.png for the resident layers
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r30"))
import checks30 as C  # noqa: E402

A = ROOT / "art" / "arenas" / "forest"
LIFT_T = 64.0  ## below this luma a pixel is lifted, most at black
FLOOR = 30.0  ## black lands here (the 2D buffer is linear 8-bit and the final grade inks the shadows: 30 in shows as ~21, over the 14 line)
COOL = np.array((0.80, 1.06, 1.16))  ## the lift's hue per channel (luma 1.0): the hollow teal, so the lifted darks stay the painting's own
SQUEEZE = 0.92
MID = 64.0
LAYERS = ["p0", "gwf", "l3", "l5"]  ## not fg: the front trunks stay dark silhouettes (lifted, they read as flat slate columns)


BAND = (230, 320)  ## world y: the fighters' band, lifted only BAND_K (the hero's dark coat needs dark behind it: the value-separation check)
BAND_K = 0.3
BAND_RAMP = 40


def row_weight(h: int, y0: int = -360) -> np.ndarray:
    """Per row of a picture whose row 0 is world y y0: 1 outside the fighters' band, BAND_K inside, ramped over BAND_RAMP px."""
    y = np.arange(h, dtype=np.float32) + y0
    d = np.maximum(BAND[0] - y, y - BAND[1])  # < 0 inside the band
    return BAND_K + (1.0 - BAND_K) * np.clip(d / BAND_RAMP, 0.0, 1.0)


def grade(rgb: np.ndarray, rows: np.ndarray | None = None) -> np.ndarray:
    c = rgb.astype(np.float32)
    L = 0.299 * c[..., 0] + 0.587 * c[..., 1] + 0.114 * c[..., 2]
    t = np.clip(1.0 - L / LIFT_T, 0.0, 1.0)
    if rows is not None:
        t = t * rows.reshape((-1,) + (1,) * (t.ndim - 1))
    c = c + COOL * (FLOOR * t)[..., None]  # [0, T] -> [FLOOR, T] in luma, linear: the order of every dark kept
    c = MID + (c - MID) * SQUEEZE
    return np.clip(np.round(c), 0, 255).astype(np.uint8)


def lin8(rgb: np.ndarray) -> np.ndarray:
    """The game's 2D buffer is linear 8-bit (HDR 2D for the true glow): an sRGB value is stored as round(255 * (v/255)^2.2), so the darks
    snap to sRGB 0 / 13 / 22 / 28 / 33... (a lifted 18 shows as 13). The sim passes every graded pixel through that."""
    lin = np.round(255.0 * (rgb.astype(np.float32) / 255.0) ** 2.2)
    return np.clip(np.round(255.0 * (lin / 255.0) ** (1 / 2.2)), 0, 255).astype(np.uint8)


def sim(d: str) -> None:
    bm = C.bible_max()
    worst = {k: 0.0 for k in C.KEYS}
    fails = 0
    files = sorted(Path(d).glob("f_*.png"))
    for p in files:
        a = np.array(Image.open(p).convert("RGB"))
        s = C.stats(Image.fromarray(lin8(grade(a))))
        for k in C.KEYS:
            worst[k] = max(worst[k], s[k])
        fails += any(s[k] > bm[k] * C.SLACK for k in C.KEYS)
    print("sim:", {k: round(v, 3) for k, v in worst.items()}, "limits", {k: round(bm[k] * C.SLACK, 3) for k in C.KEYS}, f"{fails}/{len(files)} fail")


def bake() -> None:
    for n in LAYERS:
        a = np.array(Image.open(A / f"{n}.png").convert("RGBA"))
        a[..., :3] = grade(a[..., :3], row_weight(a.shape[0]))
        Image.fromarray(a, "RGBA").save(A / f"{n}_r30.png")
    vb = np.array(Image.open(A / "join29_vb.png").convert("RGBA"))  # the climb out's dusk band (its black trunks: the dark share there)
    vb[..., :3] = grade(vb[..., :3], row_weight(vb.shape[0]))
    Image.fromarray(vb, "RGBA").save(A / "join29_vb_r30.png")
    fg = np.array(Image.open(A / "fg.png").convert("RGBA"))  # the front layer: NOT graded (its trunks stay dark), its foot's grass blades
    trunk = fg[560:684, :, 3].max(axis=0) > 0                   # cut (at scroll 1.5 they read as black glyphs under the floor: the lead)
    fg[684:, ~trunk, 3] = 0
    from scipy.ndimage import label  # the B1 critic: "near-black foreground trunks cut across the hero and his speech line"; thinned and
    lb, n = label(fg[..., 3] > 0)       # lifted they read as flat navy columns: every front piece reaching the fighters' band goes
    for k in range(1, n + 1):
        ys = np.nonzero(lb == k)[0]
        if ys.size and ys.max() > 360 + 150:  # reaches below world y 150 (into the fight band): a trunk, out
            fg[lb == k, 3] = 0
    fg[fg[..., 3] == 0, :3] = 0
    Image.fromarray(fg, "RGBA").save(A / "fg_r30.png")
    print("F GRADE baked:", LAYERS, "(the play strips are graded by tools/r30/f_forest_clean.py as it writes them: never twice)")


if __name__ == "__main__":
    sim(sys.argv[2]) if sys.argv[1] == "sim" else bake()
