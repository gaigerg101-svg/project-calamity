#!/usr/bin/env python3
"""Run 19 lane B: the ride down's drawings, from PixelLab raws (assets/wip/r19b/ride/) to game strips (assets/cutscenes/ride/).

  python -I tools/r19b/ride_assets.py

* desire_fly.png  (160x160 cells): its true form in level flight, one full wingbeat: wings up -> down (6 in-betweens) -> up (5).
  Text-only prompts with its OWN drawings as references (hover_0, dive_0 of assets/bosses/desire_true); snapped to that sheet's colours.
* desire_fold.png (160x160): wings fold back and it tips into the dive (ends on its own dive_0).
* hero_ride_a.png / hero_ride_b.png (64x64 x 6): HIS two riding keys (Morcant 8c417f07 -> create_character_state -> transfer_outfit to
  the idle costume -> snap_hero), with SECONDARY MOTION baked in whole pixels: the coat tails and the hair behind his head ripple in the
  wind (a travelling wave, stronger toward the tips, 1-3 px), the body never moves.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "pixellab"))
from pl_common import hard_alpha, snap_hero, keep_largest_blob  # noqa: E402

RAW = ROOT / "assets" / "wip" / "r19b" / "ride"
OUT = ROOT / "assets" / "cutscenes" / "ride"
TRUE_PNG = ROOT / "assets" / "bosses" / "desire_true" / "desire.png"


def load(p: Path) -> np.ndarray:
    return np.array(Image.open(p).convert("RGBA"))


def sheet_palette() -> np.ndarray:
    a = load(TRUE_PNG)
    op = a[..., 3] > 127
    cols, counts = np.unique(a[op][:, :3], axis=0, return_counts=True)
    return cols[counts >= 8].astype(np.int32)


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
    print(path.relative_to(ROOT), len(frames), "x", w, h)


def ripple(key: np.ndarray, n: int = 6, amp_tail: float = 2.4, amp_hair: float = 1.2) -> list[np.ndarray]:
    """The coat tails (left of his rearmost boot, above the boots) and the hair behind his head (top rows, left of the head's middle)
    ripple: each column of those pixels moves up or down a whole number of px, a wave that travels toward the tips."""
    op = key[..., 3] == 255
    ys, xs = np.nonzero(op)
    top, bot = ys.min(), ys.max()
    feet = op[bot - 6:bot + 1]
    xc = int(np.nonzero(feet.any(0))[0].min()) - 1  # left of the rear boot: the coat's tail
    head_rows = slice(top, top + 11)
    hx = np.nonzero(op[head_rows].any(0))[0]
    hmid = int((hx.min() + hx.max()) // 2)
    out = []
    for k in range(n):
        f = np.zeros_like(key)
        ph = 2.0 * np.pi * k / n
        moved = np.zeros(op.shape, bool)
        for x in range(key.shape[1]):
            col = op[:, x]
            if not col.any():
                continue
            ysx = np.nonzero(col)[0]
            # tail pixels: x < xc and above the boots
            tail = (x < xc) & (ysx < bot - 6)
            hair = (ysx < top + 11) & (x < hmid - 1)
            w_t = np.clip((xc - x) / 14.0, 0.0, 1.0)
            w_h = np.clip((hmid - 1 - x) / 6.0, 0.0, 1.0)
            dt = int(round(amp_tail * w_t * np.sin(ph + x * 0.55)))
            dh = int(round(amp_hair * w_h * np.sin(ph * 2 + x * 0.9)))
            for y, is_t, is_h in zip(ysx, tail, hair):
                dy = dt if is_t else (dh if is_h else 0)
                ny = y + dy
                if 0 <= ny < key.shape[0]:
                    if dy != 0 and moved[ny, x]:
                        continue
                    f[ny, x] = key[y, x]
                    moved[ny, x] = True
        out.append(f)
    return out


def face(f: np.ndarray) -> tuple[int, int]:
    """Its face: the rightmost column of its pale lavender hair, and the hair's mean row there (the head, flying right)."""
    rgb = f[..., :3].astype(int)
    m = (f[..., 3] > 127) & (rgb[..., 2] >= rgb[..., 0] - 5) & (rgb[..., 2] > 150) & (rgb[..., 0] > 140)
    ys, xs = np.nonzero(m)
    xr = int(xs.max())
    return xr, int(round(ys[xs >= xr - 6].mean()))


SEAT = (-36, 16)  ## his feet (the riding drawings' anchor) from its face: on its shoulders behind its head, his fists in its hair


def seats(frames: list[np.ndarray]) -> list[list[int]]:
    out = []
    for f in frames:
        fx, fy = face(f)
        out.append([fx + SEAT[0], fy + SEAT[1]])
    # a face found far below the last one (its hair hanging in the fold) is a miss: hold the last seat there
    for i in range(1, len(out)):
        if abs(out[i][1] - out[i - 1][1]) > 14:
            out[i] = list(out[i - 1])
    return out


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    pal = sheet_palette()
    fly = [load(RAW / f"beatdn_{i}.png") for i in range(7)] + [load(RAW / f"beatup_{i}.png") for i in range(1, 6)]
    fly = [keep_largest_blob(snap_to(f, pal), grow=2)[0] for f in fly]
    strip(fly, OUT / "desire_fly.png")
    if (RAW / "fold_6.png").exists():
        fold = [load(RAW / f"fold_{i}.png") for i in range(7)]
        fold = [keep_largest_blob(snap_to(f, pal), grow=2)[0] for f in fold]
        strip(fold, OUT / "desire_fold.png")
    ia = load(ROOT / "assets" / "approved" / "hero_pl" / "idle.png")
    cols, counts = np.unique(ia[ia[..., 3] > 127][:, :3], axis=0, return_counts=True)
    hero_pal = cols[counts >= 4].astype(np.int32)
    # the dive: its own true-form dive drawings (36-39), cropped like the fold's target so the fold runs into them
    tp = load(TRUE_PNG)
    d0 = tp[0:168, 0:176]
    cell = (176, 168)
    cols = tp.shape[1] // cell[0]
    def tcell(i: int) -> np.ndarray:
        return tp[(i // cols) * cell[1]:(i // cols + 1) * cell[1], (i % cols) * cell[0]:(i % cols + 1) * cell[0]]
    c0 = tcell(36)
    ys, xs = np.nonzero(c0[..., 3] > 127)
    cx, cy = (xs.min() + xs.max() + 1) // 2, (ys.min() + ys.max() + 1) // 2
    dive = []
    for i in (36, 37, 38, 39):
        big = np.zeros((cell[1] + 160, cell[0] + 160, 4), np.uint8)
        big[80:80 + cell[1], 80:80 + cell[0]] = tcell(i)
        dive.append(big[cy:cy + 160, cx:cx + 160])
    strip(dive, OUT / "desire_dive.png")
    meta = {"cell": [160, 160], "seat_from_face": list(SEAT),
            "fly": seats(fly), "fold": seats(fold) if (RAW / "fold_6.png").exists() else [], "dive": [list(seats(fold)[-1]) for _ in dive] if (RAW / "fold_6.png").exists() else seats(dive)}  # the fold ends on dive_0 in this crop: its seat holds
    (OUT / "ride.json").write_text(json.dumps(meta, indent=1), encoding="utf-8")
    for name, raw in (("a", "keyc_0.png"), ("b", "keyc_1.png")):
        key = snap_to(load(RAW / raw), hero_pal)  # his own idle drawings' colours (snap_hero's cloth ramp flattened the costume grey)
        key = keep_largest_blob(key, grow=1)[0]
        strip(ripple(key), OUT / f"hero_ride_{name}.png")


if __name__ == "__main__":
    main()
