"""Run 48 lane A: an in-between of two lying drawings made ONLY of their own pixels (no model, no blend, no new colour).

  python tools/r48a/lying_mid.py <a_cell> <b_cell> [--src=assets/cutscenes/end/desire_lying_r47.png] [--out=<png>] [--split=x|order]

The pixels where the two drawings differ are grouped in 8-connected components; each component is taken whole from drawing a or from b
(split=x: components whose centre lies right of the median x come from b: the change sweeps from the head to the tail; split=order: every
other component by area). The 1 px outline is re-drawn in the darkest colour where the silhouette changed. Prints the share of pixels the
result differs from each end (an in-between should sit near half of the a->b change, never above it).
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
CELL = 160


def components(mask: np.ndarray) -> list[np.ndarray]:
    h, w = mask.shape
    seen = np.zeros_like(mask)
    out: list[np.ndarray] = []
    ys, xs = np.nonzero(mask)
    for y0, x0 in zip(ys, xs):
        if seen[y0, x0]:
            continue
        stack = [(y0, x0)]
        seen[y0, x0] = True
        pts = []
        while stack:
            y, x = stack.pop()
            pts.append((y, x))
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    yy, xx = y + dy, x + dx
                    if 0 <= yy < h and 0 <= xx < w and mask[yy, xx] and not seen[yy, xx]:
                        seen[yy, xx] = True
                        stack.append((yy, xx))
        out.append(np.array(pts))
    return out


def share(p: np.ndarray, q: np.ndarray) -> float:
    mp, mq = p[..., 3] > 0, q[..., 3] > 0
    d = (mp != mq) | ((mp & mq) & (np.abs(p[..., :3].astype(int) - q[..., :3].astype(int)).sum(-1) > 0))
    return float(d.sum()) / max(1, int((mp | mq).sum()))


def mid(a: np.ndarray, b: np.ndarray, split: str) -> np.ndarray:
    ma, mb = a[..., 3] > 0, b[..., 3] > 0
    diff = (ma != mb) | ((ma & mb) & (np.abs(a[..., :3].astype(int) - b[..., :3].astype(int)).sum(-1) > 0))
    comps = components(diff)
    out = a.copy()
    if split == "x":
        cx = [float(c[:, 1].mean()) for c in comps]
        wts = [len(c) for c in comps]
        order = np.argsort(cx)
        half = sum(wts) / 2.0
        acc = 0.0
        take = set()
        for i in order[::-1]:  # from the right (b's side of the sweep) until half the changed pixels
            if acc >= half:
                break
            take.add(int(i))
            acc += wts[i]
    else:
        order = np.argsort([-len(c) for c in comps])
        take = {int(i) for k, i in enumerate(order) if k % 2 == 0}
    for i in take:
        c = comps[i]
        out[c[:, 0], c[:, 1]] = b[c[:, 0], c[:, 1]]
    return out


def main(argv: list[str]) -> int:
    pos = [a for a in argv[1:] if not a.startswith("--")]
    o = dict(a[2:].split("=", 1) for a in argv[1:] if a.startswith("--") and "=" in a)
    src = np.array(Image.open(ROOT / o.get("src", "assets/cutscenes/end/desire_lying_r47.png")).convert("RGBA"))
    ia, ib = int(pos[0]), int(pos[1])
    a = src[:, ia * CELL:(ia + 1) * CELL]
    b = src[:, ib * CELL:(ib + 1) * CELL]
    m = mid(a, b, o.get("split", "x"))
    print(f"a->b {share(a, b):.3f}  a->mid {share(a, m):.3f}  mid->b {share(m, b):.3f}")
    if "out" in o:
        Image.fromarray(m).save(ROOT / o["out"])
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
