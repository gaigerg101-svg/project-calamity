"""Run 29 W: the hero's value separation with his DRAWN rect (frames.json "hero_rect", tools/r29/w_hero_px.gd): his pixels = colours in his
rect never found in the 32 px ring around the rect (the checks' rule, but the ring never holds his own cloak or blade). |median luma| hero vs
ring; prints the per-frame numbers and the share >= 25.  python tools/r29/w_value.py <frames dir> [...]"""
import json, sys
from pathlib import Path
import numpy as np
from PIL import Image


def luma(a):
    return 0.299 * a[..., 0] + 0.587 * a[..., 1] + 0.114 * a[..., 2]


def sep(img, rect):
    h, w = img.shape[:2]
    x0, y0, x1, y1 = rect
    x0, y0, x1, y1 = max(0, x0), max(0, y0), min(w, x1), min(h, y1)
    if x1 - x0 < 4 or y1 - y0 < 4:
        return None
    rx0, ry0, rx1, ry1 = max(0, x0 - 32), max(0, y0 - 32), min(w, x1 + 32), min(h, y1 + 32)
    p = (img[..., 0].astype(np.int64) << 16) | (img[..., 1].astype(np.int64) << 8) | img[..., 2]
    ring = np.zeros((h, w), bool)
    ring[ry0:ry1, rx0:rx1] = True
    ring[y0:y1, x0:x1] = False
    box = p[y0:y1, x0:x1]
    hero = ~np.isin(box, np.unique(p[ring]))
    if hero.sum() < 40:
        return 0.0
    L = luma(img.astype(np.float32))
    return float(abs(np.median(L[y0:y1, x0:x1][hero]) - np.median(L[ring])))


for d in sys.argv[1:]:
    d = Path(d)
    idx = json.loads((d / "frames.json").read_text(encoding="utf-8"))
    vals = []
    for fr in idx["frames"]:
        if not fr.get("hero_rect"):
            continue
        img = np.asarray(Image.open(d / fr["file"]).convert("RGB"))
        v = sep(img, fr["hero_rect"])
        if v is not None:
            vals.append((fr["file"], round(v, 1)))
    ok = sum(1 for _, v in vals if v >= 25)
    print(f"W VALUE {d}: {ok}/{len(vals)} frames >= 25; median {np.median([v for _, v in vals]):.1f}; low: " + " ".join(f"{f[2:5]}:{v}" for f, v in vals if v < 25))
