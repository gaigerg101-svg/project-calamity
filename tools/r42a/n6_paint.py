"""Run 42 A, N6: the Wasteland's near band gets its own look (docs/goal42/ITER_A.md; the lead's notes on Run 41 head 4: "the walk-band ground is a mid-tone cobble mosaic with a 1 px light top line that runs
ruler-flat for screens; the near props sit ON that line in a row", B's: "the gantry's thin beam and chains are hairlines at 1x; the trench's shoring is a dark box with a straight top rail; the quarry's cliff face is
one even tone; the W4 plateau's lamp and props are the same as W1's"). Everything here runs INSIDE wl_paint.paint (the same polygons, the same earth) by wrapping its hooks:
  dress()          the whole place: a darker, drier body under the lip (the ground darker than the band behind it), ash drifts, wheel ruts and loose stones on the lip: the top is never one line
  faces()          the cliff and pit faces: a slow value drift, joint lines, seep streaks (dark, with a rust foot), a pale mineral crust at a few ledges: no even faces
  gantry()         the hook rings' timber gantry: 11 px beam with seams and bolts, 12 px posts, two X braces a side, chains 3 px with links (no hairlines)
  trench_back()    the trench's shoring: the original, then a ragged top (notches, broken plank stubs), corrugated iron bays and a rust stain: not a box with a straight rail
Written as the F2 WORLD > R42 NEW ASSETS twin (art/arenas/wasteland/r42/play_NN.png): WastelandChunk swaps to it when the row is ON.
Run: python tools/r42a/n6_paint.py <worktree>   (needs the layout: it imports tools/r41b/wl_build.py's build())"""
from __future__ import annotations

import os
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "r41b"))
sys.path.insert(0, str(HERE))
import wl_paint as P  # noqa: E402

hn = P.hn
hx = P.hx
OUTLINE = P.OUTLINE


def _top(solid: np.ndarray) -> np.ndarray:
    h, w = solid.shape
    top = np.full(w, h, np.int32)
    has = solid.any(axis=0)
    top[has] = solid.argmax(axis=0)[has]
    return top


def dress(img: np.ndarray, solid: np.ndarray) -> None:
    h, w = solid.shape
    top = _top(solid)
    for x in range(w):  # a darker body below the lip
        t = int(top[x])
        if t >= h - 2:
            continue
        sl = img[t + 6:, x, :3].astype(np.float32)
        img[t + 6:, x, :3] = np.clip(sl * np.array([0.80, 0.80, 0.86], np.float32), 0, 255).astype(np.uint8)
    rng = np.random.RandomState(42)
    x = 60
    while x < w - 120:  # ash drifts over the lip (3-7 px humps)
        wd = int(rng.randint(60, 150))
        ht = int(rng.randint(3, 8))
        for k in range(wd):
            xx = x + k
            if xx >= w or top[xx] >= 380:
                continue
            hump = int(round(ht * np.sin(np.pi * k / wd) ** 1.3))
            for d in range(hump):
                col = P.E[8] if d == hump - 1 else (P.E[7] if d >= hump - 3 else hx("#5f5465"))
                P.put(img, xx, int(top[xx]) - 1 - d, col)
        x += wd + int(rng.randint(110, 260))
    x = 130
    while x < w - 200:  # wheel ruts: a scoop two px deep with a lit lower lip
        L = int(rng.randint(90, 180))
        for k in range(L):
            xx = x + k
            if xx >= w or top[xx] >= 380:
                continue
            depth = int(round(2.0 * np.sin(np.pi * k / L)))
            for d in range(depth):
                img[int(top[xx]) + d, xx, :3] = hx("#241f22")
                img[int(top[xx]) + d, xx, 3] = 255
            if depth:
                img[int(top[xx]) + depth, xx, :3] = hx("#4a3c30")
        x += L + int(rng.randint(150, 320))
    x = 20
    while x < w - 10:  # loose stones on the lip
        sz = int(rng.randint(2, 5))
        t = int(top[x])
        if t < 380:
            for yy in range(sz):
                for xx in range(sz + 1):
                    if (xx == 0 or xx == sz) and (yy == 0 or yy == sz - 1) and sz > 2:
                        continue
                    P.put(img, x + xx, t - 1 - yy, P.WARM[5] if (yy == sz - 1 or xx == 0) else (P.WARM[1] if xx == sz else P.WARM[3]))
        x += int(rng.randint(40, 90))
    faces(img, solid, top)


def faces(img: np.ndarray, solid: np.ndarray, top: np.ndarray) -> None:
    h, w = solid.shape
    dt, dl, dr = P.run_lengths(solid)
    ys, xs = np.mgrid[0:h, 0:w]
    face = solid & ((dl <= 44) | (dr <= 44)) & (dt > 8)
    drift = P.snoise(xs, ys, 130, 44, 71)
    step = np.where(drift > 0.62, 1.10, np.where(drift < 0.34, 0.86, 1.0)).astype(np.float32)
    sel = face
    img[..., :3][sel] = np.clip(img[..., :3][sel].astype(np.float32) * step[sel][:, None], 0, 255).astype(np.uint8)
    rng = np.random.RandomState(77)
    # joint lines: 1 px darker runs along the face every 17-33 px, 30-80 px long, never ruled (a 1 px wobble)
    fy = np.nonzero(face.any(axis=1))[0]
    n_lines = int(face.sum() // 2600)
    for _ in range(n_lines):
        cx, cy = int(rng.randint(8, w - 8)), int(rng.randint(10, h - 10))
        if not face[cy, cx]:
            continue
        L = int(rng.randint(30, 80))
        yy = cy
        for k in range(L):
            xx = cx + k
            if xx >= w or not face[yy, xx]:
                break
            img[yy, xx, :3] = np.clip(img[yy, xx, :3].astype(np.int32) - 14, 0, 255).astype(np.uint8)
            if rng.rand() > 0.82:
                yy = min(h - 1, max(0, yy + int(rng.randint(-1, 2))))
    # seep streaks from the lip: dark, 2 px wide, 14-46 px long, a rust foot
    n_seep = int(face.sum() // 4200)
    for _ in range(n_seep):
        cx, cy = int(rng.randint(8, w - 8)), int(rng.randint(10, h - 40))
        if not face[cy, cx] or dt[cy, cx] > 30:
            continue
        L = int(rng.randint(14, 46))
        x = cx
        for k in range(L):
            yy = cy + k
            if yy >= h or not solid[yy, x]:
                break
            img[yy, x, :3] = hx("#1a1526")
            if x + 1 < w and solid[yy, x + 1]:
                img[yy, x + 1, :3] = hx("#241f22")
            if rng.rand() > 0.8:
                x = min(w - 2, max(1, x + int(rng.randint(-1, 2))))
        yy = min(h - 1, cy + L)
        for dx in range(-2, 3):
            if 0 <= x + dx < w and solid[yy, x + dx]:
                img[yy, x + dx, :3] = hx("#3a2620")
    # a pale mineral crust on a few ledges (a 2-3 px lit band on top of a face step)
    for _ in range(int(face.sum() // 9000)):
        cx, cy = int(rng.randint(8, w - 60)), int(rng.randint(10, h - 10))
        if not face[cy, cx] or dt[cy, cx] < 10:
            continue
        for k in range(int(rng.randint(14, 40))):
            xx = cx + k
            if xx < w and face[cy, xx]:
                img[cy, xx, :3] = hx("#6b5a64")
                if cy + 1 < h and face[cy + 1, xx] and k % 3:
                    img[cy + 1, xx, :3] = hx("#4b4357")


def gantry(img: np.ndarray, xl: int, yl: int, xr: int, yr: int, beam_y: int, rings) -> None:
    """Timber gantry, no hairlines: 12 px posts, an 11 px beam with seams and bolts, two X braces a side, 3 px chains with links."""
    T = P.TIM
    for (px, py) in ((xl, yl), (xr, yr)):
        for yy in range(beam_y - 8, py):
            for xx in range(px - 2, px + 10):
                P.put(img, xx, yy, T[0] if xx in (px - 2, px + 9) else (T[2] if xx < px + 3 else T[1]))
        for xx in range(px - 6, px + 14):  # the foot plate
            P.put(img, xx, py - 2, T[0])
            P.put(img, xx, py - 3, P.E[4] if xx < px + 5 else P.E[2])
    for xx in range(xl - 4, xr + 14):
        for yy in range(beam_y - 5, beam_y + 6):
            k = T[3] if yy == beam_y - 5 else (T[0] if yy == beam_y + 5 else (T[2] if yy < beam_y else T[1]))
            P.put(img, xx, yy, k)
        if (xx - xl) % 31 == 0:
            for yy in range(beam_y - 4, beam_y + 5):
                P.put(img, xx, yy, T[0])
    for bx in range(xl + 6, xr + 8, 70):  # bolts
        P.put(img, bx, beam_y - 2, P.E[8])
        P.put(img, bx + 1, beam_y - 2, P.E[8])
        P.put(img, bx, beam_y + 2, P.E[8])
    span = xr - xl
    for (a, sgn) in ((xl + 10, 1), (xr - 2, -1)):  # two X braces a side
        for off in (0, 22):
            for k in range(min(54, span // 3)):
                x0 = a + sgn * (k + off // 2)
                for w_ in range(4):
                    P.put(img, x0 + w_ * sgn, beam_y + 6 + k + (off // 3), T[1] if w_ in (1, 2) else T[0])
    for (rx, ry) in rings:  # chains: 3 px with a link pattern, from the beam to the ring
        for yy in range(beam_y + 6, ry - 6):
            link = (yy % 6) < 3
            P.put(img, rx - 1, yy, OUTLINE)
            P.put(img, rx, yy, P.E[5] if link else P.E[2])
            P.put(img, rx + 1, yy, P.E[3] if link else OUTLINE)
        P.put(img, rx - 2, beam_y + 6, P.E[8])
        P.put(img, rx + 2, beam_y + 6, P.E[8])


_orig_trench_back = P.trench_back


def trench_back(img: np.ndarray, solid: np.ndarray, x0: int, x1: int, y_top: int, floor_of, shore_h: int = 84) -> None:
    _orig_trench_back(img, solid, x0, x1, y_top, floor_of, shore_h)
    h, w = img.shape[:2]
    rng = np.random.RandomState(x0 % 997 + 5)
    xa, xb = max(0, x0), min(w, x1)
    tops = {}
    for xx in range(xa, xb):
        fy = floor_of(xx)
        if fy > y_top + 40:
            tops[xx] = max(y_top, fy - shore_h) - 7
    # corrugated iron bays: every third 64 px bay between the posts: vertical ridges, rust stains
    for post in range(x0 - (x0 % 64) + 64, x1 - 64, 64):
        if ((post // 64) % 3) != 1:
            continue
        for xx in range(post + 7, post + 61):
            if xx not in tops:
                continue
            fy = floor_of(xx)
            for yy in range(tops[xx] + 9, fy - 6):
                if solid[yy, xx] or img[yy, xx, 3] == 0:
                    continue
                ridge = (xx - post) % 6
                c = hx("#3b3a4c") if ridge < 2 else (hx("#2c2c3c") if ridge < 4 else hx("#23232f"))
                if hn(np.array([xx // 7]), np.array([yy // 9]), 83)[0] > 0.93:
                    c = hx("#3a2620")
                img[yy, xx, :3] = c
    # a ragged top: notches in the top courses and broken plank stubs
    for xx0 in range(xa + 6, xb - 14, 1):
        if xx0 not in tops or rng.rand() > 0.045:
            continue
        wd = int(rng.randint(5, 14))
        dp = int(rng.randint(3, 8))
        for k in range(wd):
            xx = xx0 + k
            if xx not in tops:
                continue
            for yy in range(tops[xx], tops[xx] + dp):
                if 0 <= yy < h and not solid[yy, xx] and img[yy, xx, 3] > 0:
                    img[yy, xx] = (0, 0, 0, 0)
    for xx0 in range(xa + 10, xb - 10, 23):
        if xx0 not in tops or rng.rand() > 0.5:
            continue
        hh = int(rng.randint(5, 11))
        for k in range(3):
            for yy in range(tops[xx0] - hh, tops[xx0]):
                if 0 <= yy < h and not solid[yy, xx0 + k]:
                    P.put(img, xx0 + k, yy, P.TIM[1] if k == 0 else (P.TIM[2] if k == 1 else P.TIM[0]))
        P.put(img, xx0 + 1, tops[xx0] - hh - 1, P.TIM[3])


def paint_all(piece, root: str) -> int:
    P.paint_gantry = gantry
    P.trench_back = trench_back
    return P.paint(piece, root, first_chunk=0, dress=dress, out_dir="art/arenas/wasteland/r42")


if __name__ == "__main__":
    root = sys.argv[1] if len(sys.argv) > 1 else "."
    sys.argv = [sys.argv[0], root]
    import importlib.util
    spec = importlib.util.spec_from_file_location("wl_build_mod", str(HERE.parent / "r41b" / "wl_build.py"))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)  # (wl_build.py runs its main only under __main__: it only defines build() here)
    from wl_shape import shape_piece
    pc = shape_piece(mod.build())
    n = paint_all(pc, root)
    print("n6", n, "chunks ->", "art/arenas/wasteland/r42/")
