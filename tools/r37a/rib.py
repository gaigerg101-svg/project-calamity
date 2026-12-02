"""Run 37 lane A: the Rib Gate's rib, drawn in code (the lead 00:05: ONE tapering curved rib, a joint knuckle only at its base, ice-glazed, a thin Ichor amber line in its marrow,
far away: small, hazy, low contrast, 150-200 px). A PixelLab rib came back with vertebra spikes ('a cog'), so this draws it: a cubic curve swept with a tapering radius, shaded in
5 flat palette steps from the upper-left (the low sun), a 1 px ice glaze along the lit edge, icicles under the arch, the amber line (ichor_1 with a few ichor_2 pixels, dim).
  python tools/r37a/rib.py      -> art/wip/r37a/rib_drawn.png (and the contact sheet art/wip/r37a/v_rib.png)
"""
from __future__ import annotations

import math
import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from snowkit import ROOT, hx  # noqa: E402


def bez(p0, p1, p2, p3, t):
    u = 1 - t
    return (u ** 3 * p0[0] + 3 * u * u * t * p1[0] + 3 * u * t * t * p2[0] + t ** 3 * p3[0], u ** 3 * p0[1] + 3 * u * u * t * p1[1] + 3 * u * t * t * p2[1] + t ** 3 * p3[1])


def make(w: int = 236, h: int = 170, seed: int = 37, curve=None, rmax: float = 12.5, rexp: float = 0.7, ramp_names=None, tip_cut: float = 1.0, knuckles=None, amber: float = 1.0) -> Image.Image:
    rnd = random.Random(seed)
    P0, P1, P2, P3 = curve or ((30.0, 150.0), (22.0, 30.0), (150.0, -14.0), (222.0, 122.0))
    n = 900
    pts = [bez(P0, P1, P2, P3, i / (n - 1)) for i in range(n)]
    tang = []
    for i in range(n):
        a = pts[max(0, i - 1)]
        b = pts[min(n - 1, i + 1)]
        dx, dy = b[0] - a[0], b[1] - a[1]
        L = math.hypot(dx, dy) or 1.0
        tang.append((dx / L, dy / L))
    # coverage: for each pixel the nearest centreline sample within its radius -> (t index, signed offset across the bone)
    best = np.full((h, w), 1e9, dtype=np.float32)
    idx = np.full((h, w), -1, dtype=np.int32)
    off = np.zeros((h, w), dtype=np.float32)
    rad = np.zeros((h, w), dtype=np.float32)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    for i in range(0, n, 2):
        t = i / (n - 1)
        if t > tip_cut:
            continue
        r = rmax * (1 - t) ** rexp + 1.6
        cx, cy = pts[i]
        x0, x1 = int(max(0, cx - r - 2)), int(min(w, cx + r + 3))
        y0, y1 = int(max(0, cy - r - 2)), int(min(h, cy + r + 3))
        if x1 <= x0 or y1 <= y0:
            continue
        sx = xx[y0:y1, x0:x1] - cx
        sy = yy[y0:y1, x0:x1] - cy
        d = np.sqrt(sx * sx + sy * sy)
        m = (d <= r) & (d < best[y0:y1, x0:x1])
        tx, ty = tang[i]
        nx, ny = ty, -tx  # the normal that points to the left of the travel direction = toward the outside/upper side on the rising half
        cross = (sx * nx + sy * ny) / max(r, 0.01)
        best[y0:y1, x0:x1][m] = d[m]
        idx[y0:y1, x0:x1][m] = i
        off[y0:y1, x0:x1][m] = cross[m]
        rad[y0:y1, x0:x1][m] = r
    mask = idx >= 0
    # the knuckle: two discs at the base (the joint head), nothing at the tip
    for cx, cy, r in (knuckles or ((24.0, 146.0, 17.0), (42.0, 157.0, 12.5))):
        d = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2)
        m = d <= r
        mask |= m
        sh = np.clip((xx - cx + yy - cy) / (2.0 * r), -1, 1)  # light from the upper-left
        off = np.where(m & (idx < 0), sh * -0.9, off)
        idx = np.where(m & (idx < 0), 0, idx)
        rad = np.where(m & (rad == 0), r, rad)
    # shading: 5 flat steps, the lit side is the side facing up-left
    ramp = [hx(c).astype(np.uint8) for c in (ramp_names or ("2c3764", "394572", "4a577f", "5e6a90", "767f9e", "8f8aa0"))]  # belltower_05..09: hazy, low contrast
    out = np.zeros((h, w, 4), dtype=np.uint8)
    lit = np.zeros((h, w), dtype=np.float32)
    for y in range(h):
        for x in range(w):
            if not mask[y, x]:
                continue
            i = int(idx[y, x])
            tx, ty = tang[i]
            nx, ny = ty, -tx
            facing = (-nx * 0.7 + -ny * 0.7)  # how much the bone's outer normal faces the upper-left
            v = off[y, x]
            b = 0.5 + 0.5 * (v * np.sign(-(nx + ny) or 1.0)) * 0.9 + 0.12 * facing
            nz = (((x // 2) * 73856093) ^ ((y // 2) * 19349663)) % 11 / 11.0  # chunky 2x2 grain: the bone is not a smooth tube
            b += (nz - 0.5) * 0.30
            if i % 41 < 2 and 0.10 < i / (n - 1) < 0.92:
                b -= 0.22  # a growth ring across the bone every ~41 samples
            lit[y, x] = b
            k = int(np.clip(b * len(ramp), 0, len(ramp) - 0.01))
            out[y, x, :3] = ramp[k]
            out[y, x, 3] = 255
    # the 1 px ice glaze along the lit edge: a mask pixel whose upper-left neighbour is empty becomes the palest steps
    up = np.roll(mask, 1, axis=0)
    left = np.roll(mask, 1, axis=1)
    edge = mask & (~up | ~left)
    out[edge, :3] = hx((ramp_names or ("", "", "", "", "", "8f8aa0"))[-1]).astype(np.uint8)  # the glaze: the brightest thing in the rib is 1 px wide
    # icicles under the arch: thin hanging spikes from the lower edge on the inner side
    low = mask & ~np.roll(mask, -1, axis=0)
    xs = np.nonzero(low.any(0))[0]
    for x in xs[::1]:
        if rnd.random() > 0.045:
            continue
        ys = np.nonzero(low[:, x])[0]
        y = int(ys.max())
        ln = rnd.randint(4, 12)
        for k in range(1, ln + 1):
            if y + k < h and not mask[y + k, x]:
                out[y + k, x, :3] = hx("767f9e" if k < ln - 1 else "5e6a90").astype(np.uint8)
                out[y + k, x, 3] = 255
    # the amber line in the marrow: along the centre (|offset| small) for t in 0.12..0.86 with gaps; ichor_1 mostly, a few ichor_2 pixels
    for i in range(int(n * 0.12), int(min(tip_cut, 1.0) * n * 0.86)):
        if (i // 23) % 5 >= 3 or (amber < 1.0 and i % 3):
            continue
        cx, cy = pts[i]
        x, y = int(round(cx)), int(round(cy))
        if 0 <= x < w and 0 <= y < h and mask[y, x]:
            out[y, x, :3] = hx("e08a14" if i % 29 == 0 else "8a4410").astype(np.uint8)
            out[y, x, 3] = 255
    return Image.fromarray(out)


def make_far() -> Image.Image:
    """THE RIB GATE as the far wall carries it (the lead 01:00): one rib, ASYMMETRIC: a thick knuckle rooted on the left, the bone climbing steeply, curving over and TAPERING to a thin
    broken tip that hangs in the air on the far side; huge, low contrast (the sky's and the far haze's own values), the lower third meant to hide behind the peaks."""
    curve = ((46.0, 318.0), (8.0, 66.0), (214.0, -70.0), (452.0, 188.0))
    return make(w=470, h=336, seed=41, curve=curve, rmax=21.0, rexp=0.62, ramp_names=("222b54", "2c3764", "394572", "4a577f", "5e6a90"), tip_cut=0.94,
                knuckles=((40.0, 308.0, 27.0), (66.0, 322.0, 18.0)), amber=0.5)


def main() -> None:
    im = make_far()
    out = ROOT / "art" / "wip" / "r37a"
    im.save(out / "rib_drawn.png")
    make().save(out / "rib_small.png")
    sheet = Image.new("RGB", (im.width * 3 + 8, im.height), (120, 126, 158))
    sheet.paste(im, (0, 0), im)
    big = im.resize((im.width * 2, im.height * 2), Image.NEAREST)
    sheet2 = Image.new("RGB", (big.width, big.height), (60, 66, 98))
    sheet2.paste(big, (0, 0), big)
    sheet2.save(out / "v_rib.png")
    print("rib ok", im.size, "opaque", int((np.array(im)[..., 3] > 0).sum()))


if __name__ == "__main__":
    main()
