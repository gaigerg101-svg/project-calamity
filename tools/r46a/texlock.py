"""Run 46 lane A: the texture-lock experiment (lead-approved on ONE clip, the pounce).

The generators redraw the rosettes on every drawing (neighbour colour change 50-65 % inside the shared silhouette), which can read as fur
boil at 60 Hz. Texture lock keeps each drawing's silhouette and pose, and copies the previous (already locked) drawing's pixels into every
8x8 block whose STRUCTURE did not change (block-matched within +-6 px on blurred luminance): spots that only boiled stay put, parts that
really moved keep their new drawing. Alpha is never changed (the silhouette is the generator's), the outline is re-drawn after.

  python tools/r46a/texlock.py <clip.png> <out.png> [--cell=256x176] [--thr=10]
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import clean as C  # noqa: E402

B = 8
S = 6


def _lum(a: np.ndarray) -> np.ndarray:
    l = a[..., 0] * 0.299 + a[..., 1] * 0.587 + a[..., 2] * 0.114
    l = np.where(a[..., 3] > 0, l, 0.0)
    p = np.pad(l, 1, mode="edge")
    h, w = l.shape
    return sum(p[1 + dy:1 + dy + h, 1 + dx:1 + dx + w] for dy in (-1, 0, 1) for dx in (-1, 0, 1)) / 9.0


def lock(frames: list[np.ndarray], thr: float = 10.0) -> tuple[list[np.ndarray], float]:
    out = [frames[0].copy()]
    locked = 0
    total = 0
    for f in frames[1:]:
        prev = out[-1]
        lp, lf = _lum(prev), _lum(f)
        g = f.copy()
        h, w = f.shape[:2]
        mf = f[..., 3] > 0
        mp = prev[..., 3] > 0
        for y0 in range(0, h, B):
            for x0 in range(0, w, B):
                blk = mf[y0:y0 + B, x0:x0 + B]
                if blk.sum() < 12:
                    continue
                total += 1
                best, bd = 1e9, (0, 0)
                for dy in range(-S, S + 1):
                    for dx in range(-S, S + 1):
                        ys, xs = y0 + dy, x0 + dx
                        if ys < 0 or xs < 0 or ys + B > h or xs + B > w:
                            continue
                        pm = mp[ys:ys + B, xs:xs + B]
                        both = blk & pm
                        if both.sum() < blk.sum() * 0.9:
                            continue
                        e = float(np.abs(lf[y0:y0 + B, x0:x0 + B] - lp[ys:ys + B, xs:xs + B])[both].mean())
                        if e < best:
                            best, bd = e, (dy, dx)
                if best < thr:
                    dy, dx = bd
                    src = prev[y0 + dy:y0 + dy + B, x0 + dx:x0 + dx + B]
                    both = blk & (src[..., 3] > 0)
                    gb = g[y0:y0 + B, x0:x0 + B]
                    gb[both, :3] = src[both, :3]
                    locked += 1
        out.append(C.outline_pass(g))
    return out, locked / max(1, total)


def inside_change(frames: list[np.ndarray]) -> float:
    vals = []
    for a, b in zip(frames, frames[1:]):
        best = 1.0
        for dy in range(-4, 5):
            for dx in range(-4, 5):
                bb = np.roll(np.roll(b, dy, 0), dx, 1)
                both = (a[..., 3] > 0) & (bb[..., 3] > 0)
                if both.sum() < 100:
                    continue
                ch = (np.abs(a[..., :3].astype(int) - bb[..., :3].astype(int)).sum(-1) > 0) & both
                best = min(best, ch.sum() / both.sum())
        vals.append(best)
    return float(np.median(vals))


if __name__ == "__main__":
    opts = dict(a[2:].split("=", 1) for a in sys.argv[3:] if a.startswith("--"))
    cw, ch = (int(v) for v in opts.get("cell", "256x176").split("x"))
    im = np.array(Image.open(sys.argv[1]).convert("RGBA"))
    n = im.shape[1] // cw
    fr = [im[:, i * cw:(i + 1) * cw] for i in range(n)]
    lk, share = lock(fr, float(opts.get("thr", "10")))
    strip = np.concatenate(lk, axis=1)
    Image.fromarray(strip).save(sys.argv[2])
    print(f"blocks locked {share:.0%}; inside colour change median before {inside_change(fr):.2f} after {inside_change(lk):.2f}")
