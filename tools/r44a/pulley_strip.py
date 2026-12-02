"""Run 44 A: 3b2's ring pulley block as a 3-frame strip from a picked PixelLab candidate (proofs/r44/a/pulley_pick/pb_<n>.png, already cropped below its beam slice and
snapped to the Wasteland's wl_paint ramps). Frames: 0 slack (the block as drawn), 1 taut (1 px lower, its top strap row repeated so it stays bolted to the beam: the load),
2 snap (2 px lower, the strap stretched 2 rows, the sheave's lower half mirrored: the wheel turned - the tick he ARRIVES at the ring: let go now). Anchor = the top centre (the beam's underside).
usage: python tools/r44a/pulley_strip.py <cand.png> <kind>   -> assets/fx/r44/<kind>/<kind>.png + .json (sets slack / taut / snap)"""
import json, os, sys
import numpy as np
from PIL import Image
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
src, kind = sys.argv[1], sys.argv[2]
a = np.array(Image.open(src).convert("RGBA"))
h, w = a.shape[:2]
H = h + 2
frames = []
for k in range(3):
    f = np.zeros((H, w, 4), np.uint8)
    body = a.copy()
    if k == 2:
        half = h // 2
        body[half:] = body[half:, ::-1]  # the sheave turned
    f[k:k + h] = body
    for r in range(k):
        f[r] = a[0]  # the strap stretched: its top row repeated up to the beam
    frames.append(f)
od = os.path.join(ROOT, "assets", "fx", "r44", kind)
os.makedirs(od, exist_ok=True)
Image.fromarray(np.concatenate(frames, axis=1), "RGBA").save(os.path.join(od, kind + ".png"))
json.dump({"kind": kind, "frames": 3, "w": w, "h": H, "fps": 1, "anchor": [w // 2, 0], "loop": True, "sets": {"slack": [0], "taut": [1], "snap": [2]}}, open(os.path.join(od, kind + ".json"), "w"), indent=1)
print(kind, w, "x", H, "3 frames")
