#!/usr/bin/env python3
"""warp: picks which frames of a PixelLab take play on which tick so the take's strike frame lands on the move's blow tick (Run 10 lane A).

    python -I tools/pixellab/pops/warp.py <frames in the take> <strike frame (1-based)> <blow tick> <total ticks>
prints "<frame list>|<holds json>": the frames (1-based, consecutive repeats merged) and their holds.
"""
import json
import sys

n, peak, blow, tot = (int(v) for v in sys.argv[1:5])
seq = []
for t in range(tot):
    if t < blow:
        f = 1 + (t * (peak - 1)) // max(blow, 1)
    else:
        f = peak + ((t - blow) * (n - peak + 1)) // max(tot - blow, 1)
    seq.append(min(max(f, 1), n))
frames, holds = [], []
for f in seq:
    if frames and frames[-1] == f:
        holds[-1] += 1
    else:
        frames.append(f)
        holds.append(1)
print(" ".join(str(f) for f in frames) + "|" + json.dumps(holds))
