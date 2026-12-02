"""Run 42 lane E: shared helpers for the three new enemies' sheets (and the Eye's poses).
One PixelLab drawing per enemy (assets/wip/r42e/<name>_src.png), the clips made from it by pixel moves (shift / row stretch / shear / recolour / dither fade),
palette-snapped, alpha 0/255, packed one row per clip. Every clip's fps is >= 5 (no drawing held > 12 ticks)."""
from __future__ import annotations

import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools", "r37"))
sys.path.insert(0, os.path.join(ROOT, "tools", "boss_art"))
from e_enemy_art import shift, shift_rows, move_mask, shear, lum, recolor, fade, dilate, CYAN_RED, KEEP  # noqa: E402,F401
from e_leopard_art import snap_keep, de_gold, snap_to_palette  # noqa: E402,F401

WIP = os.path.join(ROOT, "assets", "wip", "r42e")
PROOF = os.path.join(ROOT, "proofs", "r42", "e")
RED_RAMP = [tuple(c) for c in CYAN_RED]  # 5a1e2e, e0314a, ff5a5a, ffc890 (the danger ramp: crimson, never gold)


def load_src(name: str, mirror: bool = False) -> np.ndarray:
    im = Image.open(os.path.join(WIP, name + "_src.png")).convert("RGBA")
    if mirror:
        im = im.transpose(Image.FLIP_LEFT_RIGHT)
    a = np.array(im)
    a[a[..., 3] < 128] = 0
    a[a[..., 3] >= 128, 3] = 255
    return a


def place(a: np.ndarray, cell: tuple[int, int], at: tuple[int, int]) -> np.ndarray:
    out = np.zeros((cell[1], cell[0], 4), np.uint8)
    h, w = a.shape[:2]
    out[at[1]:at[1] + h, at[0]:at[0] + w] = a
    return out


def warm_mask(a: np.ndarray) -> np.ndarray:
    """The Ichor glow: orange / amber / flame / dark-red pixels (brown bark has r - b < 60)."""
    r, g, b = a[..., 0].astype(int), a[..., 1].astype(int), a[..., 2].astype(int)
    return (a[..., 3] > 0) & ((r - b) > 60) & (r >= g)


def to_red(a: np.ndarray, mask: np.ndarray, level: int = 2) -> np.ndarray:
    """The tell: the masked warm pixels go crimson by their own light (dark -> 5a1e2e, mid -> e0314a, light -> ff5a5a; level 3 the brightest -> pale hot)."""
    out = a.copy()
    ys, xs = np.nonzero(mask)
    if len(ys) == 0:
        return out
    L = lum(a)
    lo, hi = float(L[mask].min()), float(L[mask].max())
    for y, x in zip(ys, xs):
        k = (L[y, x] - lo) / max(hi - lo, 1.0)
        i = 0 if k < 0.25 else (1 if k < 0.6 else (2 if (k < 0.92 or level < 3) else 3))
        out[y, x, :3] = RED_RAMP[i]
    return out


def dim(a: np.ndarray, mask: np.ndarray, f: float = 0.74) -> np.ndarray:
    out = a.copy()
    out[mask, :3] = np.round(a[mask, :3].astype(float) * f).astype(np.uint8)
    return out


def stretch(a: np.ndarray, y0: int, k: int, tile: int = 4) -> np.ndarray:
    """The rows above y0 move up by k (k > 0: the gap is filled by repeating the `tile` rows just above y0) or down by |k| (k < 0: those rows are deleted).
    Whole rows, whole pixels: a column of bark that grows, never a scale."""
    if k == 0:
        return a.copy()
    h = a.shape[0]
    out = np.zeros_like(a)
    if k > 0:
        out[:y0 - k] = a[k:y0]
        out[y0:] = a[y0:]
        for i in range(k):
            out[y0 - k + i] = a[y0 - tile + (i % tile)]
        # the part that moved up keeps its rows; the gap rows [y0-k, y0) are the tile
        out[:y0 - k] = a[k:y0] if False else out[:y0 - k]
        return _stretch_up(a, y0, k, tile)
    n = -k
    out[:y0] = 0
    out[n:y0] = a[:y0 - n]
    out[y0:] = a[y0:]
    return out


def _stretch_up(a: np.ndarray, y0: int, k: int, tile: int) -> np.ndarray:
    out = np.zeros_like(a)
    # rows [0, y0-tile) move up by k; rows [y0-tile, y0) are repeated to fill; rows >= y0 stay
    out[:y0 - tile - k] = a[k:y0 - tile]  # top rows moved up
    # the tile region plus the k gap rows = tile + k rows, filled by cycling the tile
    for i in range(tile + k):
        out[y0 - tile - k + i] = a[y0 - tile + (i % tile)]
    out[y0:] = a[y0:]
    return out


def pack(eid: str, out_dir: str, cell: tuple[int, int], anchor: tuple[int, int], clips: list, proof: str, keep=None, bg=(28, 36, 64), about: str = "") -> None:
    """clips = [(name, [np frames], {"fps": n, "loop": bool})]. Writes <out_dir>/<eid>.png + .json and the 3x contact sheet proof (labelled)."""
    keep = keep if keep is not None else KEEP
    cw, ch = cell
    rows = len(clips)
    wmax = max(len(c[1]) for c in clips)
    sheet = Image.new("RGBA", (wmax * cw, rows * ch), (0, 0, 0, 0))
    meta: dict = {"cell": [cw, ch], "anchor": list(anchor), "clips": {}, "_about": about}
    for r, (name, frames, opt) in enumerate(clips):
        assert int(opt["fps"]) >= 5, "%s/%s: fps %s holds a drawing > 12 ticks" % (eid, name, opt["fps"])
        for i, f in enumerate(frames):
            im = snap_keep(Image.fromarray(f, "RGBA"), keep)
            im = de_gold(im)
            sheet.alpha_composite(im, (i * cw, r * ch))
        meta["clips"][name] = {"row": r, "frames": len(frames), "fps": int(opt["fps"]), "loop": bool(opt["loop"])}
    os.makedirs(out_dir, exist_ok=True)
    sheet.save(os.path.join(out_dir, eid + ".png"))
    with open(os.path.join(out_dir, eid + ".json"), "w", newline="\n") as fh:
        json.dump(meta, fh, indent=1)
    contact(sheet, clips, cell, anchor, os.path.join(PROOF, proof), bg)
    print("wrote", out_dir, sheet.size, [(c[0], len(c[1])) for c in clips])


def contact(sheet: Image.Image, clips: list, cell: tuple[int, int], anchor: tuple[int, int], path: str, bg=(28, 36, 64), sc: int = 3) -> None:
    cw, ch = cell
    pad = 14
    wmax = max(len(c[1]) for c in clips)
    big = Image.new("RGBA", (wmax * cw * sc + 8, len(clips) * (ch * sc + pad) + 4), bg + (255,))
    d = ImageDraw.Draw(big)
    for r, (name, frames, opt) in enumerate(clips):
        y0 = r * (ch * sc + pad) + pad
        d.text((4, y0 - 12), "%s  %d f @ %d fps (%d ticks a drawing)%s" % (name, len(frames), opt["fps"], round(60 / opt["fps"]), "  loop" if opt["loop"] else ""), fill=(255, 255, 255, 255))
        for i in range(len(frames)):
            cellim = sheet.crop((i * cw, r * ch, (i + 1) * cw, (r + 1) * ch)).resize((cw * sc, ch * sc), Image.NEAREST)
            big.alpha_composite(cellim, (4 + i * cw * sc, y0))
            d.rectangle([4 + i * cw * sc, y0, 4 + (i + 1) * cw * sc - 1, y0 + ch * sc - 1], outline=(255, 255, 255, 40))
            d.line([(4 + i * cw * sc + anchor[0] * sc, y0 + anchor[1] * sc), (4 + i * cw * sc + anchor[0] * sc + 6, y0 + anchor[1] * sc)], fill=(0, 255, 255, 200))
            d.text((6 + i * cw * sc, y0 + 2), str(i), fill=(255, 255, 255, 255))
    os.makedirs(os.path.dirname(path), exist_ok=True)
    big.save(path)
