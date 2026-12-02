"""Run 43 A, N2: ONE far landmark for S5: a half-buried arch bridge on a far crest (PixelLab create_image_pro 128x96, style = our far ridge, palette = the far dusk blues; kept: n2a_0, the cut silhouette in
art/wip/r43a/far/arch_a.png) with a short line of wind poles (n2c_3's dark pixels). The silhouette is HAZED to the far band's values: a body one step darker than the ridge, a pale rim on its top edges,
so it reads against the sky above the crest and against the ridge below it. Placed on the highest crest near band x 760 (visible while the camera is at world x ~ 900-6000: S4's end and most of S5).
  python tools/r43a/far_arch.py        (reads art/arenas/snow/ridge/far_r41.png, writes far_r43.png and points layers_r41.json at it)"""
from __future__ import annotations

import json
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
BAND = ROOT / "art" / "arenas" / "snow" / "ridge"
NAVY = {i: tuple(int(h[k:k + 2], 16) for k in (1, 3, 5)) for i, h in enumerate(("#0d1024", "#131833", "#1a2142", "#222b54", "#2c3764", "#394572", "#4a577f", "#5e6a90", "#767f9e"))}


def tone(sprite: np.ndarray) -> np.ndarray:
    """the sprite's dark pixels -> the hazed far values: darkest -> #2c3764, mid -> #394572; a pixel with air above it -> the pale rim #5e6a90 (a 1 px crown on every top edge)."""
    out = sprite.copy()
    al = sprite[..., 3] > 0
    luma = 0.299 * sprite[..., 0] + 0.587 * sprite[..., 1] + 0.114 * sprite[..., 2]
    body = np.where(luma < 30, 4, 5)
    for i in range(sprite.shape[0]):
        for j in range(sprite.shape[1]):
            if al[i, j]:
                out[i, j, :3] = NAVY[int(body[i, j])]
    up = np.zeros_like(al)
    up[1:] = al[:-1]
    rim = al & ~up
    out[rim, :3] = NAVY[7]
    return out


def place(band: np.ndarray, sprite: np.ndarray, cx: int, sink: int) -> tuple[int, int]:
    h, w = sprite.shape[:2]
    x0 = cx - w // 2
    cols = band[:, x0:x0 + w, 3] > 0
    tops = np.array([int(np.argmax(cols[:, k])) if cols[:, k].any() else band.shape[0] for k in range(w)])
    ref = int(np.percentile(tops, 20))  # the crest under the sprite
    y0 = ref + sink - h
    for i in range(h):
        for j in range(w):
            if sprite[i, j, 3] > 0 and 0 <= y0 + i < band.shape[0]:
                band[y0 + i, x0 + j] = sprite[i, j]
    return x0, y0


def main() -> int:
    band = np.array(Image.open(BAND / "far_r41.png").convert("RGBA"))
    arch = tone(np.array(Image.open(ROOT / "art" / "wip" / "r43a" / "far" / "arch_a.png").convert("RGBA")))
    poles = tone(np.array(Image.open(ROOT / "art" / "wip" / "r43a" / "far" / "arch_poles.png").convert("RGBA")))
    # the highest crest within band x 700-860
    cols = band[:, 700:860, 3] > 0
    tops = np.array([int(np.argmax(cols[:, k])) if cols[:, k].any() else 999 for k in range(cols.shape[1])])
    cx = 700 + int(np.argmin(tops))
    pos = place(band, arch, cx, 12)
    pos2 = place(band, poles, cx + 78, 6)
    Image.fromarray(band).save(BAND / "far_r43.png", optimize=True)
    lj = BAND / "layers_r41.json"
    d = json.loads(lj.read_text(encoding="utf-8"))
    for L in d["layers"]:
        if L["id"] == "far":
            L["path"] = "res://art/arenas/snow/ridge/far_r43.png"
    lj.write_text(json.dumps(d, indent=1), encoding="utf-8")
    print("far arch at band", pos, "poles", pos2, "crest x", cx)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
