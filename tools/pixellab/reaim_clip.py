#!/usr/bin/env python3
"""reaim_clip: a sword clip's direction variant, made by baking the blade's angle into the PixelLab drawings (Run 06, lane A, session 3, A2).

    python -I tools/pixellab/reaim_clip.py tools/pixellab/recipes/reaim/sword_hit1_upfwd.json
    python -I tools/pixellab/reaim_clip.py --all
    python -I tools/pixellab/reaim_clip.py --sheet out.png sword_hit1_upfwd ...        # contact sheet (base on top, variant below)

Recipe: {"clip": "sword_hit1_upfwd", "base": "sword_hit1", "angles": [null, null, 70, 63, 45, 45, 27, 27, null]}  one entry per drawing of the base clip:
null = the drawing is kept as it is; a number = the blade is redrawn at that angle (degrees above horizontal, the hero faces right; snapped to a pixel-art
friendly slope: 0, 27, 45, 63, 90 and their negatives) from the same hand point and with the same length. Everything else is the PixelLab drawing, pixel for pixel,
so the body keeps its palette and identity. Writes assets/approved/hero_pl/<clip>.png and data/anim/hero_pl/<clip>.json (the base's JSON, renamed).
The variant has exactly the drawings and holds of its base, so a move's drawing_map works unchanged. This is a baked, offline rotation of a 1 px line: nothing
here runs in the game and nothing is rotated at run time.
"""
from __future__ import annotations

import argparse
import itertools
import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
ROOT = Path(__file__).resolve().parent.parent.parent
STRIPS = ROOT / "assets" / "approved" / "hero_pl"
CLIPS = ROOT / "data" / "anim" / "hero_pl"
RECIPES = ROOT / "tools" / "pixellab" / "recipes" / "reaim"
CREAM = [(217, 203, 176), (244, 238, 224)]
SLOPES = [0.0, 26.57, 45.0, 63.43, 90.0]


def snap_angle(a: float) -> float:
    s = -1.0 if a < 0 else 1.0
    m = abs(a)
    if m > 90:
        return a  # behind the head: left as the artist's line
    return s * min(SLOPES, key=lambda v: abs(v - m))


def cream_pixels(cell: np.ndarray) -> np.ndarray:
    a = cell[..., 3] > 127
    m = np.zeros(a.shape, dtype=bool)
    for c in CREAM:
        m |= (cell[..., :3] == np.array(c)).all(axis=2)
    ys, xs = np.where(a & m)
    return np.stack([xs, ys], axis=1).astype(float)


def fit_blade(cell: np.ndarray) -> tuple[tuple[float, float], tuple[float, float]] | None:
    """The longest straight run of cream pixels (a RANSAC over pairs): (hand end, far end) in cell px."""
    pts = cream_pixels(cell)
    if len(pts) < 5:
        return None
    best, best_set = 0, None
    for i, j in itertools.combinations(range(len(pts)), 2):
        p, q = pts[i], pts[j]
        v = q - p
        ln = float(np.hypot(*v))
        if ln < 8:
            continue
        d = np.abs((pts[:, 0] - p[0]) * v[1] - (pts[:, 1] - p[1]) * v[0]) / ln
        inl = np.where(d <= 1.2)[0]
        # the run must be long and the pixels spread along it
        t = ((pts[inl] - p) @ v) / ln
        score = len(inl) + 0.2 * (t.max() - t.min())
        if score > best:
            best, best_set = score, inl
    if best_set is None:
        return None
    sel = pts[best_set]
    c = sel.mean(axis=0)
    u, s, vt = np.linalg.svd(sel - c)
    dvec = vt[0]
    t = (sel - c) @ dvec
    e0, e1 = c + dvec * t.min(), c + dvec * t.max()
    # the hand end is the one nearer the body (the dark, non-cream mass of the drawing)
    a = cell[..., 3] > 127
    cream_mask = np.zeros(a.shape, dtype=bool)
    for cc in CREAM:
        cream_mask |= (cell[..., :3] == np.array(cc)).all(axis=2)
    by, bx = np.where(a & ~cream_mask)
    cen = np.array([bx.mean(), by.mean()])
    if np.hypot(*(e0 - cen)) <= np.hypot(*(e1 - cen)):
        return (float(e0[0]), float(e0[1])), (float(e1[0]), float(e1[1]))
    return (float(e1[0]), float(e1[1])), (float(e0[0]), float(e0[1]))


def reaim(cell: np.ndarray, angle: float, max_len: float = 99.0, fixed_len: float = 0.0, width: int = 1, manual: list | None = None) -> tuple[np.ndarray, str]:
    fb = ((manual[0][0], manual[0][1]), (manual[1][0], manual[1][1])) if manual else fit_blade(cell)  # `manual`: the hand and tip of this drawing's blade, read off the strip
    if fb is None:
        return cell, "no blade found: kept"
    pivot, tip = fb
    length = math.hypot(tip[0] - pivot[0], tip[1] - pivot[1])
    out = cell.copy()
    old_len = length
    length = fixed_len if fixed_len > 0 else min(length, max_len)
    # erase the old blade: every opaque pixel within 1.5 px of the segment (the cream and its dark outline bits), but never the hand: start 2 px out from the hand end
    ys, xs = np.where(cell[..., 3] > 127)
    vx, vy = tip[0] - pivot[0], tip[1] - pivot[1]
    ln2 = max(vx * vx + vy * vy, 1e-6)
    for x, y in zip(xs.tolist(), ys.tolist()):
        t = ((x - pivot[0]) * vx + (y - pivot[1]) * vy) / ln2
        if 0.07 <= t <= 1.1:
            d = abs((x - pivot[0]) * vy - (y - pivot[1]) * vx) / math.sqrt(ln2)
            if d <= 1.5:
                out[y, x] = 0
    # leftover cream specks of the old blade (its tip past the fitted segment, dashes off the line): every cream pixel more than 6 px from the hand goes (the bandage is at the wrist)
    cy, cx = np.where((out[..., 3] > 127) & ((out[..., :3] == np.array(CREAM[0])).all(axis=2) | (out[..., :3] == np.array(CREAM[1])).all(axis=2)))
    for x, y in zip(cx.tolist(), cy.tolist()):
        t = ((x - pivot[0]) * vx + (y - pivot[1]) * vy) / ln2
        d = abs((x - pivot[0]) * vy - (y - pivot[1]) * vx) / math.sqrt(ln2)
        if math.hypot(x - pivot[0], y - pivot[1]) > 6.0 and -0.1 <= t <= 1.25 and d <= 4.0:
            out[y, x] = 0
    # floating specks (a stub of the old blade's outline, a baked spark): small blobs away from the hand go
    import blade_key as bk  # noqa: PLC0415
    for comp in bk.components(out[..., 3] > 127):
        if len(comp) <= 14 and min(math.hypot(x - pivot[0], y - pivot[1]) for (y, x) in comp) > 4.0:
            for (y, x) in comp:
                out[y, x] = 0
    a = math.radians(angle)
    sx = pivot[0] + 2.0 * math.cos(a)  # start 2 px out from the hand end, like the original
    sy = pivot[1] - 2.0 * math.sin(a)
    nx, ny = pivot[0] + length * math.cos(a), pivot[1] - length * math.sin(a)
    n = int(round(max(abs(nx - sx), abs(ny - sy), 1)))
    h, w = out.shape[:2]
    for k in range(n + 1):
        px, py = int(round(sx + (nx - sx) * k / n)), int(round(sy + (ny - sy) * k / n))
        if 0 <= py < h and 0 <= px < w:
            out[py, px] = (*(CREAM[1] if k >= n - 1 else CREAM[0]), 255)
            if width > 1:  # a broad blade (the rising cut's): a shaded second row on the lower side
                qx, qy = (px, py + 1) if abs(math.sin(a)) < 0.9 else (px - 1, py)
                if 0 <= qy < h and 0 <= qx < w and out[qy, qx, 3] == 0:
                    out[qy, qx] = (184, 165, 138, 255)
    return out, f"blade ({pivot[0]:.0f},{pivot[1]:.0f})->({tip[0]:.0f},{tip[1]:.0f}) len {length:.0f} now {angle:.0f} deg (was {old_len:.0f} long, now {length:.0f})"


def build(recipe: dict) -> int:
    base = recipe["base"]
    info = json.loads((CLIPS / f"{base}.json").read_text(encoding="utf-8"))
    cw, ch = info["cell"]
    strip = np.array(Image.open(STRIPS / f"{base}.png").convert("RGBA"))
    n = strip.shape[1] // cw
    if "order" in recipe:  # a recomposed clip (a parry, a dash slash): these drawings of the base, in this order (repeats allowed)
        strip = np.concatenate([strip[:, o * cw:(o + 1) * cw] for o in recipe["order"]], axis=1)
        n = len(recipe["order"])
    angles = recipe.get("angles", [None] * n)
    assert len(angles) == n, f"{recipe['clip']}: {len(angles)} angles for {n} drawings"
    out = strip.copy()
    for i in range(n):
        if angles[i] is None:
            continue
        cell, msg = reaim(strip[:, i * cw:(i + 1) * cw], snap_angle(float(angles[i])), float(recipe.get("max_len", 99)), float(recipe.get("len", 0)), int(recipe.get("width", 1)), recipe.get("manual", {}).get(str(i)))
        out[:, i * cw:(i + 1) * cw] = cell
        print(f"  {recipe['clip']} drawing {i}: {msg}")
    Image.fromarray(out, "RGBA").save(STRIPS / f"{recipe['clip']}.png")
    info = dict(info)
    info["clip"] = recipe["clip"]
    info["variant_of"] = base
    info["angles"] = angles
    if "order" in recipe:
        info["order"] = recipe["order"]
        info["holds"] = recipe.get("holds", [1] * n)
        info["ticks"] = sum(info["holds"])
        info["drawings"] = [{"name": f"d{i}", "src": f"{base}#{o}", "hold": info["holds"][i]} for i, o in enumerate(recipe["order"])]
        for key in ("feet_x", "front_foot_x"):
            if key in info:
                info[key] = [info[key][o] for o in recipe["order"]]
    (CLIPS / f"{recipe['clip']}.json").write_text(json.dumps(info, indent=1), encoding="utf-8")
    print(f"{recipe['clip']}: {n} drawings from {base}, holds {info['holds']}")
    return n


def sheet(names: list[str], path: Path) -> None:
    k = 2
    rows = []
    for nme in names:
        rec = json.loads((RECIPES / f"{nme}.json").read_text(encoding="utf-8"))
        rows.append((rec["base"], rec["base"]))
        rows.append((nme, nme))
    ims = [(lab, Image.open(STRIPS / f"{c}.png").convert("RGBA")) for lab, c in rows]
    W = max(i.width for _, i in ims) * k
    H = sum(i.height * k + 12 for _, i in ims)
    sh = Image.new("RGBA", (W, H), (70, 66, 90, 255))
    d = ImageDraw.Draw(sh)
    y = 0
    for lab, im in ims:
        d.text((2, y), lab, fill=(255, 235, 120))
        sh.alpha_composite(im.resize((im.width * k, im.height * k), Image.NEAREST), (0, y + 10))
        y += im.height * k + 12
    sh.convert("RGB").save(path)
    print("sheet", path, sh.size)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("recipe", nargs="*")
    ap.add_argument("--all", action="store_true")
    ap.add_argument("--sheet")
    a = ap.parse_args()
    names = [p.stem for p in sorted(RECIPES.glob("*.json"))] if a.all else [Path(r).stem for r in a.recipe]
    if a.sheet:
        sheet(names, Path(a.sheet))
        return 0
    for nme in names:
        build(json.loads((RECIPES / f"{nme}.json").read_text(encoding="utf-8")))
    return 0


if __name__ == "__main__":
    sys.exit(main())
