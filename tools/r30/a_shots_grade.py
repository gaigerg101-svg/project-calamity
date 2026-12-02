# Run 30 lane A (the lead after the Build 1 critic: "shots 3/5, six artists"): the five opening shots graded as ONE painter, no regeneration.
# The reference is the mountain still (art/stills/world/back.png, the shot GG likes). For each other shot's back.png (and front.png):
#   1. a partial colour transfer toward the reference (per channel mean/std in RGB, `mix` of the way): one dusk palette;
#   2. then the contrast is compressed (c -> mean + (c - mean) * k) step by step until the composited frame (back + its front at y 272)
#      sits inside the bible's range on tools/r30/checks30.py's three measures (dark, loc8, grad; x1.1 of the bible's median).
# Writes the PNGs in place (git has the originals). Usage: python tools/r30/a_shots_grade.py [mix=0.45]
import sys
import os
import numpy as np
from PIL import Image

W = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(W, 'tools', 'r30'))
import checks30  # noqa: E402

MIX = float(sys.argv[1]) if len(sys.argv) > 1 else 0.45
ST = os.path.join(W, 'art', 'stills')
bm = checks30.bible_max()
lim = {k: bm[k] * checks30.SLACK for k in checks30.KEYS}
ref = np.asarray(Image.open(os.path.join(ST, 'world', 'back.png')).convert('RGB')).astype(float).reshape(-1, 3)
rm, rs = ref.mean(0), ref.std(0)


def comp(back, front):
    b = Image.fromarray(np.clip(back, 0, 255).astype('uint8'), 'RGBA')
    if front is not None:
        f = Image.fromarray(np.clip(front, 0, 255).astype('uint8'), 'RGBA')
        b.alpha_composite(f.crop((0, 0, 640, f.height)), (0, 272))
    return b.convert('RGB')


def ok(img):
    s = checks30.stats(img)
    return all(s[k] <= lim[k] for k in checks30.KEYS), s


for sid in ('world', 'ichor', 'forest', 'academy', 'town'):
    bp, fp = os.path.join(ST, sid, 'back.png'), os.path.join(ST, sid, 'front.png')
    back = np.asarray(Image.open(bp).convert('RGBA')).astype(float)
    front = np.asarray(Image.open(fp).convert('RGBA')).astype(float) if os.path.exists(fp) else None
    if sid != 'world':
        m = back[..., 3] > 0
        px = back[m][:, :3]
        bm_, bs_ = px.mean(0), px.std(0)
        moved = (px - bm_) / np.maximum(bs_, 1) * rs + rm
        back[m, :3] = px * (1 - MIX) + moved * MIX
        if front is not None:
            fm = front[..., 3] > 0
            fpx = front[fm][:, :3]
            front[fm, :3] = fpx * (1 - MIX) + ((fpx - bm_) / np.maximum(bs_, 1) * rs + rm) * MIX
    k = 1.0
    good, s = ok(comp(back, front))
    while not good and k > 0.55:
        k -= 0.03
        b2 = back.copy()
        mean = b2[b2[..., 3] > 0][:, :3].mean(0)
        b2[..., :3] = mean + (b2[..., :3] - mean) * k
        f2 = None
        if front is not None:
            f2 = front.copy()
            f2[..., :3] = mean + (f2[..., :3] - mean) * k
        good, s = ok(comp(b2, f2))
        if good:
            back, front = b2, f2
    print('%-8s k %.2f  %s  dark %.3f loc8 %.1f grad %.1f' % (sid, k, 'PASS' if good else 'still over', s['dark'], s['loc8'], s['grad']))
    back[..., 3] = np.where(back[..., 3] > 0, 255, 0)
    Image.fromarray(np.clip(back, 0, 255).round().astype('uint8'), 'RGBA').save(bp)
    if front is not None:
        front[..., 3] = np.where(front[..., 3] > 0, 255, 0)
        Image.fromarray(np.clip(front, 0, 255).round().astype('uint8'), 'RGBA').save(fp)
print('limits', {k: round(v, 3) for k, v in lim.items()})
