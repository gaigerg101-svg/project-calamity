"""Run 58 lane B (item 2, docs/goal58/BOSS_STD.md section 1 v2): the Rot Serpent's HEAD ON A RIG. Rigid parts cut from the kept PixelLab head
(assets/bosses/r36_serpent/head15_closed.png, 160 x 128, the neck's pivot at (63, 103)): the SKULL (everything but the jaw and the crest), the LOWER JAW
(below the lava seam that is its mouth line, with its root beard, hinged at the cheek), the CREST (the root spines on its crown, pivoting at their base),
the EYE (recoloured one ramp step per flare level). Posed offline (RotSprite about each pivot, alpha 0/255, every colour one the drawing had or the
mouth's own dark), baked like Run 36's heads.png (13 angles, -90..+90 in 15 deg steps, the pivot at the 192 cell's centre) but the RIGHT side only:
the left side is the same cell drawn flipped (flip_h only; the review's #11).
Rows (data/bosses/r58_serpent_head.json, read by the game):
  idle 2 | windup 5 (the jaw opens 1 -> 9 deg, the crest rises 4 -> 20 deg back, the eye flares 0 -> 2, the head draws back <= 4 px) | strike 2 (jaw
  13 / 15 deg, the crest flat forward, the second with a smear of the first) | window 2 (jaw 11 / 9: panting) | recover 3 (jaw 7 / 4 / 1) |
  hurt 2 (the kept hurt face; then the same rocked 6 deg back).
python tools/r58b/serpent58.py [--sheet-only]   (writes assets/bosses/r36_serpent/r58_heads.png, data/bosses/r58_serpent_head.json, proofs/r58/b/serpent/)"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "boss_art"))
sys.path.insert(0, str(ROOT / "tools" / "r36"))
from rotsprite import rotsprite  # noqa: E402
import b_serpent_art as S  # noqa: E402

A = ROOT / "assets/bosses/r36_serpent"
OUT_SHEET = A / "r58_heads.png"
OUT_DATA = ROOT / "data/bosses/r58_serpent_head.json"
PROOF = ROOT / "proofs/r58/b/serpent"
PIVOT = S.PIVOT15  # (63, 103)
CELL = S.CELL15  # 192
N_ANG = S.N_ANG  # 13
HINGE = (88.0, 80.0)  # the cheek: the back end of the lava seam
CREST_BASE = (92.0, 49.0)
SEAM = [(86, 62), (90, 78), (100, 86), (110, 90), (120, 94), (130, 97), (146, 99), (160, 100)]  # the mouth line (the lava seam), x -> y
EYE_BOX = (97, 61, 121, 81)
MOUTH = [(0x21, 0x13, 0x20), (0x0B, 0x06, 0x06)]  # the throat's dark (S.BARK d, k)
SEAM_HOT = (0xE8, 0x74, 0x2C)


def seam_y(x: float) -> float:
    for (x0, y0), (x1, y1) in zip(SEAM, SEAM[1:]):
        if x0 <= x <= x1:
            return y0 + (y1 - y0) * (x - x0) / max(1e-6, x1 - x0)
    return float(SEAM[-1][1]) if x > SEAM[-1][0] else float(SEAM[0][1])


def masks(a: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    h, w = a.shape[:2]
    yy, xx = np.mgrid[0:h, 0:w]
    op = a[..., 3] > 0
    sy = np.vectorize(seam_y)(xx.astype(float))
    jaw = op & (xx >= 86) & (yy > sy)
    crest = op & (yy < 47) & (xx >= 58) & (xx <= 128)
    return jaw, crest


def rot_part(a: np.ndarray, m: np.ndarray, pivot: tuple[float, float], deg_cw: float) -> np.ndarray:
    """The masked pixels of `a` rotated clockwise on screen by deg_cw about `pivot` (RotSprite on a canvas centred on the pivot); the drawing's size."""
    h, w = a.shape[:2]
    if abs(deg_cw) < 0.01:
        out = np.zeros_like(a)
        out[m] = a[m]
        return out
    ys, xs = np.where(m)
    r = int(math.ceil(max(math.hypot(x - pivot[0], y - pivot[1]) for x, y in zip(xs, ys)))) + 3
    s = 2 * r
    can = np.zeros((s, s, 4), np.uint8)
    ox, oy = int(round(pivot[0])) - r, int(round(pivot[1])) - r
    for x, y in zip(xs, ys):
        can[y - oy, x - ox] = a[y, x]
    rr = np.array(rotsprite(Image.fromarray(can), deg_cw))
    out = np.zeros_like(a)
    for y in range(s):
        for x in range(s):
            if rr[y, x, 3] and 0 <= y + oy < h and 0 <= x + ox < w:
                out[y + oy, x + ox] = rr[y, x]
    return out


def over(dst: np.ndarray, src: np.ndarray) -> np.ndarray:
    o = dst.copy()
    m = src[..., 3] > 0
    o[m] = src[m]
    return o


def shift(a: np.ndarray, dx: int, dy: int = 0) -> np.ndarray:
    o = np.zeros_like(a)
    h, w = a.shape[:2]
    xs0, xs1 = max(0, dx), min(w, w + dx)
    ys0, ys1 = max(0, dy), min(h, h + dy)
    o[ys0:ys1, xs0:xs1] = a[ys0 - dy:ys1 - dy, xs0 - dx:xs1 - dx]
    return o


def flare(a: np.ndarray, level: int) -> np.ndarray:
    """The eye one ramp step brighter per level (its own colours: dark rim -> orange -> light -> cream), and from level 2 a hot ring in the socket."""
    if level <= 0:
        return a
    o = a.copy()
    x0, y0, x1, y1 = EYE_BOX
    box = o[y0:y1, x0:x1]
    rgb = box[..., :3].astype(int)
    hot = (box[..., 3] > 0) & (rgb[..., 0] > 120) & (rgb[..., 0] > rgb[..., 2] + 40)
    cols = sorted({tuple(int(v) for v in c) for c in rgb[hot]}, key=lambda c: sum(c))
    if cols:
        for _ in range(1):  # one ramp step only (two read as a flat cream disc at 1x)
            nb = box.copy()
            for i, c in enumerate(cols):
                m = hot & (rgb[..., 0] == c[0]) & (rgb[..., 1] == c[1]) & (rgb[..., 2] == c[2])
                nb[m, :3] = cols[min(len(cols) - 1, i + 1)]
            box = nb
            rgb = box[..., :3].astype(int)
    if level >= 2:
        hm = (box[..., 3] > 0) & (rgb[..., 0] > 120) & (rgb[..., 0] > rgb[..., 2] + 40)
        ring = np.zeros_like(hm)
        ring[1:, :] |= hm[:-1, :]
        ring[:-1, :] |= hm[1:, :]
        ring[:, 1:] |= hm[:, :-1]
        ring[:, :-1] |= hm[:, 1:]
        ring &= ~hm & (box[..., 3] > 0)
        box[ring, :3] = SEAM_HOT
    o[y0:y1, x0:x1] = box
    return o


def mouth_fill(skull: np.ndarray, jaw_r: np.ndarray, dx: int) -> np.ndarray:
    """The wedge the open jaw leaves under the seam: the throat's dark, its top row the seam's hot orange (the fire inside), a bone tooth every 5 px."""
    o = skull.copy()
    h, w = o.shape[:2]
    for x in range(88 + dx, w):
        top = int(math.floor(seam_y(x - dx))) + 1
        y = top
        while y < h and y < top + 34 and jaw_r[y, x, 3] == 0 and o[y, x, 3] == 0:
            y += 1
        if y >= h or y >= top + 34 or jaw_r[y, x, 3] == 0:
            continue  # no jaw below within reach: open air (past the snout)
        for yy in range(top, y):
            if o[yy, x, 3] == 0:
                o[yy, x] = (*MOUTH[1 if (yy == top + 1 or (x + yy) % 2 == 0) else 0], 255)
        if y > top:
            o[top, x] = (*SEAM_HOT, 255)
        if (x - dx) % 5 == 0 and y - top >= 3:
            o[top + 1, x] = (0xC8, 0xB9, 0xA8, 255)
    return o


def pose(closed: np.ndarray, jaw_deg: float, crest_deg: float, eye: int, dx: int) -> np.ndarray:
    jaw, crest = masks(closed)
    skull = closed.copy()
    skull[jaw | crest] = 0
    jaw_r = rot_part(closed, jaw, HINGE, jaw_deg)
    crest_r = rot_part(closed, crest, CREST_BASE, -crest_deg)  # back = counter-clockwise for a right-facing head
    skull = shift(flare(skull, eye), dx)
    jaw_r = shift(jaw_r, dx)
    crest_r = shift(crest_r, dx)
    out = mouth_fill(skull, jaw_r, dx)
    out = over(jaw_r, out)  # the skull over the jaw at the hinge
    return over(out, crest_r)


def smear(prev: np.ndarray, cur: np.ndarray) -> np.ndarray:
    h, w = cur.shape[:2]
    yy, xx = np.mgrid[0:h, 0:w]
    m = (prev[..., 3] > 0) & (cur[..., 3] == 0) & ((xx + yy) % 2 == 0)
    o = cur.copy()
    o[m, :3] = (prev[m, :3].astype(np.float32) * 0.55).astype(np.uint8)
    o[m, 3] = 255
    return o


def rock(a: np.ndarray, deg: float) -> np.ndarray:
    m = a[..., 3] > 0
    return rot_part(a, m, (float(PIVOT[0]), float(PIVOT[1])), -deg)


def drawings() -> list[tuple[str, np.ndarray]]:
    closed = np.array(Image.open(A / "head15_closed.png").convert("RGBA"))
    hurt = np.array(Image.open(A / "head15_hurt.png").convert("RGBA"))
    out: list[tuple[str, np.ndarray]] = []
    out.append(("idle_0", pose(closed, 0, 0, 0, 0)))
    out.append(("idle_1", pose(closed, 1.5, 3, 0, 0)))
    for k in range(1, 6):
        t = k / 5.0
        out.append((f"windup_{k - 1}", pose(closed, 1 + 9 * t, 4 + 24 * t, [0, 1, 1, 2, 2][k - 1], -int(round(4 * t)))))
    s0 = pose(closed, 13, -6, 2, 2)
    s1 = smear(out[-1][1], pose(closed, 15, -8, 2, 2))
    maw_p = ROOT / "tools/r57d/src/r58b/serpent_maw.png"  # PixelLab's drawn open maw (batch 06, in context on strike_0): the bite and the hang
    maw = np.array(Image.open(maw_p).convert("RGBA")) if maw_p.exists() else None
    if maw is not None:
        s0 = maw
        s1 = smear(out[-1][1], maw)
    out.append(("strike_0", s0))
    out.append(("strike_1", s1))
    out.append(("window_0", shift(maw, -2) if maw is not None else pose(closed, 11, 6, 2, 0)))
    out.append(("window_1", pose(closed, 9, 4, 2, 0)))
    for k, (j, c, e) in enumerate(((7, 4, 1), (4, 2, 1), (1, 0, 0))):
        out.append((f"recover_{k}", pose(closed, j, c, e, 0)))
    out.append(("hurt_0", hurt.copy()))
    out.append(("hurt_1", rock(hurt, 6)))
    return out


def bake(ds: list[tuple[str, np.ndarray]]) -> Image.Image:
    sheet = Image.new("RGBA", (CELL * N_ANG, CELL * len(ds)), (0, 0, 0, 0))
    for r, (_n, d) in enumerate(ds):
        base = S.chamfer15(Image.fromarray(d))
        cl = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
        cl.alpha_composite(base, (CELL // 2 - PIVOT[0], CELL // 2 - PIVOT[1]))
        for k in range(N_ANG):
            sheet.alpha_composite(rotsprite(cl, -90 + k * 15), (k * CELL, r * CELL))
    return sheet


def main() -> None:
    PROOF.mkdir(parents=True, exist_ok=True)
    ds = drawings()
    # the drawings at 1x (facing right, angle 0) and 3x for the lead
    w, h = ds[0][1].shape[1], ds[0][1].shape[0]
    g = Image.new("RGBA", ((w + 4) * len(ds), h), (52, 60, 70, 255))
    for i, (_n, d) in enumerate(ds):
        g.alpha_composite(Image.fromarray(d), (i * (w + 4), 0))
    g.save(PROOF / "head_drawings_1x.png")
    g.resize((g.width * 3, g.height * 3), Image.NEAREST).save(PROOF / "head_drawings_3x.png")
    if "--drawings-only" in sys.argv:
        print("drawings", len(ds))
        return
    sheet = bake(ds)
    sheet.save(OUT_SHEET)
    rows = {}
    for i, (n, _d) in enumerate(ds):
        k, f = n.rsplit("_", 1)
        rows.setdefault(k, []).append(i)
    OUT_DATA.write_text(json.dumps({"_about": "Run 58 lane B: the Rot Serpent's head on a rig (tools/r58b/serpent58.py): rows of r58_heads.png by pose; 13 columns = angles -90..+90 (15 deg), the RIGHT side; the left side draws the same cell flipped. cell px, the neck's pivot at the cell's centre.",
                                    "sheet": "res://assets/bosses/r36_serpent/r58_heads.png", "cell": CELL, "angles": N_ANG, "rows": rows}, indent=1), encoding="utf-8")
    print("baked", sheet.size, rows)


if __name__ == "__main__" and "--pack" not in sys.argv:
    main()


def pack(sheet_path: Path = OUT_SHEET) -> None:
    """The baked sheet's cells cropped to their opaque box in a 2048-wide shelf atlas (Run 57's pack57 method): the 2496 x 3072 sheet is 30 MB of
    mostly empty RGBA (a 560 ms first draw in the walk); data "packed": {"<row>_<col>": [x, y, w, h, ox, oy]} (ox, oy = the crop's place in its cell)."""
    im = np.array(Image.open(sheet_path).convert("RGBA"))
    rows, cols = im.shape[0] // CELL, im.shape[1] // CELL
    boxes = []
    for r in range(rows):
        for k in range(cols):
            a = im[r * CELL:(r + 1) * CELL, k * CELL:(k + 1) * CELL]
            ys, xs = np.where(a[..., 3] > 0)
            if len(xs) == 0:
                boxes.append((r, k, 0, 0, 0, 0))
                continue
            boxes.append((r, k, int(xs.min()), int(ys.min()), int(xs.max()) + 1 - int(xs.min()), int(ys.max()) + 1 - int(ys.min())))
    W = 2560  # the bosses folder budget is 2560 x 1280 (pixel_lint)
    x = y = shelf = 0
    place = {}
    for r, k, ox, oy, w, h in sorted(boxes, key=lambda b: -b[5]):
        if w == 0:
            continue
        if x + w > W:
            x, y, shelf = 0, y + shelf + 1, 0
        place[(r, k)] = (x, y, w, h, ox, oy)
        x += w + 1
        shelf = max(shelf, h)
    H = y + shelf + 1
    atlas = np.zeros((H, W, 4), np.uint8)
    packed = {}
    for (r, k), (px, py, w, h, ox, oy) in place.items():
        atlas[py:py + h, px:px + w] = im[r * CELL + oy:r * CELL + oy + h, k * CELL + ox:k * CELL + ox + w]
        packed[f"{r}_{k}"] = [px, py, w, h, ox, oy]
    out = A / "r58_heads_packed.png"
    Image.fromarray(atlas).save(out)
    d = json.loads(OUT_DATA.read_text(encoding="utf-8"))
    d["sheet"] = "res://assets/bosses/r36_serpent/r58_heads_packed.png"
    d["packed"] = packed
    OUT_DATA.write_text(json.dumps(d, indent=1), encoding="utf-8", newline="\n")
    print("packed", atlas.shape, len(packed), "cells")


if __name__ == "__main__" and "--pack" in sys.argv:
    pack(Path(sys.argv[sys.argv.index("--pack") + 1]) if len(sys.argv) > sys.argv.index("--pack") + 1 else OUT_SHEET)
