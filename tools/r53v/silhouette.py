#!/usr/bin/env python3
"""Run 53 lane V: a FRONT band picture made a silhouette (the lead: the front band is the darkest value on screen, little inner detail, snow caps only
as a 1 px rim). Every opaque texel -> `body`; a texel whose texel above is empty AND was light in the painting (snow, luma >= --snow) -> `rim`.
  python tools/r53v/silhouette.py <in.png> <out.png> [--body=0a0c1a] [--rim=5e6a90] [--snow=90]"""
import sys

import numpy as np
from PIL import Image

src, out = sys.argv[1], sys.argv[2]
a = dict(s.split("=", 1) for s in sys.argv[3:] if "=" in s)
body = tuple(int(a.get("--body", "0a0c1a")[i:i + 2], 16) for i in (0, 2, 4))
rim = tuple(int(a.get("--rim", "5e6a90")[i:i + 2], 16) for i in (0, 2, 4))
snow = float(a.get("--snow", 90))
im = np.asarray(Image.open(src).convert("RGBA")).astype(np.int32)
op = im[..., 3] >= 128
L = im[..., :3] @ np.array([0.299, 0.587, 0.114])
up = np.zeros_like(op)
up[1:] = op[:-1]
top = op & ~up
o = np.zeros(im.shape, dtype=np.uint8)
o[op] = body + (255,)
o[top & (L >= snow)] = rim + (255,)
Image.fromarray(o, "RGBA").save(out)
print(out, int(op.sum()), "opaque,", int((top & (L >= snow)).sum()), "rim px")
