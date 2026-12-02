#!/usr/bin/env python3
"""sword_socket: the sword layer's socket tool (Run 07, lane A, rule 1). For every drawing of a sword clip:

  1. find the painted blade (the cream pixels PixelLab drew), fit a line (RANSAC to pick the run, PCA to fit it) -> the hand point, the angle, in front / behind the body;
  2. erase the painted blade and inpaint the hand (only the pixels the blade covered, enclosed by the body, take the nearest body colour);
  3. write `"sword": [{"frame", "x", "y", "angle", "front"}]` into the clip JSON (hand in cell px; angle 0 = forward, clockwise on screen, 90 = down; snapped to the
     sheet's 11.25 degrees so the same angle is the same pixels on every frame of every clip) and the blade-free strip.

    python -I tools/pixellab/sword_socket.py                    # every clip of tools/pixellab/recipes/r7_sword_plan.json (idempotent: reads the painted originals)
    python -I tools/pixellab/sword_socket.py sword_hit1 ...     # some clips
    python -I tools/pixellab/sword_socket.py --sheet sword_hit1 # contact sheet proofs/r7/a/<clip>_sheet.png (3x, every drawing, the sword drawn in, tick + angle under it)

The plan file also carries the Run 07 timing: which drawings of the painted clip to keep and their holds (rule 3, fast first). The painted originals (the Run 06 strips and
JSON, blade drawn in) are kept in assets/wip/hero_pixellab/painted/ the first time this runs. Nothing here runs in the game.
"""
from __future__ import annotations

import itertools
import json
import math
import shutil
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

sys.path.insert(0, str(Path(__file__).resolve().parent))
import sword_layer as sl  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent.parent
STRIPS = ROOT / "assets" / "approved" / "hero_pl"
CLIPS = ROOT / "data" / "anim" / "hero_pl"
PAINTED = ROOT / "assets" / "wip" / "hero_pixellab" / "painted"
PLAN = ROOT / "tools" / "pixellab" / "recipes" / "r7_sword_plan.json"
PROOFS = ROOT / "proofs" / "r7" / "a"
BLADE = [(217, 203, 176), (244, 238, 224)]
BLADE_TAN = (184, 165, 138)


def blade_mask(cell: np.ndarray, with_tan: bool = False) -> np.ndarray:
    a = cell[..., 3] > 127
    m = np.zeros(a.shape, bool)
    for c in BLADE + ([BLADE_TAN] if with_tan else []):
        m |= (cell[..., :3] == np.array(c)).all(axis=2)
    return a & m


def fit_blade(cell: np.ndarray) -> dict | None:
    """RANSAC over pairs of blade-coloured pixels to pick the longest straight run, PCA over its inliers to fit it. Returns the near end (hand side), the far end (tip), the
    direction (hand -> tip) and the inlier count. The near end is the one closer to the body (the opaque pixels that are not blade coloured)."""
    bmask = blade_mask(cell)
    lab, nl = ndimage.label(ndimage.binary_dilation(bmask, structure=np.ones((3, 3), bool), iterations=2), structure=np.ones((3, 3), bool))
    if nl == 0:
        return None
    # the blade is the cream component with the longest reach (a buckle or a highlight on the coat is a short one)
    best_c, best_ext = 0, 0.0
    for k in range(1, nl + 1):
        yy, xx = np.where(bmask & (lab == k))
        if len(xx) == 0:
            continue
        ext = float(np.hypot(xx.max() - xx.min(), yy.max() - yy.min()))
        if ext > best_ext:
            best_c, best_ext = k, ext
    ys, xs = np.where(bmask & (lab == best_c))
    pts = np.stack([xs, ys], axis=1).astype(float)
    if len(pts) < 5:  # a blade broken into pieces by the body: every cream pixel is a candidate
        ys, xs = np.where(bmask)
        pts = np.stack([xs, ys], axis=1).astype(float)
    if len(pts) < 5:
        return None
    if len(pts) > 90:
        pts = pts[:: len(pts) // 90 + 1]
    best, best_set = -1.0, None
    for i, j in itertools.combinations(range(len(pts)), 2):
        p, q = pts[i], pts[j]
        v = q - p
        ln = float(np.hypot(*v))
        if ln < 7:
            continue
        d = np.abs((pts[:, 0] - p[0]) * v[1] - (pts[:, 1] - p[1]) * v[0]) / ln
        inl = np.where(d <= 1.3)[0]
        t = ((pts[inl] - p) @ v) / ln
        score = len(inl) + 0.25 * (t.max() - t.min())
        if score > best:
            best, best_set = score, inl
    if best_set is None or len(best_set) < 5:
        return None
    sel = pts[best_set]
    c = sel.mean(axis=0)
    _, _, vt = np.linalg.svd(sel - c)
    d = vt[0] / np.hypot(*vt[0])
    t = (sel - c) @ d
    e0, e1 = c + d * t.min(), c + d * t.max()
    bm = blade_mask(cell, True)
    oy, ox = np.where((cell[..., 3] > 127) & ~bm)
    cen = np.array([ox.mean(), oy.mean()])
    if np.hypot(*(e0 - cen)) > np.hypot(*(e1 - cen)):
        e0, e1 = e1, e0
    u = (e1 - e0) / np.hypot(*(e1 - e0))
    return {"near": e0, "far": e1, "dir": u, "n": int(len(sel)), "len": float(np.hypot(*(e1 - e0)))}


def angle_of(u: np.ndarray) -> float:
    """Screen angle of a direction (x right, y down): 0 = forward, clockwise positive, 90 = down. [0, 360)."""
    return math.degrees(math.atan2(u[1], u[0])) % 360.0


def snap(angle: float) -> float:
    return (round(angle / sl.STEP) % sl.ANGLES) * sl.STEP


def in_front(cell: np.ndarray, fit: dict) -> bool:
    """Walk the fitted blade: a sample that is the body (opaque, not blade coloured) is the blade passing behind him."""
    e0, e1 = fit["near"], fit["far"]
    n = int(max(abs(e1[0] - e0[0]), abs(e1[1] - e0[1]), 1))
    bm = blade_mask(cell, True)
    occ = vis = 0
    for k in range(2, n + 1):
        x, y = int(round(e0[0] + (e1[0] - e0[0]) * k / n)), int(round(e0[1] + (e1[1] - e0[1]) * k / n))
        if not (0 <= y < cell.shape[0] and 0 <= x < cell.shape[1]):
            continue
        if bm[y, x] or bm[max(y - 1, 0):y + 2, max(x - 1, 0):x + 2].any():
            vis += 1
        elif cell[y, x, 3] > 127:
            occ += 1
    return not (occ >= 3 and occ > 0.2 * (occ + vis))


def sl_oklab_l(cell: np.ndarray) -> np.ndarray:
    import pl_common as pc  # noqa: PLC0415
    return pc.srgb_to_oklab(cell[..., :3])[..., 0]


def erase_and_inpaint(cell: np.ndarray, fit: dict) -> tuple[np.ndarray, dict]:
    """Remove the painted blade (blade-coloured pixels within 1.8 px of the fitted segment, a little beyond both ends; blade-coloured specks beside it), then give the pixels of
    the blade that the body encloses (the fist it lay across) the nearest body colour. Floating specks left behind go too."""
    out = cell.copy()
    e0, e1 = fit["near"], fit["far"]
    v = e1 - e0
    ln2 = float(v @ v)
    ys, xs = np.where(blade_mask(cell, True))
    gone = np.zeros(cell.shape[:2], bool)
    for x, y in zip(xs.tolist(), ys.tolist()):
        p = np.array([x, y], float) - e0
        t = float(p @ v) / ln2
        d = abs(p[0] * v[1] - p[1] * v[0]) / math.sqrt(ln2)
        if -0.12 <= t <= 1.15 and d <= 1.8:
            gone[y, x] = True
    # blade-coloured pixels touching an erased one (the blade's width and its tan shade)
    grown = ndimage.binary_dilation(gone, structure=np.ones((3, 3), bool)) & blade_mask(cell, True)
    gone |= grown
    # the blade's dark outline: ink pixels beside the erased blade, inside the corridor (PixelLab outlines its blades)
    lab = sl_oklab_l(cell)
    ring = ndimage.binary_dilation(gone, structure=np.ones((3, 3), bool)) & (cell[..., 3] > 127) & ~gone & (lab < 0.34)
    ry, rx = np.where(ring)
    for x, y in zip(rx.tolist(), ry.tolist()):
        p = np.array([x, y], float) - e0
        t = float(p @ v) / ln2
        d = abs(p[0] * v[1] - p[1] * v[0]) / math.sqrt(ln2)
        if -0.12 <= t <= 1.15 and d <= 2.4:
            gone[y, x] = True
    out[gone] = 0
    body = out[..., 3] > 127
    closed = ndimage.binary_closing(body, structure=np.ones((3, 3), bool))
    fill = closed & ~body & gone
    if fill.any():
        _, (iy, ix) = ndimage.distance_transform_edt(~body, return_indices=True)
        for y, x in zip(*np.where(fill)):
            out[y, x] = out[iy[y, x], ix[y, x]]
    # floating specks (not touching the body: a spark, a stub of outline): the largest blob stays
    lab, n = ndimage.label(out[..., 3] > 127, structure=np.ones((3, 3), bool))
    removed = 0
    if n > 1:
        sizes = ndimage.sum(np.ones_like(lab), lab, index=range(1, n + 1))
        keep = int(np.argmax(sizes)) + 1
        specks = (lab > 0) & (lab != keep)
        removed = int(specks.sum())
        out[specks] = 0
    return out, {"erased": int(gone.sum()), "filled": int(fill.sum()), "specks": removed}


def apply_manual(clip: str, plan: dict) -> dict:
    """A NEW full-body drawing (a PixelLab take drawn with an empty hand, no blade to find): the hand and the blade angle of every drawing come from the plan (the fist read off the 3x contact sheet,
    the angle of the swing). Writes `sword` into the clip JSON that tools/pixellab/assemble.py wrote. Nothing is erased: there is no painted blade."""
    m = plan["manual"]
    path = CLIPS / f"{clip}.json"
    info = json.loads(path.read_text(encoding="utf-8"))
    n = len(info["holds"])
    assert len(m["hands"]) == n and len(m["angles"]) == n, f"{clip}: manual sockets for {len(m['hands'])} drawings, the clip has {n}"
    info["sword"] = [{"frame": i, "x": int(m["hands"][i][0]), "y": int(m["hands"][i][1]), "angle": snap(float(m["angles"][i])), "front": bool(m.get("front", [True] * n)[i])} for i in range(n)]
    info["r7"] = {"manual_sockets": True, "about": "Run 07 A: a new full-body take drawing with an empty hand; the sword layer draws the blade (tools/pixellab/sword_socket.py apply_manual)"}
    import sword_floor  # noqa: E402  Run 08 B4: blade tip out of the floor on ground drawings (arc-baked drawings untouched)
    sword_floor.fix_info(clip, info, sword_floor.arc_locked().get(clip, set()))
    path.write_text(json.dumps(info, indent=1), encoding="utf-8")
    print(f"{clip}: manual sword sockets for {n} drawings")
    return info


def process_clip(clip: str, plan: dict) -> dict:
    if "manual" in plan:
        return apply_manual(clip, plan)
    PAINTED.mkdir(parents=True, exist_ok=True)
    for ext in ("png", "json"):
        src = (STRIPS / f"{clip}.png") if ext == "png" else (CLIPS / f"{clip}.json")
        dst = PAINTED / f"{clip}.{ext}"
        if not dst.exists():
            shutil.copy2(src, dst)  # the Run 06 original, blade painted in: every later run starts from it
    info = json.loads((PAINTED / f"{clip}.json").read_text(encoding="utf-8"))
    cw, ch = info["cell"]
    strip = np.array(Image.open(PAINTED / f"{clip}.png").convert("RGBA"))
    n = strip.shape[1] // cw
    keep = plan.get("keep", list(range(n)))
    holds = plan.get("holds", [info["holds"][i] for i in keep])
    assert len(holds) == len(keep), f"{clip}: {len(holds)} holds for {len(keep)} kept drawings"
    cells, sword, notes = [], [], []
    for out_i, src_i in enumerate(keep):
        cell = strip[:, src_i * cw:(src_i + 1) * cw].copy()
        fit = fit_blade(cell)
        if fit is None:
            prev = dict(sword[-1]) if sword else {"x": 60, "y": 60, "angle": 0.0, "front": True}
            prev.update({"frame": out_i, "carried": True})
            sword.append(prev)
            notes.append(f"  drawing {out_i} (was {src_i}): NO BLADE FOUND, pose carried from the previous drawing")
            cells.append(cell)
            continue
        raw = angle_of(fit["dir"])
        hand = fit["near"] - fit["dir"] * 1.0  # the grip sits just behind the painted blade's first pixel
        front = in_front(cell, fit)
        cleaned, st = erase_and_inpaint(cell, fit)
        cells.append(cleaned)
        entry = {"frame": out_i, "x": int(round(hand[0])), "y": int(round(hand[1])), "angle": snap(raw), "front": bool(front), "fit": round(raw, 1), "painted_len": round(fit["len"], 1)}
        sword.append(entry)
        notes.append(f"  drawing {out_i} (was {src_i}): hand ({entry['x']},{entry['y']}) angle {entry['fit']:.0f} -> {entry['angle']:.2f} {'front' if front else 'BEHIND'}, erased {st['erased']} filled {st['filled']} specks {st['specks']}")
    Image.fromarray(np.concatenate(cells, axis=1), "RGBA").save(STRIPS / f"{clip}.png")
    new = dict(info)
    new["drawings"] = [dict(info["drawings"][i]) for i in keep]
    for d, h in zip(new["drawings"], holds):
        d["hold"] = int(h)
    new["holds"] = [int(h) for h in holds]
    new["ticks"] = int(sum(holds))
    for key in ("feet_x", "front_foot_x"):
        if key in info:
            new[key] = [info[key][i] for i in keep]
    new["sword"] = sword
    new["r7"] = {"kept_from": keep, "about": "Run 07 A: blade erased, sword drawn by the sword layer (tools/pixellab/sword_socket.py)"}
    import sword_floor  # noqa: E402  Run 08 B4: blade tip out of the floor on ground drawings (arc-baked drawings untouched)
    sword_floor.fix_info(clip, new, sword_floor.arc_locked().get(clip, set()))
    (CLIPS / f"{clip}.json").write_text(json.dumps(new, indent=1), encoding="utf-8")
    print(f"{clip}: {len(keep)} drawings, holds {holds} = {sum(holds)} ticks")
    print("\n".join(notes))
    return new


# ---------------------------------------------------------------- contact sheet (what GG sees)
_SWORD_CACHE: dict[int, np.ndarray] = {}


def sword_cell(angle: float, tier: int = 1) -> np.ndarray:
    if tier not in _SWORD_CACHE:
        _SWORD_CACHE[tier] = np.array(Image.open(STRIPS / "sword" / f"sword_t{tier}.png").convert("RGBA"))
    k = int(round(angle / sl.STEP)) % sl.ANGLES
    cx, cy = (k % sl.COLUMNS) * sl.CELL, (k // sl.COLUMNS) * sl.CELL
    return _SWORD_CACHE[tier][cy:cy + sl.CELL, cx:cx + sl.CELL]


def compose(cell: np.ndarray, entry: dict | None, tier: int = 1) -> np.ndarray:
    """The body cell with the sword layer drawn at its socket, exactly as HeroPLVisual places it (grip pixel on the hand pixel)."""
    out = cell.copy()
    if not entry:
        return out
    sw = sword_cell(float(entry["angle"]), tier)
    ox, oy = int(entry["x"]) - sl.GRIP[0], int(entry["y"]) - sl.GRIP[1]
    layer = np.zeros_like(out)
    for y in range(sl.CELL):
        for x in range(sl.CELL):
            if sw[y, x, 3] == 255:
                tx, ty = x + ox, y + oy
                if 0 <= ty < out.shape[0] and 0 <= tx < out.shape[1]:
                    layer[ty, tx] = sw[y, x]
    if entry.get("front", True):
        m = layer[..., 3] == 255
        out[m] = layer[m]
    else:
        m = (layer[..., 3] == 255) & (out[..., 3] == 0)
        out[m] = layer[m]
    return out


def contact_sheet(clip: str, path: Path, cols: int = 5, scale: int = 3, crop: tuple[int, int, int, int] = (0, 0, 128, 96), tier: int = 1) -> None:
    info = json.loads((CLIPS / f"{clip}.json").read_text(encoding="utf-8"))
    cw, ch = info["cell"]
    strip = np.array(Image.open(STRIPS / f"{clip}.png").convert("RGBA"))
    n = strip.shape[1] // cw
    sw = {s["frame"]: s for s in info.get("sword", [])}
    x0, y0, x1, y1 = crop
    tw, th = (x1 - x0) * scale, (y1 - y0) * scale
    rows = (n + cols - 1) // cols
    label_h = 30
    sheet = Image.new("RGB", (cols * tw, rows * (th + label_h)), (58, 66, 88))
    d = ImageDraw.Draw(sheet)
    tick = 0
    ax, ay = info["anchor"]
    ox, oy = 48 - ax, 91 - ay          # every clip is shown on the same 128x96 canvas with its feet anchor on (48, 91): a 64x64 clip and a 128x96 one line up, and the blade is not cut at the cell edge
    for i in range(n):
        cell = np.zeros((96, 128, 4), np.uint8)
        src = strip[:, i * cw:(i + 1) * cw]
        sy0, sx0 = max(0, -oy), max(0, -ox)   # Run 07 A s2: a cell whose anchor sits right of 48 (the running clips) starts left of the sheet canvas: crop the source instead of failing
        h0, w0 = min(src.shape[0] - sy0, 96 - max(oy, 0)), min(src.shape[1] - sx0, 128 - max(ox, 0))
        cell[max(oy, 0):max(oy, 0) + h0, max(ox, 0):max(ox, 0) + w0] = src[sy0:sy0 + h0, sx0:sx0 + w0]
        ent = dict(sw[i]) if i in sw else None
        if ent:
            ent["x"] = int(ent["x"]) + ox
            ent["y"] = int(ent["y"]) + oy
        comp = compose(cell, ent, tier)
        im = Image.fromarray(comp, "RGBA").crop((x0, y0, x1, y1)).resize((tw, th), Image.NEAREST)
        cx, cy = (i % cols) * tw, (i // cols) * (th + label_h)
        tile = Image.new("RGBA", im.size, (58, 66, 88, 255))
        tile.alpha_composite(im)
        sheet.paste(tile.convert("RGB"), (cx, cy))
        h = info["holds"][i]
        s = sw.get(i, {})
        d.text((cx + 4, cy + th + 2), f"d{i}  ticks {tick + 1}-{tick + h}", fill=(255, 235, 120))
        d.text((cx + 4, cy + th + 14), f"sword {s.get('angle', '-')} deg {'front' if s.get('front', True) else 'behind'}" + (" CARRIED" if s.get("carried") else ""), fill=(200, 220, 255))
        tick += h
    path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(path)
    print("sheet", path, sheet.size)


def main() -> int:
    plan = json.loads(PLAN.read_text(encoding="utf-8"))["clips"]
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    if "--sheet" in sys.argv:
        for c in args or list(plan):
            contact_sheet(c, PROOFS / f"{c}_sheet.png")
        return 0
    for c in args or list(plan):
        process_clip(c, plan[c])
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
