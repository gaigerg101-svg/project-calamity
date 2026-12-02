"""Run 46 lane A: the boil watch. Per clip: the median share of pixels inside the shared silhouette (best +-4 px shift) whose colour changed
between neighbouring drawings (lower = the rosettes stay put; a still body part that changes colour = boil).
  python tools/r46a/boil.py [<clip> ...]"""
import json, sys
from pathlib import Path
import numpy as np
from PIL import Image
DIR = Path(__file__).resolve().parents[2] / "assets/bosses/rimefang_r46"
def change(a, b):
    best = 1.0
    for dy in range(-4, 5):
        for dx in range(-4, 5):
            bb = np.roll(np.roll(b, dy, 0), dx, 1)
            both = (a[..., 3] > 0) & (bb[..., 3] > 0)
            if both.sum() < 100:
                continue
            ch = (np.abs(a[..., :3].astype(int) - bb[..., :3].astype(int)).sum(-1) > 0) & both
            best = min(best, ch.sum() / both.sum())
    return best
names = sys.argv[1:] or sorted(p.stem for p in DIR.glob("*.json") if not p.stem.endswith(("_red", "_gold")))
rows = []
for n in names:
    d = json.loads((DIR / f"{n}.json").read_text()); cw = d["cell"][0]
    a = np.array(Image.open(DIR / f"{n}.png").convert("RGBA")); fr = [a[:, i * cw:(i + 1) * cw] for i in range(d["frames"])]
    v = [change(x, y) for x, y in zip(fr, fr[1:])]
    rows.append((float(np.median(v)), n, float(min(v)), float(max(v))))
for med, n, lo, hi in sorted(rows):
    print(f"{n:10s} inside-colour change median {med:.2f}  min {lo:.2f}  max {hi:.2f}")
