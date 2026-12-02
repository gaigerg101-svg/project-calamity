"""Run 44 A: the Deep Forest's glowcap cluster BREATHES. From our own painted cluster (art/arenas/forest/deep/glowcap.png, the Sprite2D Cap1 of rooms/forest/chunks/d0.tscn,
flip_h, top-left (268, 253)), a 16-frame strip of its cap pixels only: each cap pixel steps 0, 1 or 2 tones DOWN its own ramp (the cluster's greens sorted by L*) as a slow wave runs
across the cluster and back, so the caps dim and come back up; never brighter than the painting. Written to assets/fx/r44/r44_glowcap_pulse/ (+ .json, anchor = top-left).
usage: python tools/r44a/glowcap_pulse.py"""
import json, os, sys
import numpy as np
from PIL import Image
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools", "r43l"))
from bake import srgb2lab  # noqa: E402

KIND = "r44_glowcap_pulse"
N = 16
src = np.array(Image.open(os.path.join(ROOT, "art/arenas/forest/deep/glowcap.png")).convert("RGBA"))[:, ::-1]  # the node is flip_h
h, w = src.shape[:2]
op = src[..., 3] > 0
lab = srgb2lab(src[..., :3])
L = lab[..., 0]
green = op & (lab[..., 1] < -4)  # the cluster's greens (caps, stalks, moss)
cols = sorted({tuple(c) for c in src[green][:, :3]}, key=lambda c: float(srgb2lab(np.array(c))[0]))
ramp = np.array(cols, dtype=np.uint8)
rampL = np.array([float(srgb2lab(np.array(c))[0]) for c in cols])
cap = green & (L >= 62.0)  # the pale caps and their spots (the lit part)
idx = np.zeros((h, w), dtype=np.int32)
for y, x in zip(*np.nonzero(cap)):
    idx[y, x] = int(np.argmin(np.abs(rampL - L[y, x])))
xs = np.arange(w, dtype=np.float32)[None, :].repeat(h, 0)
frames = []
for f in range(N):
    ph = f / N - xs / w * 0.6
    b = np.cos(2 * np.pi * ph)
    # step down: never above the painting; the wave's trough is 2 ramp tones down, its crest the painting itself
    d = np.where(b > 0.35, 0, np.where(b > -0.45, 1, 2))
    # whole tones down the ramp in L*: one "tone" = the next colour of the ramp that is >= 5 L* darker
    o = np.zeros((h, w, 4), dtype=np.uint8)
    for y, x in zip(*np.nonzero(cap)):
        i = idx[y, x]
        k = int(d[y, x])
        while k > 0 and i > 0:
            j = i - 1
            while j > 0 and rampL[i] - rampL[j] < 5.0:
                j -= 1
            i = j
            k -= 1
        o[y, x, :3] = ramp[i]
        o[y, x, 3] = 255
    frames.append(o)
od = os.path.join(ROOT, "assets", "fx", "r44", KIND)
os.makedirs(od, exist_ok=True)
Image.fromarray(np.concatenate(frames, axis=1), "RGBA").save(os.path.join(od, KIND + ".png"))
json.dump({"kind": KIND, "frames": N, "w": w, "h": h, "fps": 8, "anchor": [0, 0], "loop": True}, open(os.path.join(od, KIND + ".json"), "w"), indent=1)
print(KIND, N, w, h, "cap px", int(cap.sum()), "ramp", len(cols), "brightest L*=%.1f (painting %.1f)" % (max(float(srgb2lab(fr[..., :3][fr[..., 3] > 0])[:, 0].max()) for fr in frames), float(L[cap].max())))
