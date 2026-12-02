#!/usr/bin/env python3
"""Run 36 lane L (docs/goal36/LIGHT_RULES.md rule L2: every glow is a source = a drawn host + a light + a reason; rule L3: stepped light).

Finds the glowing things the Forest and the Deep already DRAW (the `_emit` masks: Ichor veins, glowcaps, bleeding roots) and makes each
cluster a light SHAPED BY ITS OWN PIXELS: a banded distance field round the glowing pixels (flat bands + a Bayer-dithered edge), so the light
hugs the vein or the cap that makes it instead of being a round disc (the first stills read as orbs). Writes:
  art/arenas/forest/light/<chunk>_<n>.png   greyscale light textures (alpha 255 everywhere; a PointLight2D adds them, never scaled)
  data/world/r36_lights.json                the anchors per chunk (chunk-local px) + each texture; `extra` (hand-made) is kept
Reads only the masks the art already has: no image is traced, converted or taken from a mock-up.

  python tools/r36/l_find_glows.py

A cluster = emit pixels joined after a 9 px dilation. Bands (distance in px from a glowing pixel -> level): per kind in KINDS.
"""
from __future__ import annotations

import json
import re
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[2]
CHUNKS = ROOT / "rooms" / "forest" / "chunks"
OUT = ROOT / "data" / "world" / "r36_lights.json"
TEX_DIR = ROOT / "art" / "arenas" / "forest" / "light"
PAD = 8  # black margin: a light's atlas edge texels never show (BandedLight.PAD, Run 11 E-1)
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], dtype=float)
# kind -> (colour_hint, [(distance px, level 0..1), ...] from the host outwards, dither half-width px)
KINDS = {
    "ichor": [(2.0, 1.0), (5.0, 0.62), (10.0, 0.34), (18.0, 0.14)],
    "glowcap": [(3.0, 1.0), (20.0, 0.66), (44.0, 0.38), (74.0, 0.16)],
}
DITHER = 1.5


def parse_tscn(p: Path) -> list[dict]:
    """Sprite2D nodes: name, texture path, position, flip_h (chunk-local)."""
    txt = p.read_text(encoding="utf-8")
    ext = {m.group(2): m.group(1) for m in re.finditer(r'\[ext_resource type="Texture2D" path="([^"]+)" id="([^"]+)"\]', txt)}
    nodes: list[dict] = []
    for block in re.split(r"\n(?=\[node )", txt):
        m = re.match(r'\[node name="([^"]+)" type="Sprite2D"', block)
        if not m:
            continue
        tex = re.search(r'texture = ExtResource\("([^"]+)"\)', block)
        pos = re.search(r"position = Vector2\(([-\d.]+), ([-\d.]+)\)", block)
        if not tex or tex.group(1) not in ext:
            continue
        nodes.append({
            "name": m.group(1),
            "tex": ext[tex.group(1)].replace("res://", ""),
            "pos": (float(pos.group(1)), float(pos.group(2))) if pos else (0.0, 0.0),
            "flip": "flip_h = true" in block,
        })
    return nodes


def clusters(mask_img: Image.Image) -> list[dict]:
    a = np.array(mask_img.convert("RGBA"))
    solid = a[..., 3] > 0
    if not solid.any():
        return []
    dil = ndimage.binary_dilation(solid, structure=np.ones((3, 3)), iterations=9)
    lab, n = ndimage.label(dil)
    out: list[dict] = []
    for i in range(1, n + 1):
        m = (lab == i) & solid
        if m.sum() < 12:
            continue
        rgb = a[..., :3][m].mean(axis=0)
        out.append({"mask": m, "kind": "ichor" if rgb[0] > rgb[1] * 1.05 else "glowcap"})
    return out


def light_texture(mask: np.ndarray, kind: str) -> tuple[Image.Image, tuple[int, int]]:
    """A banded, dithered distance-field light round `mask` (bool, host pixels). Returns (image, (x0, y0) of its top-left in the mask's frame)."""
    bands = KINDS[kind]
    reach = int(bands[-1][0]) + 4
    ys, xs = np.nonzero(mask)
    x0 = int(xs.min()) - reach - PAD
    y0 = int(ys.min()) - reach - PAD
    x1 = int(xs.max()) + reach + PAD + 1
    y1 = int(ys.max()) + reach + PAD + 1
    w = x1 - x0 + ((x1 - x0) & 1)  # even: the light's centre sits on a pixel corner (whole-pixel placement)
    h = y1 - y0 + ((y1 - y0) & 1)
    m = np.zeros((h, w), dtype=bool)
    m[ys - y0, xs - x0] = True
    dist = ndimage.distance_transform_edt(~m)
    yy, xx = np.mgrid[0:h, 0:w]
    bay = (BAYER[yy & 3, xx & 3] + 0.5) / 16.0
    level = np.zeros((h, w))
    edges = [b[0] for b in bands]
    levels = [b[1] for b in bands]
    for k in range(len(bands) - 1, -1, -1):  # outermost first, inner bands overwrite
        inner = levels[k]
        outer = levels[k + 1] if k + 1 < len(bands) else 0.0
        # inside edge[k] - DITHER: this band; within +-DITHER of the edge: this or the next by the Bayer mask; beyond: the next band
        u = np.clip(0.5 + (edges[k] - dist) / (2.0 * DITHER), 0.0, 1.0)
        lv = np.where(bay < u, inner, outer)
        level = np.where(dist < edges[k] + DITHER, lv, level)
    level[m] = 1.0
    # the host's own pixels are lit by their own drawing, not by the light: keep them at 1 (the picture there is bright already)
    edge_px = np.zeros((h, w), dtype=bool)
    edge_px[:PAD, :] = edge_px[-PAD:, :] = True
    edge_px[:, :PAD] = edge_px[:, -PAD:] = True
    level[edge_px] = 0.0
    v = np.clip(np.round(level * 255), 0, 255).astype(np.uint8)
    rgba = np.stack([v, v, v, np.full_like(v, 255)], axis=-1)
    return Image.fromarray(rgba, "RGBA"), (x0, y0)


def main() -> None:
    prev: dict = {}
    if OUT.exists():
        prev = json.loads(OUT.read_text(encoding="utf-8"))
    TEX_DIR.mkdir(parents=True, exist_ok=True)
    for old in TEX_DIR.glob("*.png"):
        old.unlink()
    chunks: dict[str, list[dict]] = {}
    for p in sorted(CHUNKS.glob("*.tscn")):
        cid = p.stem
        found: list[dict] = []
        for n in parse_tscn(p):
            tex = ROOT / n["tex"]
            emit = tex if n["tex"].endswith("_emit.png") else tex.with_name(tex.stem + "_emit.png")
            if not emit.exists():
                continue
            im = Image.open(emit)
            if n["flip"]:
                im = im.transpose(Image.FLIP_LEFT_RIGHT)
            for c in clusters(im):
                ys, xs = np.nonzero(c["mask"])
                cx = n["pos"][0] + float(xs.mean())
                cy = n["pos"][1] + float(ys.mean())
                if any(abs(f["cx"] - cx) < 6 and abs(f["cy"] - cy) < 6 for f in found):
                    continue  # the Play sprite and its PlayEmit sprite name the same cluster
                img, (x0, y0) = light_texture(c["mask"], c["kind"])
                name = f"{cid}_{len(found)}.png"
                img.save(TEX_DIR / name)
                # the light's centre in chunk px = the texture's centre
                lx = n["pos"][0] + x0 + img.width / 2
                ly = n["pos"][1] + y0 + img.height / 2
                found.append({"x": int(round(lx)), "y": int(round(ly)), "kind": c["kind"], "tex": "res://art/arenas/forest/light/" + name,
                              "cx": cx, "cy": cy, "from": n["name"], "w": img.width, "h": img.height})
        seen_x: list[float] = []
        for n in parse_tscn(p):  # a canopy shaft's foot: the light the sun leaves on the floor (one per pair of shaft sprites)
            if not n["name"].startswith("Shaft") or not re.search(r"/s\d_shaft\d", n["tex"]):
                continue
            a = np.array(Image.open(ROOT / n["tex"]).convert("RGBA"))
            band = a[-24:, :, 3] > 0
            if not band.any():
                continue
            xs = np.nonzero(band)[1]
            fx = n["pos"][0] + float(xs.mean())
            if any(abs(fx - s) < 12 for s in seen_x):
                continue
            seen_x.append(fx)
            found.append({"x": int(round(fx)), "y": int(round(n["pos"][1] + a.shape[0] - 10)), "kind": "shaft",
                          "r": int(max(40, (xs.max() - xs.min() + 1) * 0.8)), "from": n["name"]})
        if found:
            chunks[cid] = found
    out = {
        "_about": "Run 36 L: light anchors per chunk in chunk pixels (tools/r36/l_find_glows.py writes `chunks`; `extra` is hand-made and kept). "
                  "x, y = the light texture's centre (whole pixels); DarkGlow reads it. kind -> data/config.json r36l.kinds.",
        "chunks": chunks,
        "extra": prev.get("extra", {}),
    }
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(json.dumps(out, indent=1), encoding="utf-8")
    for cid, v in chunks.items():
        print(cid, [(a["kind"], a["x"], a["y"], a.get("w", a.get("r"))) for a in v])


if __name__ == "__main__":
    main()
