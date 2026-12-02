"""Run 46 lane A: pixel deflicker (an experiment against the boil): a pixel whose colour in drawing i differs from drawings i-1 and i+1
while those two agree (an A-B-A flicker of one pixel) takes their colour. Only inside the silhouette all three share (after each
neighbour's best +-4 px shift onto drawing i), so real motion (a change that persists) is untouched; the outline is re-drawn after.
  python tools/r46a/deflicker.py <clip.png> <out.png> --cell=256x176 [--passes=2]
"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image
sys.path.insert(0, str(Path(__file__).resolve().parent))
import clean as C  # noqa: E402


def best_shift(a, b):
    best, bs = 1e9, (0, 0)
    for dy in range(-4, 5):
        for dx in range(-4, 5):
            bb = np.roll(np.roll(b, dy, 0), dx, 1)
            both = (a[..., 3] > 0) & (bb[..., 3] > 0)
            if both.sum() < 100:
                continue
            e = ((np.abs(a[..., :3].astype(int) - bb[..., :3].astype(int)).sum(-1) > 0) & both).sum() / both.sum()
            if e < best:
                best, bs = e, (dy, dx)
    return np.roll(np.roll(b, bs[0], 0), bs[1], 1)


def deflicker(fr, passes=2):
    out = [f.copy() for f in fr]
    for _ in range(passes):
        nxt = [out[0]]
        for i in range(1, len(out) - 1):
            a, b, c = best_shift(out[i], out[i - 1]), out[i], best_shift(out[i], out[i + 1])
            m = (a[..., 3] > 0) & (b[..., 3] > 0) & (c[..., 3] > 0)
            same_ac = (a[..., :3] == c[..., :3]).all(-1)
            diff_b = (a[..., :3] != b[..., :3]).any(-1)
            fix = m & same_ac & diff_b
            g = b.copy()
            g[fix, :3] = a[fix, :3]
            nxt.append(C.outline_pass(g))
        nxt.append(out[-1])
        out = nxt
    return out


if __name__ == "__main__":
    opts = dict(a[2:].split("=", 1) for a in sys.argv[3:] if a.startswith("--"))
    cw, ch = (int(v) for v in opts.get("cell", "256x176").split("x"))
    im = np.array(Image.open(sys.argv[1]).convert("RGBA"))
    n = im.shape[1] // cw
    fr = [im[:, i * cw:(i + 1) * cw] for i in range(n)]
    out = deflicker(fr, int(opts.get("passes", "2")))
    Image.fromarray(np.concatenate(out, axis=1)).save(sys.argv[2])
    print("ok", n)
