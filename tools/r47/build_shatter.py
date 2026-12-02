"""Run 47 lane A, Block B: the TRUE form's shatter (the kill: it breaks into pale dust) with more dissolve steps (no PixelLab: a dither dissolve).

desire_true's shatter is 6 drawings (shatter_1..6, 5 ticks each): the silhouette dissolves into a dither of its own pixels; the opaque area goes 7674 -> 5900 -> 4681
-> 3138 -> 2091 -> 521, three of those steps are > 30 % (the meter's "scale" pop), and every drawing is held 5 ticks. This writes the same dissolve with the missing steps:
between two key drawings A and B the new drawing keeps A's pixels that B does not have in the order of an 8x8 Bayer rank (the lowest rank goes first), and adds B's pixels
that A does not have, so the area follows a geometric schedule (every step <= -28 %). Every pixel is a pixel of A or B (their colours, alpha 0/255).

  python tools/r47/build_shatter.py [--out=assets/bosses/desire_r47/src]
"""
from __future__ import annotations

import json
import math
import os
import sys
from pathlib import Path

os.environ["R47_ATLAS"] = "true"
import numpy as np  # noqa: E402
from PIL import Image  # noqa: E402

sys.path.insert(0, str(Path(__file__).resolve().parent))
import clean_desire as CD  # noqa: E402

KEYS = [30, 31, 32, 33, 34, 35]
MAX_STEP = 0.72  # smallest allowed area ratio between neighbours (the meter's pop is a > 30 % change)
HOLD_KEY, HOLD_NEW = 3, 2

BAYER = np.array([[0, 32, 8, 40, 2, 34, 10, 42], [48, 16, 56, 24, 50, 18, 58, 26], [12, 44, 4, 36, 14, 46, 6, 38], [60, 28, 52, 20, 62, 30, 54, 22],
                  [3, 35, 11, 43, 1, 33, 9, 41], [51, 19, 59, 27, 49, 17, 57, 25], [15, 47, 7, 39, 13, 45, 5, 37], [63, 31, 55, 23, 61, 29, 53, 21]])


def between(a: np.ndarray, b: np.ndarray, target: float) -> np.ndarray:
    """A drawing between A and B with `target` opaque pixels (A's area >= target >= B's)."""
    ma, mb = a[..., 3] > 0, b[..., 3] > 0
    only_a, only_b = ma & ~mb, mb & ~ma
    da, db = int(only_a.sum()), int(only_b.sum())
    area_a = int(ma.sum())
    s = 0.0 if da == db else min(1.0, max(0.0, (area_a - target) / (da - db)))
    h, w = ma.shape
    yy, xx = np.mgrid[0:h, 0:w]
    rank = BAYER[yy % 8, xx % 8] * 1.0 + ((yy * 7 + xx * 13) % 5) * 0.01  # a fixed tie-break
    out = np.zeros_like(a)
    keep = ma & mb
    out[keep] = a[keep]
    ys, xs = np.where(only_a)  # A's own pixels: the lowest ranks go first
    order = np.argsort(rank[ys, xs], kind="stable")
    n_keep = da - int(round(da * s))
    for i in order[da - n_keep:]:
        out[ys[i], xs[i]] = a[ys[i], xs[i]]
    ys, xs = np.where(only_b)  # B's pixels appear in the same order
    order = np.argsort(rank[ys, xs], kind="stable")
    for i in order[:int(round(db * s))]:
        out[ys[i], xs[i]] = b[ys[i], xs[i]]
    return out


def main(argv: list[str]) -> int:
    o = dict(a[2:].split("=", 1) for a in argv[1:] if a.startswith("--") and "=" in a)
    out_root = Path(o.get("out", str(CD.DEFAULT_OUT)))
    if not out_root.is_absolute():
        out_root = CD.ROOT / out_root
    at = CD.atlas()
    cells = {k: at.cell(k) for k in KEYS}
    area = {k: int((cells[k][..., 3] > 0).sum()) for k in KEYS}
    seq: list[dict] = []
    holds: list[int] = []
    body: list[np.ndarray] = []
    socks: list[dict] = []
    for i, k in enumerate(KEYS):
        seq.append({"ref": k})
        holds.append(HOLD_KEY)
        if i + 1 == len(KEYS):
            break
        k2 = KEYS[i + 1]
        r = area[k2] / area[k]
        steps = max(1, math.ceil(math.log(r) / math.log(MAX_STEP)))
        for j in range(1, steps):
            target = area[k] * (r ** (j / steps))
            d = between(cells[k], cells[k2], target)
            seq.append({"new": len(body)})
            holds.append(HOLD_NEW)
            body.append(d)
            mask = d[..., 3] > 0  # a dust drawing's sockets sit on its own pixels (the nearest opaque one to the key drawing's socket)
            socks.append({n: (list(v) if n == "feet" else CD.snap_on(mask, int(v[0]), int(v[1]))[0]) for n, v in at.sockets(k).items()})
    n = len(body)
    sid = "shatter_dissolve"
    d = out_root / "true" / sid
    d.mkdir(parents=True, exist_ok=True)
    Image.fromarray(np.concatenate(body, 1)).save(d / "frames.png")
    Image.fromarray(np.zeros((CD.CELL[1], CD.CELL[0] * n, 4), np.uint8)).save(d / "glow.png")
    meta = {"id": sid, "clip": "shatter", "form": "true", "cell": list(CD.CELL), "anchor": list(CD.ANCHOR), "n": n, "pin_first": KEYS[0], "pin_last": KEYS[-1],
            "sequence": seq, "holds": holds, "hold_range": None, "sockets": socks, "kind": "motion",
            "source": {"tool": "procedural dither dissolve (no model)", "cleanup": "tools/r47/build_shatter.py", "areas": [int((x[..., 3] > 0).sum()) for x in body]}}
    (d / "seg.json").write_text(json.dumps(meta, separators=(",", ":")), encoding="utf-8")
    CD.write_clip("shatter", "true", [sid], None, False, "motion", out_root)
    print(f"shatter: {n} new, areas {[area[k] for k in KEYS]} + new {meta['source']['areas']}, {sum(holds)} ticks")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
