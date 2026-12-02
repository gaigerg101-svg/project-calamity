"""Run 43 E: the pop check. For a sheet (png + json): the share of body pixels that change between consecutive drawings of every clip, and from each clip's last drawing to idle's first;
flags a pair above --max (default 0.55): two consecutive drawings from unrelated sources pop (the Run 42 way: one drawing per clip, rest-pose pixel moves).
usage: python tools/r43e/pop.py <sheet.png> [--max=0.55]"""
import sys, json
import numpy as np
from PIL import Image
png = sys.argv[1]
mx = 0.55  # 1 - IoU > 0.55 = the silhouettes share under 45 %
for a in sys.argv[2:]:
    if a.startswith("--max="):
        mx = float(a[6:])
js = json.load(open(png[:-4] + ".json"))
cw, ch = js["cell"]
sh = np.array(Image.open(png).convert("RGBA"))
def fr(row, i):
    return sh[row * ch:(row + 1) * ch, i * cw:(i + 1) * cw]
def diff(a, b):
    """1 - the best silhouette overlap (IoU) of two drawings over a +-3 px shift (a limb that swings changes the shape, a drawing from another source changes the whole body: those read < 0.45 IoU)."""
    ma, mb = a[..., 3] > 0, b[..., 3] > 0
    best = 0.0
    for dy in range(-3, 4):
        for dx in range(-3, 4):
            mbs = np.roll(np.roll(mb, dy, 0), dx, 1)
            u = (ma | mbs).sum()
            if u:
                best = max(best, float((ma & mbs).sum()) / float(u))
    return 1.0 - best


worst = 0.0
bad = []
for name, c in js["clips"].items():
    n = c["frames"]
    ds = [diff(fr(c["row"], i), fr(c["row"], i + 1)) for i in range(n - 1)]
    if c.get("loop") and n > 1:
        ds.append(diff(fr(c["row"], n - 1), fr(c["row"], 0)))
    m = max(ds) if ds else 0.0
    worst = max(worst, m)
    if m > mx:
        bad.append((name, round(m, 2)))
    print("%-7s %d f  max consecutive change %.2f  %s" % (name, n, m, " ".join("%.2f" % d for d in ds)))
idle = js["clips"]["idle"]
for name, c in js["clips"].items():
    if name in ("idle", "death"):
        continue
    d = diff(fr(c["row"], c["frames"] - 1), fr(idle["row"], 0))
    print("%-7s last -> idle first: %.2f" % (name, d))
print("POP CHECK worst %.2f, flagged %s" % (worst, bad if bad else "none"))
