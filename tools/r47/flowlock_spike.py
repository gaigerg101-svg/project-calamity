# Forge 47 spike (23 Nov), tracked so the run can rerun it: python tools/r47/flowlock_spike.py <rimefang clip> [maxflow] [lumband]
"""Forge 47 spike: optical-flow texture lock. For frame i, warp the already-locked frame i-1 onto frame i with DIS flow;
inside frame i's silhouette (not its 1px outline), where the flow magnitude is < MAXF px and the warped pixel is opaque and in the
same luminance band (+-BAND of 255) as frame i's own pixel, take the warped colour. Measure with tools/r46a/boil.py's change()."""
import json, sys
import numpy as np, cv2
from PIL import Image
sys.path.insert(0, "tools/r46a")
ROOT = "assets/bosses/rimefang_r46"
MAXF = float(sys.argv[2]) if len(sys.argv) > 2 else 3.0
BAND = int(sys.argv[3]) if len(sys.argv) > 3 else 40
def change(a, b):
    best = 1.0
    for dy in range(-4, 5):
        for dx in range(-4, 5):
            bb = np.roll(np.roll(b, dy, 0), dx, 1)
            both = (a[..., 3] > 0) & (bb[..., 3] > 0)
            if both.sum() < 100: continue
            ch = (np.abs(a[..., :3].astype(int) - bb[..., :3].astype(int)).sum(-1) > 0) & both
            best = min(best, ch.sum() / both.sum())
    return best
lum = lambda x: (0.299*x[...,0]+0.587*x[...,1]+0.114*x[...,2])
name = sys.argv[1]
d = json.load(open(f"{ROOT}/{name}.json")); cw = d["cell"][0]
a = np.array(Image.open(f"{ROOT}/{name}.png").convert("RGBA"))
fr = [a[:, i*cw:(i+1)*cw].copy() for i in range(d["frames"])]
dis = cv2.DISOpticalFlow_create(cv2.DISOPTICAL_FLOW_PRESET_MEDIUM)
out = [fr[0]]
for i in range(1, len(fr)):
    cur, prev = fr[i], out[-1]
    g1 = cv2.cvtColor(np.ascontiguousarray(cur[..., :3]), cv2.COLOR_RGB2GRAY); g1[cur[...,3]==0] = 0
    g0 = cv2.cvtColor(np.ascontiguousarray(fr[i-1][..., :3]), cv2.COLOR_RGB2GRAY); g0[fr[i-1][...,3]==0] = 0
    flow = dis.calc(g1, g0, None)  # for each pixel in cur, where it was in prev
    h, w = g1.shape
    gx, gy = np.meshgrid(np.arange(w), np.arange(h))
    mx = (gx + flow[...,0]).astype(np.float32); my = (gy + flow[...,1]).astype(np.float32)
    warped = cv2.remap(prev, mx, my, cv2.INTER_NEAREST, borderMode=cv2.BORDER_CONSTANT, borderValue=0)
    alpha = cur[...,3] > 0
    inner = cv2.erode(alpha.astype(np.uint8), np.ones((3,3),np.uint8)) > 0
    mag = np.hypot(flow[...,0], flow[...,1])
    ok = inner & (warped[...,3] > 0) & (mag < MAXF) & (np.abs(lum(warped).astype(int) - lum(cur).astype(int)) <= BAND)
    nxt = cur.copy(); nxt[ok] = warped[ok]
    out.append(nxt)
b = [change(x, y) for x, y in zip(fr, fr[1:])]; c = [change(x, y) for x, y in zip(out, out[1:])]
kept = np.mean([ (np.any(o!=f,axis=-1)).sum()/max(1,(f[...,3]>0).sum()) for o,f in zip(out,fr)])
print(f"{name:9s} boil before {np.median(b):.2f}  after {np.median(c):.2f}   share of pixels replaced {kept:.2f}  (MAXF {MAXF}, BAND {BAND})")
import os; od = "proofs/r47/forge_spike"; os.makedirs(od, exist_ok=True); Image.fromarray(np.concatenate(fr,1)).save(f"{od}/{name}_before.png"); Image.fromarray(np.concatenate(out,1)).save(f"{od}/{name}_after.png")
