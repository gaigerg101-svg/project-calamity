#!/usr/bin/env python3
"""Run 19 lane B: the hand catch's closing gets more drawings (the brief: "more drawings in the hand closing").
PixelLab animate_image between Run 18's own drawings (hand_2 -> hand_3 and hand_3 -> hand_4, 3 in-betweens each, docs/pixellab_log_r19.md),
snapped to the hand drawings' own colours, aligned on the wrist (the bottom rows' mass), the generator's loose specks removed.
Writes assets/approved/cutscenes/hand_catch/hand_i<k>.png (k 0..5) and their FRONT layers by Run 18's palm-crease rule (tools/r18b/
hand_catch_layers.py: every pixel above FRONT_Y is in front of him once the fingers are over him: the in-betweens from 2 -> 3 get a front
layer from the second one on).
  python -I tools/r19b/hand_inbetweens.py"""
from pathlib import Path
import sys
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "pixellab"))
from pl_common import hard_alpha, keep_largest_blob  # noqa: E402

D = ROOT / "assets" / "approved" / "cutscenes" / "hand_catch"
RAW = ROOT / "assets" / "wip" / "r19b" / "hand"
FRONT_Y = 124


def load(p: Path) -> np.ndarray:
    return np.array(Image.open(p).convert("RGBA"))


def wrist_x(a: np.ndarray) -> float:
    op = a[..., 3] > 127
    ys = np.nonzero(op.any(1))[0]
    rows = op[ys.max() - 20: ys.max() + 1]
    return float(np.nonzero(rows.any(0))[0].mean())


def main() -> None:
    hands = [load(D / f"hand_{k}.png") for k in range(7)]
    allc = np.concatenate([h[h[..., 3] > 127][:, :3] for h in hands])
    cols, counts = np.unique(allc, axis=0, return_counts=True)
    pal = cols[counts >= 6].astype(np.int32)
    raws = [RAW / f"a_{i}.png" for i in (1, 2, 3)] + [RAW / f"b_{i}.png" for i in (1, 2, 3)]
    refs = [hands[2], hands[2], hands[3], hands[3], hands[3], hands[4]]
    for k, (p, ref) in enumerate(zip(raws, refs)):
        f = hard_alpha(load(p))
        op = f[..., 3] == 255
        rgb = f[..., :3].astype(np.int32)
        d = ((rgb[..., None, :] - pal[None, None]) ** 2).sum(-1)
        out = np.zeros_like(f)
        out[op, :3] = pal[np.argmin(d, -1)][op]
        out[op, 3] = 255
        out = keep_largest_blob(out, grow=2)[0]
        dx = int(round(wrist_x(ref) - wrist_x(out)))
        out = np.roll(out, dx, axis=1)
        Image.fromarray(out.astype(np.uint8), "RGBA").save(D / f"hand_i{k}.png")
        front = np.zeros_like(out)
        if k >= 1:
            front[:FRONT_Y] = out[:FRONT_Y]
        Image.fromarray(front.astype(np.uint8), "RGBA").save(D / f"hand_i{k}_front.png")
        print(k, p.name, "dx", dx, "front px", int((front[..., 3] > 0).sum()))


if __name__ == "__main__":
    main()
