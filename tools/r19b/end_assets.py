#!/usr/bin/env python3
"""Run 19 lane B: the endings' hero drawings (assets/cutscenes/end/) and their HAIR MASKS.

  python -I tools/r19b/end_assets.py

* hero_walk.png (64x64 x 8): the slow walk away, head bowed (Morcant 8c417f07 template sad-walk -> transfer_outfit to the idle costume ->
  snapped to the idle drawings' colours).
* hero_stab.png (128x96): the stab: RAISE key, in-betweens, PLUNGE key (from his LongSword state, -> the idle costume).
* hero_idle.png: his own idle (assets/approved/hero_pl/idle.png), copied for the shot.
* <strip>_hair.png: the awakening mask of every drawing in the encoding of game/actors/hero_awaken_rig.gdshader (R = whitening rank x 2,
  G = tone x 60, B = 0; only hair pixels): the kill ending turns his hair white strand by strand by raising the shader's `limit`.
  Hair = the head's dark pixels (no skin, no eye light) in the drawing's top rows; strands = columns, whitened one column at a time in a
  seeded order, each from the crown down.
* end.json: per strip its cell, anchor (feet) and per drawing the eye (its own eye light when it paints one, else the head's front).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "pixellab"))
from pl_common import hard_alpha, keep_largest_blob, srgb_to_oklab  # noqa: E402

RAW = ROOT / "assets" / "wip" / "r19b" / "end"
OUT = ROOT / "assets" / "cutscenes" / "end"
IDLE = ROOT / "assets" / "approved" / "hero_pl" / "idle.png"


def load(p: Path) -> np.ndarray:
    return np.array(Image.open(p).convert("RGBA"))


def idle_palette() -> np.ndarray:
    ia = load(IDLE)
    cols, counts = np.unique(ia[ia[..., 3] > 127][:, :3], axis=0, return_counts=True)
    return cols[counts >= 4].astype(np.int32)


def snap_to(f: np.ndarray, pal: np.ndarray) -> np.ndarray:
    f = hard_alpha(f)
    op = f[..., 3] == 255
    rgb = f[..., :3].astype(np.int32)
    d = ((rgb[..., None, :] - pal[None, None]) ** 2).sum(-1)
    out = np.zeros_like(f)
    out[op, :3] = pal[np.argmin(d, -1)][op]
    out[op, 3] = 255
    return out


def strip(frames: list[np.ndarray], path: Path) -> None:
    h, w = frames[0].shape[:2]
    s = Image.new("RGBA", (w * len(frames), h), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        s.paste(Image.fromarray(f.astype(np.uint8), "RGBA"), (i * w, 0))
    s.save(path)


def warm_light(c: np.ndarray) -> np.ndarray:
    return (c[..., :3].min(-1) >= 170) & (c[..., 0] >= c[..., 1]) & (c[..., 1] >= c[..., 2])


def skin(c: np.ndarray) -> np.ndarray:
    lab = srgb_to_oklab(c[..., :3])
    chroma = np.hypot(lab[..., 1], lab[..., 2])
    return (chroma >= 0.05) & (lab[..., 1] > 0.0)


def hair_mask(f: np.ndarray, seed: int, face_dir: int = 1) -> tuple[np.ndarray, list[int]]:
    op = f[..., 3] == 255
    ys, xs = np.nonzero(op)
    top = ys.min()
    rows = slice(top, top + 10)
    lab = srgb_to_oklab(f[..., :3])
    L = lab[..., 0]
    region = np.zeros_like(op)
    region[rows] = op[rows]
    hair = region & ~skin(f) & ~warm_light(f) & (L < 0.62)
    # the eye: its own light in the head rows, else the head's front pixel at row top+5
    wl = region & warm_light(f)
    if wl.any():
        ey, ex = np.argwhere(wl)[0]
    else:
        r = top + 5
        cols = np.nonzero(op[r])[0]
        ex, ey = (cols.max() - 2 if face_dir > 0 else cols.min() + 2), r
    m = np.zeros(f.shape, np.uint8)
    hc = np.nonzero(hair.any(0))[0]
    rng = np.random.default_rng(seed)
    order = list(hc)
    rng.shuffle(order)
    total = int(hair.sum())
    k = 0
    for ci, x in enumerate(order):
        for y in np.nonzero(hair[:, x])[0]:
            k += 1
            rank = 1 + int(99 * k / max(1, total))
            tone = 0 if L[y, x] > 0.42 else (1 if L[y, x] > 0.3 else 2)
            m[y, x] = (rank * 2, tone * 60, 0, 255)
    return m, [int(ex), int(ey)]


def feet_anchor(frames: list[np.ndarray]) -> list[int]:
    bots = []
    xs_all = []
    for f in frames:
        ys, xs = np.nonzero(f[..., 3] == 255)
        b = ys.max()
        bots.append(b)
        xs_all.append(xs[ys >= b - 1].mean())
    return [int(round(float(np.mean(xs_all)))), int(max(bots))]


def build(name: str, frames: list[np.ndarray], meta: dict, seed: int) -> None:
    strip(frames, OUT / f"{name}.png")
    masks, eyes = [], []
    for i, f in enumerate(frames):
        m, e = hair_mask(f, seed + i)
        masks.append(m)
        eyes.append(e)
    strip(masks, OUT / f"{name}_hair.png")
    h, w = frames[0].shape[:2]
    meta[name] = {"cell": [w, h], "anchor": feet_anchor(frames), "eyes": eyes, "n": len(frames),
                  "hair_px": [int((m[..., 3] > 0).sum()) for m in masks]}
    print(name, len(frames), meta[name]["anchor"], meta[name]["hair_px"])


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    pal = idle_palette()
    meta: dict = {}
    walk = [keep_largest_blob(snap_to(load(RAW / f"walk_c_{i}.png"), pal), grow=1)[0] for i in range(8)]
    build("hero_walk", walk, meta, 1940)
    ia = load(IDLE)
    idle = [ia[:, i * 64:(i + 1) * 64] for i in range(ia.shape[1] // 64)]
    build("hero_idle", idle, meta, 1950)
    stab_files = sorted(RAW.glob("stab_c_*.png"), key=lambda p: int(p.stem.split("_")[-1]))
    if stab_files:
        stab = [keep_largest_blob(snap_to(load(p), pal), grow=1)[0] for p in stab_files]
        build("hero_stab", stab, meta, 1960)
    # Desire lying broken on the shore (create_image_pro with its own drawings as references + a shallow breath, docs/pixellab_log_r19.md)
    if (RAW / "lybr_5.png").exists():
        ta = load(ROOT / "assets" / "bosses" / "desire_true" / "desire.png")
        cols, counts = np.unique(ta[ta[..., 3] > 127][:, :3], axis=0, return_counts=True)
        dpal = cols[counts >= 8].astype(np.int32)
        ly = [keep_largest_blob(snap_to(load(RAW / f"lybr_{i}.png"), dpal), grow=2)[0] for i in range(6)]
        strip(ly, OUT / "desire_lying.png")
        op = ly[0][..., 3] == 255
        ys, xs = np.nonzero(op)
        bottom = int(ys.max())
        meta["desire_lying"] = {"cell": [160, 160], "n": 6, "anchor": [int(round(float(xs.mean()))), bottom],
                                "left": int(xs.min()), "right": int(xs.max())}
        print("desire_lying", meta["desire_lying"])
    # the spare: its shrink toward form A, drawn steps (no scaling): a medium curled form (96) and the smallest (64), its own colours
    SP = ROOT / "assets" / "wip" / "r19b" / "spare"
    if (SP / "small96_3.png").exists():
        ta = load(ROOT / "assets" / "bosses" / "desire_true" / "desire.png")
        cols2, counts2 = np.unique(ta[ta[..., 3] > 127][:, :3], axis=0, return_counts=True)
        dpal2 = cols2[counts2 >= 8].astype(np.int32)
        for name, raw in (("desire_small_a", "small96_3.png"), ("desire_small_b", "small64_9.png")):
            f = keep_largest_blob(snap_to(load(SP / raw), dpal2), grow=2)[0]
            strip([f], OUT / f"{name}.png")
            ys, xs = np.nonzero(f[..., 3] == 255)
            meta[name] = {"cell": [f.shape[1], f.shape[0]], "n": 1, "anchor": [int(round(float(xs.mean()))), int(ys.max())]}
            print(name, meta[name])
    if (SP / "catch_c_0.png").exists():
        build("hero_catch", [keep_largest_blob(snap_to(load(SP / "catch_c_0.png"), pal), grow=1)[0]], meta, 1980)
    (OUT / "end.json").write_bytes(json.dumps(meta, indent=1).encode("utf-8"))


if __name__ == "__main__":
    main()
