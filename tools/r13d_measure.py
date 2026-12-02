#!/usr/bin/env python3
"""Run 13 lane D: glow numbers from a pair of stills of the same paused frame (glow on / glow off).
python tools/r13d_measure.py <tag> <name> [...]: pixels the glow changed, how far it reaches past the lit source, its added light."""
import sys
from pathlib import Path
import numpy as np
from PIL import Image
D = Path(__file__).resolve().parent.parent / "proofs/r13/d"
def load(p): return np.asarray(Image.open(p).convert("RGB")).astype(np.float32)
tag = sys.argv[1]
for name in sys.argv[2:]:
    on, off = load(D / f"{tag}_{name}_on.png"), load(D / f"{tag}_{name}_off.png")
    d = (on - off).max(axis=2)
    d[:60] = 0  # the HUD and its toasts
    changed = d >= 3
    print(f"{tag} {name}: changed px {int(changed.sum())}, added mean {float(d[changed].mean()) if changed.any() else 0:.1f}/255, peak {float(d.max()):.0f}/255, total {float(np.clip(d,0,None).sum()):.0f}")


def ring(tag, name, cx=300, cy=304, r0=14, r1=56):
    """Mean brightness (0-255) of the wall in a ring round him: the pool he throws."""
    a = load(D / f"{tag}_{name}_on.png").mean(axis=2)
    yy, xx = np.mgrid[0:a.shape[0], 0:a.shape[1]]
    d = np.hypot(xx - cx, yy - cy)
    return float(a[(d >= r0) & (d <= r1) & (yy < 318)].mean())


def clarity(tag, name):
    """His pixels = where the frame with him differs from the frame without him. Returns his median and 90th-percentile brightness, the ring round him
    (2-10 px), his contrast against it, and how many screen pixels outside him are brighter than his median (lower = he reads first)."""
    on, off = load(D / f"{tag}_{name}_on.png"), load(D / f"{tag}_{name}_off.png")
    lum = lambda a: 0.2126 * a[..., 0] + 0.7152 * a[..., 1] + 0.0722 * a[..., 2]
    m = (np.abs(on - off).max(axis=2) >= 6)
    m[:60] = False
    lo = lum(on)
    hero = lo[m]
    from scipy import ndimage
    ring = ndimage.binary_dilation(m, iterations=10) & ~ndimage.binary_dilation(m, iterations=2)
    bg = lo[ring]
    med, p90, bgm = float(np.median(hero)), float(np.percentile(hero, 90)), float(bg.mean())
    brighter = int(((lo > med) & ~m)[60:].sum())
    return {"px": int(m.sum()), "median": round(med, 1), "p90": round(p90, 1), "ring": round(bgm, 1), "contrast": round(med - bgm, 1), "outshine_px": brighter}


if __name__ == "__main__" and len(sys.argv) > 2 and sys.argv[2].startswith("cl_"):
    for n in sys.argv[2:]:
        print(tag, n, clarity(tag, n))


def edge(tag, name):
    """His outline against what is right outside it: mean brightness of his edge pixels minus the 1-2 px just outside (absolute)."""
    from scipy import ndimage
    on, off = load(D / f"{tag}_{name}_on.png"), load(D / f"{tag}_{name}_off.png")
    lum = lambda a: 0.2126 * a[..., 0] + 0.7152 * a[..., 1] + 0.0722 * a[..., 2]
    m = (np.abs(on - off).max(axis=2) >= 6)
    m[:60] = False
    e = m & ~ndimage.binary_erosion(m)
    o = ndimage.binary_dilation(m, iterations=2) & ~m
    lo = lum(on)
    return round(abs(float(lo[e].mean()) - float(lo[o].mean())), 1)
