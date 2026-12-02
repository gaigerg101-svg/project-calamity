"""Run 44 A: prepare PixelLab clip frames for tools/r43l/bake.py (which then snaps them to a palette and writes assets/fx/r44/<kind>/).
usage: python tools/r44a/prep.py <src_dir> <out_dir> [--rect x0,y0,x1,y1] [--warm N] [--frames a,b,..]
  --rect   keep only this box of every frame (the rest transparent; the bake crops to the union box)
  --warm   keep only pixels whose red - blue > N (a flame out of its brazier: the bowl, legs and logs go)
  --ragged N  a fixed ragged top (each column up to N px lower; outer columns lower still), the same in every frame
  --flipv  upside down (falling dots become spray rising off a pool)
  --bright keep only pixels whose r + g + b > N (falling water out of its dark rock)
Every output pixel keeps its source colour; alpha is 0 or 255 (>= 128 kept)."""
import os, sys
import numpy as np
from PIL import Image

src, dst = sys.argv[1], sys.argv[2]
args = sys.argv[3:]
rect, warm, frames, bright, flipv, ragged = None, None, None, None, False, 0
i = 0
while i < len(args):
    if args[i] == "--rect":
        rect = [int(v) for v in args[i + 1].split(",")]; i += 2
    elif args[i] == "--warm":
        warm = int(args[i + 1]); i += 2
    elif args[i] == "--bright":
        bright = int(args[i + 1]); i += 2
    elif args[i] == "--ragged":
        ragged = int(args[i + 1]); i += 2
    elif args[i] == "--flipv":
        flipv = True; i += 1
    elif args[i] == "--frames":
        frames = [int(v) for v in args[i + 1].split(",")]; i += 2
    else:
        raise SystemExit("unknown arg " + args[i])
os.makedirs(dst, exist_ok=True)
names = sorted(f for f in os.listdir(src) if f.endswith(".png") and f[:-4].isdigit())
if frames is not None:
    names = [names[k] for k in frames]
for j, nm in enumerate(names):
    a = np.array(Image.open(os.path.join(src, nm)).convert("RGBA"))
    keep = a[..., 3] >= 128
    if rect is not None:
        m = np.zeros_like(keep)
        x0, y0, x1, y1 = rect
        m[y0:y1, x0:x1] = True
        keep &= m
    if warm is not None:
        keep &= (a[..., 0].astype(np.int32) - a[..., 2].astype(np.int32)) > warm
    if ragged > 0 and rect is not None:  # the same ragged top in every frame: column c starts up to `ragged` px below the rect's top (drip lines, never a straight edge), and the two outer columns start lower still
        rs = np.random.RandomState(44)
        x0, y0, x1, y1 = rect
        tops = rs.randint(0, ragged + 1, size=x1 - x0)
        tops[:2] += ragged // 2
        tops[-2:] += ragged // 2
        for c in range(x1 - x0):
            keep[y0:y0 + int(tops[c]), x0 + c] = False
    if bright is not None:
        keep &= a[..., :3].astype(np.int32).sum(-1) > bright
    a[..., 3] = np.where(keep, 255, 0)
    a[~keep, :3] = 0
    if flipv:
        a = a[::-1].copy()
    Image.fromarray(a, "RGBA").save(os.path.join(dst, "%02d.png" % j))
print("prep", src, "->", dst, len(names), "frames")
