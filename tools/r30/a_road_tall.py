# Run 30 lane A (GG note 17 + the lead): the road painted 80 px deeper (360 -> 440) so S's camera can ease down to CamRight.y 260 over
# the bridge (the deck ~2/3 down the frame, the gorge under it). Rewrites in place (git has the 360 versions):
#   far.png (the static 640 plate): rows 360..440 = the valley's mist continuing down, darkening in steps (depth);
#   play.png, play_r29.png: under the path (x < ~500) the roots/earth rows repeated, darker each band;
#   deck.png, deck_r29.png: transparent rows added (the OFF looks keep their size contract);
#   fg.png: its blades moved to the bottom rows (420..440): over the path (camera y 180) they leave the frame; over the bridge they sit at
#   the frame's bottom, not mid-screen.
# deck_r30.png is drawn 440 tall by tools/r30/a_bridge.py. Usage: python tools/r30/a_road_tall.py
from PIL import Image
import numpy as np
import os

W = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
D = os.path.join(W, 'art', 'arenas', 'road')
H = 440


def load(n):
    return np.asarray(Image.open(os.path.join(D, n)).convert('RGBA')).copy()


def save(n, a):
    Image.fromarray(a, 'RGBA').save(os.path.join(D, n))


def tall(a):
    out = np.zeros((H, a.shape[1], 4), dtype=np.uint8)
    out[:a.shape[0]] = a[:H]
    return out


far = load('far.png')
if far.shape[0] < H:
    f = tall(far)
    base = far[340:360].astype(float)
    for i, y in enumerate(range(360, H, 20)):
        k = (0.92, 0.82, 0.72, 0.64)[min(i, 3)]
        band = base[:, ::-1] if i % 2 == 0 else base
        f[y:y + 20, :, :3] = np.clip(band[:min(20, H - y), :, :3] * k, 0, 255).astype(np.uint8)
        f[y:y + 20, :, 3] = 255
    save('far.png', f)

for n in ('play.png', 'play_r29.png'):
    a = load(n)
    if a.shape[0] >= H:
        continue
    t = tall(a)
    base = a[330:360].astype(float)
    for i, y in enumerate(range(360, H, 30)):
        band = base[:, ::-1] if i % 2 == 0 else base.copy()
        k = 0.92 if i == 0 else 0.8
        rows = band[:min(30, H - y)]
        m = rows[..., 3] > 0
        seg = t[y:y + rows.shape[0]]
        seg[..., :3][m] = np.clip(rows[..., :3][m] * k, 0, 255).astype(np.uint8)
        seg[..., 3][m] = 255
    # under the path (x < 498, rows 345..440): a cliff face of the far plate's own rock, darkened (the path stands on a cliff, no stacked
    # root bands); past the edge: the gorge and the rock face (tools/r30/a_bridge.py's gorge_r30.png), wherever the picture is empty
    t[322:, 498:] = 0
    farp = np.asarray(Image.open(os.path.join(D, 'far.png')).convert('RGBA'))
    import math
    for y in range(322, H):
        edge = 548 - int((y - 320) * 0.35) - int(2 * math.sin(y / 3.0))  # the rock leans back under the anchor
        for x in range(0, edge):
            if x < 498 and y < 352 and t[y, x, 3] > 0:
                continue  # the painted ground and its roots stay; the rock starts under them
            c = farp[240 + (y - 322) % 80, 40 + x % 160, :3].astype(float) * (0.55 - 0.1 * min(1.0, max(0, y - 345) / 80.0))
            if x >= edge - 2:
                c = c * 0.6  # the rock's shadowed rim
            t[y, x, :3] = c.astype(np.uint8)
            t[y, x, 3] = 255
    g = np.asarray(Image.open(os.path.join(D, 'gorge_r30.png')).convert('RGBA'))
    m = (t[..., 3] == 0) & (g[..., 3] > 0)
    t[m] = g[m]
    save(n, t)

for n in ('deck.png', 'deck_r29.png'):
    a = load(n)
    if a.shape[0] < H:
        save(n, tall(a))

fg = load('fg.png')
if fg.shape[0] < H:
    t = np.zeros((H, fg.shape[1], 4), dtype=np.uint8)
    t[H - 20:H] = fg[340:360]
    save('fg.png', t)
print('road painted to', H)
