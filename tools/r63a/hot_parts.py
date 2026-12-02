"""Run 63 A (A2, GG: the Iron Procession's attacks "a little ugly looking"; the lead: "the ram's flat slab"): the ram's blade and the front
plate keep their DRAWN iron in the tell and the parry end. Today's red / gold columns of assets/bosses/wasteland/r57/blade.png and plate.png
are the whole part refilled flat magenta / flat gold (the slab). Here each is made again from the iron ('off') drawing of the same row:
  RED  (the tell / the live charge): the iron kept, warmed a step; its cutting edge (the part's bottom and front rim) white-hot to crimson,
       the dark seams between its plates glowing crimson, the heat fading up the part in three flat steps (ordered dither between them).
  GOLD (the end: the parry window, gold by the locked row): the same with the ichor ramp.
Rigid drawn parts, the rig unchanged (same cells, pivots, rows: H's data and code read them by the same layout); alpha 0/255; palette colours.

python tools/r63a/hot_parts.py  ->  assets/bosses/wasteland/r57/blade_r63.png, plate_r63.png  (H switches the two sheet paths behind
                                     BOSSES > R63 WAR + HALL BOSS); proofs/r63/a/hot_parts_3x.png (row 0: today off | red | gold, then the new red | gold)
"""
from __future__ import annotations

from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "assets/bosses/wasteland/r57"
PARTS = {"blade": (48, 96), "plate": (64, 64)}
INK = np.array([11, 9, 18])
RAMPS = {
    "red": [np.array(c) for c in ([78, 16, 48], [154, 29, 60], [224, 49, 74], [255, 122, 102], [255, 220, 200])],
    "gold": [np.array(c) for c in ([138, 68, 16], [224, 138, 20], [255, 201, 52], [255, 240, 138], [255, 252, 230])],
}
BAYER4 = np.array([0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]).reshape(4, 4) / 16.0


def lum(a: np.ndarray) -> np.ndarray:
    return a[..., 0] * 0.2126 + a[..., 1] * 0.7152 + a[..., 2] * 0.0722


def heat(cell: np.ndarray, kind: str) -> np.ndarray:
    """cell: RGBA uint8 (the iron drawing). Returns the hot version, same alpha."""
    out = cell.copy()
    a = cell[..., 3] >= 128
    if not a.any():
        return out
    h, w = a.shape
    rgb = cell[..., :3].astype(float)
    L = lum(rgb)
    ramp = RAMPS[kind]
    ys, xs = np.nonzero(a)
    # distance from the part's bottom edge, per column (the cutting edge is the lowest opaque pixel of each column)
    bottom = np.full(w, -1)
    for x in range(w):
        col = np.nonzero(a[:, x])[0]
        if len(col):
            bottom[x] = col.max()
    top = ys.min()
    span = max(1, int(np.max(bottom[bottom >= 0])) - top)
    # 1. the iron warmed a step: a third of the way to the ramp's darkest step (the ink outline kept)
    inner = a & (L > 30)
    warm = rgb * 0.7 + ramp[0] * 0.3
    # 2. seams: interior pixels darker than their neighbours above and below (the joins between the drawn plates)
    up = np.roll(L, 1, axis=0)
    dn = np.roll(L, -1, axis=0)
    seam = inner & (L + 14 < up) & (L + 14 < dn)
    # 3. the heat from the cutting edge up: 3 flat steps with an ordered-dither boundary
    res = rgb.copy()
    for y, x in zip(ys, xs):
        if not inner[y, x]:
            continue
        d = (bottom[x] - y) / span  # 0 at the edge, 1 at the top
        th = BAYER4[y % 4, x % 4]
        if bottom[x] - y <= 1:
            res[y, x] = ramp[4] if (x + y) % 3 else ramp[3]  # the edge itself: white-hot
        elif bottom[x] - y <= 3:
            res[y, x] = ramp[3]
        elif d < (0.22 if kind == "red" else 0.14) + 0.08 * th:
            res[y, x] = ramp[2] * 0.6 + rgb[y, x] * 0.4
        elif d < (0.45 if kind == "red" else 0.3) + 0.1 * th:
            res[y, x] = ramp[1] * (0.45 if kind == "red" else 0.3) + warm[y, x] * (0.55 if kind == "red" else 0.7)
        else:
            res[y, x] = warm[y, x]
        if seam[y, x]:
            res[y, x] = ramp[2] if d < 0.5 else ramp[1]  # the seams glow, hottest near the edge
    # 4. the rim towards the front (the right side of the drawing, facing right): one hot pixel where the part meets the empty
    for y, x in zip(ys, xs):
        if inner[y, x] and x + 1 < w and not a[y, x + 1]:
            res[y, x] = ramp[3] if (bottom[x] - y) / span < 0.6 else ramp[2]
    out[..., :3] = np.clip(res, 0, 255).astype(np.uint8)
    return out


def rim(cell: np.ndarray, kind: str) -> np.ndarray:
    """The front plate's overlay has no iron of its own (the body's drawn plate is under it): today it is the plate's silhouette filled flat.
    Here only its RIM glows (the outer pixel hot, the next one dithered), the inside left empty so the body's own drawing shows through."""
    a = cell[..., 3] >= 128
    out = np.zeros_like(cell)
    h, w = a.shape
    ramp = RAMPS[kind]
    for y in range(h):
        for x in range(w):
            if not a[y, x]:
                continue
            n1 = any(not (0 <= y + dy < h and 0 <= x + dx < w and a[y + dy, x + dx]) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
            n2 = any(not (0 <= y + dy < h and 0 <= x + dx < w and a[y + dy, x + dx]) for dx, dy in ((2, 0), (-2, 0), (0, 2), (0, -2), (1, 1), (-1, 1), (1, -1), (-1, -1)))
            if n1:
                out[y, x, :3] = ramp[3] if y > h * 0.45 else ramp[2]
                out[y, x, 3] = 255
            elif n2 and (x + y) % 2 == 0:
                out[y, x, :3] = ramp[2] if y > h * 0.45 else ramp[1]
                out[y, x, 3] = 255
    return out


def build(name: str, cw: int, ch: int) -> Image.Image:
    im = np.array(Image.open(SRC / f"{name}.png").convert("RGBA"))
    rows = im.shape[0] // ch
    out = im.copy()
    for r in range(rows):
        off = im[r * ch:(r + 1) * ch, 0:cw]
        if name == "plate":
            red_old = im[r * ch:(r + 1) * ch, cw:2 * cw]
            out[r * ch:(r + 1) * ch, cw:2 * cw] = rim(red_old, "red")
            out[r * ch:(r + 1) * ch, 2 * cw:3 * cw] = rim(red_old, "gold")
            continue
        out[r * ch:(r + 1) * ch, cw:2 * cw] = heat(off, "red")
        out[r * ch:(r + 1) * ch, 2 * cw:3 * cw] = heat(off, "gold")
    return Image.fromarray(out)


def main() -> None:
    tiles = []
    for name, (cw, ch) in PARTS.items():
        new = build(name, cw, ch)
        assert set(np.array(new)[..., 3].ravel().tolist()) <= {0, 255}
        new.save(SRC / f"{name}_r63.png")
        old = Image.open(SRC / f"{name}.png").convert("RGBA")
        row = Image.new("RGBA", (cw * 5 + 16, ch), (26, 21, 38, 255))
        for i in range(3):
            row.alpha_composite(old.crop((i * cw, 0, (i + 1) * cw, ch)), (i * cw, 0))
        for i in (1, 2):
            row.alpha_composite(new.crop((i * cw, 0, (i + 1) * cw, ch)), (3 * cw + 16 + (i - 1) * cw, 0))
        tiles.append(row)
    W = max(t.width for t in tiles)
    sheet = Image.new("RGB", (W, sum(t.height for t in tiles) + 8), (11, 9, 18))
    y = 0
    for t in tiles:
        sheet.paste(t.convert("RGB"), (0, y))
        y += t.height + 8
    sheet.resize((sheet.width * 3, sheet.height * 3), Image.NEAREST).save(ROOT / "proofs/r63/a/hot_parts_3x.png")
    print("wrote", SRC / "blade_r63.png", SRC / "plate_r63.png")


if __name__ == "__main__":
    main()
