"""Run 49 R: cut the ONE approved Rimefang drawing (idle frame 0) into rig parts (layer PNGs) on the rig_e0 pivots.

Reads tools/r49r/parts49.json; writes tools/r49r/rig/<part>.png (one 256x176 layer per part: its own pixels plus a
2-4 px joint pad copied from the neighbour), rig.json (metadata for bake.py) and proofs/r49/r/rig_overlay.png (ownership map).
Parts claim pixels in LIST order (first listed wins); the last two (chest, hips) take everything left (the body plate).
Hidden-body fills (the hole a limb leaves) come from fills49.json, applied to the plate layers (hips / chest) after the claim.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "tools/r49r/rig"


def poly_mask(shape: tuple[int, int], polys: list[list[list[float]]]) -> np.ndarray:
    im = Image.new("L", (shape[1], shape[0]), 0)
    d = ImageDraw.Draw(im)
    for p in polys:
        d.polygon([(float(x), float(y)) for x, y in p], fill=255)
    return np.array(im) > 0


def dilate(m: np.ndarray, n: int) -> np.ndarray:
    for _ in range(n):
        p = np.pad(m, 1)
        m = sum(np.roll(np.roll(p, dy, 0), dx, 1) for dy in (-1, 0, 1) for dx in (-1, 0, 1))[1:-1, 1:-1] > 0
    return m


def joints() -> dict[str, np.ndarray]:
    rg = json.loads((ROOT / "assets/bosses/rimefang_r45/src/rig_e0.json").read_text(encoding="utf-8"))
    return {k["label"]: np.array([k["x"] * 256.0, k["y"] * 176.0]) for k in rg["first_frame_keypoints"]}


def load_source(spec: dict) -> np.ndarray:
    W, H = spec["cell"]
    fr = int(spec.get("frame", 0))
    return np.array(Image.open(ROOT / spec["source"]).convert("RGBA").crop((fr * W, 0, (fr + 1) * W, H)))


def cut(spec: dict, fills: dict | None = None) -> tuple[dict[str, np.ndarray], np.ndarray, list[dict]]:
    src = load_source(spec)
    H, W = src.shape[:2]
    alpha = src[..., 3] > 0
    owner = np.full((H, W), -1, dtype=np.int32)
    parts = spec["parts"]
    for i, p in enumerate(parts):
        sel = poly_mask((H, W), p["polys"]) & alpha & (owner < 0)
        if p.get("outer"):  # the pale ice spikes of the curled ball: pale colours beyond a radius from the ball's centre [cx, cy, r0, min rgb sum]
            cx, cy, r0, lsum = p["outer"]
            sel &= (((np.mgrid[0:H, 0:W][1] + 0.5 - cx) ** 2 + (np.mgrid[0:H, 0:W][0] + 0.5 - cy) ** 2) > r0 * r0) & (src[..., :3].astype(int).sum(-1) >= lsum)
        if p.get("dark"):  # only the shadowed far-leg colours inside the polygon (the leap drawing's dark far hind leg)
            sel &= src[..., :3].astype(int).sum(-1) < 3 * 62
        owner[sel] = i
    owner[alpha & (owner < 0)] = len(parts) - 2  # chest takes any stray
    layers: dict[str, np.ndarray] = {}
    for i, p in enumerate(parts):
        own = owner == i
        lay = np.zeros_like(src)
        lay[own] = src[own]
        layers[p["name"]] = lay
    # synthetic hidden parts (the upper arm / thigh of a far leg: never visible in the drawing, it hangs behind the body): a flat patch in the dominant
    # colour of the visible lower leg, so a swing that pulls the leg out from under the body shows the same dark limb, not a gap
    for i, p in enumerate(parts):
        sy = p.get("synth")
        if not sy:
            continue
        j = [q["name"] for q in parts].index(sy["from"])
        px = src[owner == j][:, :3]
        cols, cnt = np.unique(px.reshape(-1, 3), axis=0, return_counts=True)
        order = cnt.argsort()[::-1]
        c1, c2 = cols[order[0]], cols[order[1 if len(order) > 1 else 0]]
        m = poly_mask((H, W), [sy["poly"]]) & alpha  # inside the drawn silhouette only: the rest drawing never changes
        chk = ((np.arange(W)[None, :] + np.arange(H)[:, None]) % 2) == 0  # a 2-colour checker, not a flat block (the native pixel-step check, tools/r29/checks.py)
        layers[p["name"]][m & chk] = list(c1) + [255]
        layers[p["name"]][m & ~chk] = list(c2) + [255]
    plate_names = [parts[-2]["name"], parts[-1]["name"]]
    # hole fills on the plate (the body that was hidden behind a limb)
    if fills:
        apply_fills(layers, owner, src, parts, fills)
    # joint pads: the part's own pixels grown by `pad` px over source pixels it does not own (invisible at rest: the same pixel lies beneath).
    # Pad sources: the body plate (hips / chest), the part's parent and its children only; never a neighbouring limb or the far legs.
    names = [p["name"] for p in parts]
    plate_ix = {len(parts) - 1, len(parts) - 2}
    for i, p in enumerate(parts):
        n = int(p.get("pad", 0))
        if n <= 0:
            continue
        own = owner == i
        allowed = set(plate_ix)
        if p["parent"]:
            allowed.add(names.index(p["parent"]))
        allowed |= {j for j, q in enumerate(parts) if q["parent"] == p["name"]}
        ok = np.isin(owner, list(allowed))
        grow = dilate(own, n) & alpha & ~own & ok
        lay = layers[p["name"]]
        lay[grow] = src[grow]
    base = joints()
    meta = []
    for p in parts:
        pv = [round(float(base[p["joint"]][0]), 2), round(float(base[p["joint"]][1]), 2)] if p.get("joint") else p["pivot"]
        meta.append({"name": p["name"], "z": p["z"], "pivot": pv, "parent": p["parent"], "joint": p.get("joint"), "bone": p.get("bone")})
    return layers, owner, meta


def despeckle_dark(tex: np.ndarray, take: np.ndarray, min_area: int = 24) -> np.ndarray:
    """The inpaint sometimes paints a solid dark mass (a belly shadow) into a hip / chest fill: a dark blob > min_area px inside the fill becomes
    mid fur with a sparse 4-px dither of the next shade, so a limb swung away never exposes a black patch."""
    out = tex.copy()
    lum = tex[..., :3].astype(int).sum(-1)
    dark = take & (lum < 3 * 62)
    H, W = dark.shape
    seen = np.zeros_like(dark)
    yy, xx = np.mgrid[0:H, 0:W]
    for y in range(H):
        for x in range(W):
            if dark[y, x] and not seen[y, x]:
                comp = [(y, x)]
                seen[y, x] = True
                i = 0
                while i < len(comp):
                    cy, cx = comp[i]
                    i += 1
                    for ny, nx in ((cy + 1, cx), (cy - 1, cx), (cy, cx + 1), (cy, cx - 1)):
                        if 0 <= ny < H and 0 <= nx < W and dark[ny, nx] and not seen[ny, nx]:
                            seen[ny, nx] = True
                            comp.append((ny, nx))
                if len(comp) > min_area:
                    for cy, cx in comp:
                        out[cy, cx, :3] = (94, 106, 144) if (cx % 4 == 0 and cy % 4 == 0) else (118, 127, 158)
    return out


def apply_fills(layers: dict[str, np.ndarray], owner: np.ndarray, src: np.ndarray, parts: list[dict], fills: dict) -> None:
    """The body that was hidden behind a limb. The PixelLab inpaint result (one call, tools/r49r/inpaint_prep.py) supplies the texture inside the
    fill polygons, snapped to the drawing's own colours; a 1 px ink outline is redrawn on its exposed edges. A polygon with "offset" and
    "inpaint": false is cloned from the plate shifted by (dx, dy) instead."""
    H, W = owner.shape
    plate = {parts[-1]["name"]: len(parts) - 1, parts[-2]["name"]: len(parts) - 2}
    plate_px = np.zeros((H, W), dtype=bool)
    for nm, ix in plate.items():
        plate_px |= owner == ix
    pal = np.unique(src[src[..., 3] > 0][:, :3], axis=0).astype(np.int32)
    inp = None
    if fills.get("inpaint"):
        raw = np.array(Image.open(ROOT / fills["inpaint"]).convert("RGBA"))
        rgb = raw[..., :3].reshape(-1, 3).astype(np.int32)
        d = ((rgb[:, None, :] - pal[None, :, :]) ** 2).sum(-1)
        inp = np.concatenate([pal[d.argmin(1)].reshape(H, W, 3), np.full((H, W, 1), 255)], axis=-1).astype(np.uint8)
    ink = np.array([11, 9, 18, 255], np.uint8)
    added = np.zeros((H, W), dtype=bool)
    for f in fills.get("fills", []):
        above = np.isin(owner, [i for i, q in enumerate(parts) if q["z"] > 1])
        m = poly_mask((H, W), [f["poly"]]) & above  # only under a limb that paints over the plate: the rest drawing never changes
        if f.get("inpaint_src"):
            raw2 = np.array(Image.open(ROOT / f["inpaint_src"]).convert("RGBA"))
            rgb2 = raw2[..., :3].reshape(-1, 3).astype(np.int32)
            d2 = ((rgb2[:, None, :] - pal[None, :, :]) ** 2).sum(-1)
            tex = np.concatenate([pal[d2.argmin(1)].reshape(H, W, 3), np.full((H, W, 1), 255)], axis=-1).astype(np.uint8)
        elif f.get("inpaint", True) and inp is not None:
            tex = inp
        else:
            dx, dy = f["offset"]
            base = np.zeros_like(src)
            for nm in plate:
                base[layers[nm][..., 3] > 0] = layers[nm][layers[nm][..., 3] > 0]
            tex = np.zeros_like(src)
            ys, xs = np.mgrid[0:H, 0:W]
            sx, sy = xs - dx, ys - dy
            ok = (sx >= 0) & (sy >= 0) & (sx < W) & (sy < H)
            tex[ok] = base[sy[ok], sx[ok]]
        take = m & (tex[..., 3] > 0)
        tex = despeckle_dark(tex, take)
        chest_mask = poly_mask((H, W), parts[-2]["polys"])
        for nm in plate:
            sel = take & (~chest_mask if nm == parts[-1]["name"] else chest_mask)
            layers[nm][sel] = tex[sel]
        added |= take
    # outline: a filled pixel with a transparent 4-neighbour in the plate takes the ink colour
    full = np.zeros((H, W), dtype=bool)
    for nm in plate:
        full |= layers[nm][..., 3] > 0
    p = np.pad(full, 1)
    edge = ~(np.roll(p, 1, 0) & np.roll(p, -1, 0) & np.roll(p, 1, 1) & np.roll(p, -1, 1))[1:-1, 1:-1]
    for nm in plate:
        sel = added & edge & (layers[nm][..., 3] > 0)
        layers[nm][sel] = ink


def main() -> None:
    global OUT
    spec_path = next((a for a in sys.argv[1:] if a.endswith(".json")), "tools/r49r/parts49.json")
    spec = json.loads((ROOT / spec_path).read_text(encoding="utf-8"))
    if spec.get("out"):
        OUT = ROOT / spec["out"]
    fp = ROOT / "tools/r49r/fills49.json"
    fills = json.loads(fp.read_text(encoding="utf-8")) if (fp.exists() and spec_path.endswith("parts49.json")) else None
    layers, owner, meta = cut(spec, fills)
    OUT.mkdir(parents=True, exist_ok=True)
    for nm, lay in layers.items():
        Image.fromarray(lay).save(OUT / f"{nm}.png")
    (OUT / "rig.json").write_text(json.dumps({"cell": spec["cell"], "source": spec["source"], "parts": meta}, indent=1), encoding="utf-8")
    # ownership overlay for the eye
    rng = np.random.default_rng(7)
    cols = (rng.random((len(spec["parts"]), 3)) * 200 + 40).astype(np.uint8)
    ov = np.zeros(owner.shape + (3,), dtype=np.uint8) + 90
    for i in range(len(spec["parts"])):
        ov[owner == i] = cols[i]
    out = ROOT / "proofs/r49/r"
    out.mkdir(parents=True, exist_ok=True)
    tag = "" if spec_path.endswith("parts49.json") else Path(spec_path).stem + "_"
    big = Image.fromarray(ov).resize((owner.shape[1] * 4, owner.shape[0] * 4), Image.NEAREST)
    dr = ImageDraw.Draw(big)
    for i, p in enumerate(spec["parts"]):
        ys, xs = np.where(owner == i)
        if len(xs):
            dr.text((int(xs.mean()) * 4 - 10, int(ys.mean()) * 4 - 4), p["name"], fill=(255, 255, 255))
    big.crop((20, 80, 1000, 560)).save(out / f"{tag}rig_overlay.png")
    for i, p in enumerate(spec["parts"]):
        print(p["name"], int((owner == i).sum()))


if __name__ == "__main__":
    main()
