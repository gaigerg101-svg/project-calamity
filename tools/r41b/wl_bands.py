"""Run 41 B: the Wasteland's long depth bands, composed from OUR OWN kept/generated pictures (Run 31's sky_far, mid_a, mid_b, near_a, near_c; this run's PixelLab mid_c, mid_d, style = our kept mid_b), never a mock-up:
  far.png   sky + the Fortress (sky_far) + a mirrored 60 px tail so it covers the long place at scroll 0.015, extended 180 px downward in the fog tone
  mid.png   a(0) b(650) c(1250) d(1560): ground rows aligned to y 292, overlaps blended by an ordered (Bayer) cross-fade of one shared edge, bottoms extended into the dark earth tone
  near.png  near_a / near_c in rotation (flipped on alternate turns), their bottoms on one line, gaps between (the mid shows through), extended downward
Alpha 0/255 only, whole pixels, no scaling. Run: python tools/r41b/wl_bands.py <worktree>"""
import os, sys
import numpy as np
from PIL import Image

ROOT = sys.argv[1] if len(sys.argv) > 1 else '.'
A = os.path.join(ROOT, 'art/arenas/wasteland')
RAW = os.path.join(ROOT, 'art/wip/r41b')
OUT = os.path.join(A, 'r41')
FOG = np.array([0x75, 0x64, 0x6f], np.float32)
BAY = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], np.float32) / 16.0


def snap(im):
    a = np.array(im.convert('RGBA'))
    a[..., 3] = np.where(a[..., 3] >= 128, 255, 0)
    return a


def haze(a, k):
    m = a[..., 3] > 0
    for c in range(3):
        a[..., c] = np.where(m, np.clip(a[..., c] + (FOG[c] - a[..., c]) * k, 0, 255), a[..., c]).astype(np.uint8)
    return a


def ground_row(a):
    for y in range(a.shape[0]):
        if (a[y, :, 3] > 0).mean() >= 0.85:
            return y
    return a.shape[0] // 2


def blend_into(strip, piece, x0, y0, fade):
    """Paste `piece` (RGBA array) at (x0, y0): over the first `fade` columns the piece comes in by an ordered dither (its own opaque pixels only)."""
    h, w = piece.shape[:2]
    H, W = strip.shape[:2]
    for xx in range(w):
        gx = x0 + xx
        if not (0 <= gx < W):
            continue
        t = 1.0 if fade <= 0 or xx >= fade else (xx + 0.5) / fade
        ys = np.arange(h)
        gy = y0 + ys
        ok = (gy >= 0) & (gy < H) & (piece[:, xx, 3] > 0)
        thr = BAY[gy % 4, gx % 4]
        take = ok & (t > thr)
        strip[gy[take], gx] = piece[ys[take], xx]


def extend_down(strip, y_from, to_y, tone, start=40, span=130, top_k=0.88):
    """Everything below `y_from + start` (ground rows) is eased toward `tone` (so the pieces' different bottoms become one dark earth), and the transparent pixels under each column's last opaque row up to
    to_y are filled with that column's own bottom colour eased the same way: a Bayer step, never a flat panel."""
    H, W = strip.shape[:2]
    tone = np.array(tone, np.float32)
    for x in range(W):
        col = strip[:, x, 3] > 0
        ys = np.nonzero(col)[0]
        if len(ys) == 0:
            continue
        last = ys[-1]
        base = strip[last, x, :3].astype(np.float32)
        for y in range(y_from + start, min(H, to_y)):
            k = min(top_k, max(0.0, (y - (y_from + start)) / span) * top_k)
            kk = k + (BAY[y % 4, x % 4] - 0.5) * 0.10
            kk = min(top_k, max(0.0, kk))
            cur = strip[y, x, :3].astype(np.float32) if strip[y, x, 3] > 0 else base
            strip[y, x, :3] = np.clip(cur + (tone - cur) * kk, 0, 255).astype(np.uint8)
            strip[y, x, 3] = 255


def main():
    os.makedirs(OUT, exist_ok=True)
    # ---- far
    sky = snap(Image.open(os.path.join(A, 'sky_far.png')))
    h, w = sky.shape[:2]
    far = np.zeros((h + 180, w + 60, 4), np.uint8)
    far[:h, :w] = sky
    far[:h, w:w + 60] = sky[:, w - 1:w - 61:-1]  # a 60 px tail (the skyline there is the far spire's slope: a mirror of 60 px is not seen as one)
    for y in range(h, h + 180):
        k = min(1.0, (y - h) / 120.0)
        for x in range(w + 60):
            base = far[h - 1, x, :3].astype(np.float32)
            c = base + (np.array([0x29, 0x26, 0x36], np.float32) - base) * (0.35 + 0.5 * k)
            far[y, x] = (*c.astype(np.uint8), 255)
    Image.fromarray(far, 'RGBA').save(os.path.join(OUT, 'far.png'))
    # ---- mid
    G = 292
    pieces = []  # (array, crop x0..x1, strip x0, haze)
    a = snap(Image.open(os.path.join(A, 'mid_a.png')))
    b = snap(Image.open(os.path.join(A, 'mid_b.png')))
    c = haze(snap(Image.open(os.path.join(RAW, 'wl_mid_c_raw.png')))[:330], 0.30)  # its last two rows are a white line
    d = haze(snap(Image.open(os.path.join(RAW, 'wl_mid_d_raw.png'))), 0.30)
    spec = [(a, 0, 792, 0), (b, 60, 760, 792), (c, 20, 300, 1492), (d, 0, 792, 1700)]  # one narrow ordered-dither seam each (24 px): no ghosts
    W = 2500
    mid = np.zeros((620, W, 4), np.uint8)
    for (pic, cx0, cx1, sx) in spec:
        gr = ground_row(pic)
        crop = pic[:, cx0:cx1]
        blend_into(mid, crop, sx, G - gr, 0 if sx == 0 else 24)
    extend_down(mid, G, 620, (0x2c, 0x28, 0x38), start=30, span=120)
    Image.fromarray(mid, 'RGBA').save(os.path.join(OUT, 'mid.png'))
    # ---- near
    na = snap(Image.open(os.path.join(A, 'near_a.png')))
    nc = snap(Image.open(os.path.join(A, 'near_c.png')))
    NW = 4400
    NH = 340 + 220
    near = np.zeros((NH, NW, 4), np.uint8)
    BOT = 340  # every piece's bottom on this row
    x = 0
    k = 0
    order = [(na, False), (nc, False), (na, True), (nc, True)]
    while x < NW - 200:
        pic, flip = order[k % 4]
        arr = pic[:, ::-1] if flip else pic
        near_h = arr.shape[0]
        blend_into(near, arr, x, BOT - near_h, 0)
        x += arr.shape[1] + (70 if pic is nc else 36) + (0 if k % 4 != 3 else 60)
        k += 1
    extend_down(near, BOT - 60, NH, (0x1d, 0x1b, 0x29), start=40, span=100, top_k=0.9)
    Image.fromarray(near, 'RGBA').save(os.path.join(OUT, 'near.png'))
    print('far', far.shape, 'mid', mid.shape, 'near', near.shape)


if __name__ == '__main__':
    main()
