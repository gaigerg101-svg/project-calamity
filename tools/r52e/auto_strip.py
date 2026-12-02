"""Run 52 lane E: a per-tick strip of a look_e capture without knowing where the enemy stands: the crop is the bounding box of the pixels that change in many ticks (the enemy's own animation),
widened by a margin and capped. python tools/r52e/auto_strip.py <shots dir> <out png> [--ticks=a:b] [--wrap=n] [--margin=24] [--max=200,130]"""
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image

d = Path(sys.argv[1])
out = Path(sys.argv[2])
opt = {a.split("=", 1)[0][2:]: a.split("=", 1)[1] for a in sys.argv[3:] if a.startswith("--") and "=" in a}
files = sorted(d.glob("tick_*.png"))
t0, t1 = (int(v) for v in opt.get("ticks", f"0:{len(files)}").split(":"))
files = files[t0:t1]
margin = int(opt.get("margin", "24"))
mx, my = (int(v) for v in opt.get("max", "200,130").split(","))
acc = None
prev = None
for p in files[::2]:
    a = np.array(Image.open(p).convert("RGB")).astype(np.int16)
    if prev is not None:
        ch = (np.abs(a - prev).sum(axis=2) > 60).astype(np.int32)
        acc = ch if acc is None else acc + ch
    prev = a
ys, xs = np.where(acc >= 3)
x0, x1, y0, y1 = int(xs.min()), int(xs.max()), int(ys.min()), int(ys.max())
cx, cy = (x0 + x1) // 2, (y0 + y1) // 2
w = min(mx, x1 - x0 + 2 * margin)
h = min(my, y1 - y0 + 2 * margin)
x = max(0, min(640 - w, cx - w // 2))
y = max(0, min(360 - h, cy - h // 2))
wrap = opt.get("wrap", "16")
cmd = [sys.executable, str(Path(__file__).resolve().parents[1] / "r50" / "tick_strip.py"), f"--shots={d}", f"--crop={x},{y},{w},{h}", f"--ticks={t0}:{t1}", f"--wrap={wrap}", f"--out={out}"]
print("crop", x, y, w, h)
subprocess.run(cmd, check=True)
