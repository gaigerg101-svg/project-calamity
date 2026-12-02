"""Run 42 A: the art of the Wasteland's two ARRIVALS (docs/goal42/ITER_A.md T2 and T3), all from our own kept pictures and the Rib Gate's own bone drawing; nothing from a mock-up, no PixelLab.
  art/arenas/wasteland/r42/ribtip.png    T2: the Rib Gate's rib, its broken tip fallen across the first Wasteland screen (mountain_r39.bone: the same bone, lying, thick, snow in its hollows). World-locked layer
                                         behind the play picture (the ash covers its foot).
  art/arenas/wasteland/r42/mid_arr.png   T3: the mid band continued past Run 41's 2500 px (placed at x 2500, scroll 0.15): the trench line again, the Fortress mesa seen close, and the MAST far off
                                         (the kit derrick's lattice + a lamp-room cage: the tower he will fight under), the ground row on y 292 like the rest of the band.
  art/arenas/wasteland/r42/near_arr.png  T3: the near band continued past 4400 px (placed at x 4400, scroll 0.3): the same near pieces in the same rotation.
Run: python tools/r42a/arrive_art.py <worktree>"""
from __future__ import annotations

import os
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "r41b"))
sys.path.insert(0, str(HERE.parent / "r38w"))
sys.path.insert(0, str(HERE.parent / "r37a"))
sys.path.insert(0, str(HERE))
import wl_bands as B  # noqa: E402  (ROOT = argv[1])
import eye_paint as EP  # noqa: E402

ROOT = Path(sys.argv[1] if len(sys.argv) > 1 else ".").resolve()
A = ROOT / "art/arenas/wasteland"
OUT = A / "r42"


def ribtip() -> np.ndarray:
    """The Rib Gate's rib, its broken tip fallen: a bone that rises off the ground at its free end (the lead's note on head 2: it read as a smooth grey dome, a boulder or a beached whale): the root buried in the
    ash on the left, the shaft climbing toward the right, a JAGGED break with dark porous marrow showing on its end face, a frost seam along the top edge, transverse cracks with a dark pit or two. Thinner than
    head 2's (wmul 1.25: the size of a tree trunk lying, not a bus). The same `mountain_r39.bone` the Rib Gate and S6 use."""
    import mountain_r39 as M
    w, h = 470, 175
    rib = M.bone(w, h, seed=61, wmul=1.25, ctrl=((-60.0, 190.0), (110.0, 160.0), (290.0, 105.0), (440.0, 36.0)), brk=0.93)
    m = rib[..., 3] > 0
    f = rib[..., :3].astype(np.float32) * 0.86
    out = np.zeros((h, w, 4), np.uint8)
    out[..., :3] = np.clip(f, 0, 255).astype(np.uint8)
    out[..., 3] = np.where(m, 255, 0)
    ys, xs = np.nonzero(m)
    top = {}
    bot = {}
    for y, x in zip(ys, xs):
        if x not in top or y < top[x]:
            top[x] = y
        if x not in bot or y > bot[x]:
            bot[x] = y
    frost = np.array([0x8a, 0x96, 0xb8], np.uint8)  # a frost seam: pale dusk-blue (luma <= 150), never white
    frost2 = np.array([0x6a, 0x74, 0x96], np.uint8)
    for x, y in top.items():
        if (x // 2) % 3 != 2:
            out[y, x, :3] = frost
            if (x // 5) % 2 == 0 and y + 1 < h and m[y + 1, x]:
                out[y + 1, x, :3] = frost2
    # transverse cracks (dark, 1 px, a jitter) every ~46 px, and two pits with a lit lip
    rng = np.random.RandomState(7)
    ink = np.array([0x1a, 0x15, 0x26], np.uint8)
    xmax = max(top)
    for cx in range(40, xmax - 30, 46):
        if cx not in top:
            continue
        yy = top[cx] + 1
        xj = cx
        while yy < bot.get(xj, 0) - 1 and 0 <= xj < w and m[yy, xj]:
            out[yy, xj, :3] = ink
            yy += 1
            xj += int(rng.randint(-1, 2))
    for px in (150, 275):
        if px in top:
            py = (top[px] + bot[px]) // 2
            out[py:py + 3, px:px + 4, :3] = ink
            out[py - 1, px:px + 3, :3] = np.array([0x6b, 0x66, 0x82], np.uint8)
    # the break: the end face (the last 16 columns) shows MARROW: a dark porous core with lit specks, a pale rim around it, the silhouette jagged (bone() cut it obliquely already)
    for x in range(max(top) - 15, max(top) + 1):
        col = np.nonzero(m[:, x])[0]
        if len(col) < 5:
            continue
        a, b = col[0], col[-1]
        for y in range(a + 2, b - 1):
            n = (x * 7 + y * 13) % 11
            out[y, x, :3] = np.array([0x2a, 0x23, 0x35], np.uint8) if n > 2 else np.array([0x4a, 0x41, 0x58], np.uint8)
            if (x + y) % 5 == 0:
                out[y, x, :3] = np.array([0x6b, 0x5a, 0x6e], np.uint8)
        out[a, x, :3] = np.array([0xa8, 0x9f, 0xb8], np.uint8)
        out[b, x, :3] = np.array([0xa8, 0x9f, 0xb8], np.uint8)
    # two splinters beyond the break
    ex = max(top)
    for k in range(7):
        yy = top[ex] + 1 + k
        if 0 <= yy < h and ex + 1 + (k % 3) < w:
            out[yy, ex + 1 + (6 - k) // 2, :3] = np.array([0xa8, 0x9f, 0xb8], np.uint8)
            out[yy, ex + 1 + (6 - k) // 2, 3] = 255
    return out


def mast_silhouette(h: int = 230, w: int = 130) -> np.ndarray:
    """The derrick's lattice with a lamp-room cage on its crown (a dark box with ribs: the place the Eye sits), graded to a dim band tone; its foot is hidden by the mound it stands on."""
    d = EP.derrick(str(ROOT))  # 86 x 135, night tones
    out = np.zeros((h, w, 4), np.uint8)
    cx = w // 2
    top = 66
    x0 = cx - d.shape[1] // 2
    out[top:top + d.shape[0], x0:x0 + d.shape[1]] = d
    cage = np.array([0x16, 0x12, 0x22], np.uint8)  # the lamp room is the darkest thing on the tower (no pale panes: it is a dead lamp), ribbed, roofed, joined to the lattice by a collar
    rib = np.array([0x2a, 0x23, 0x38], np.uint8)
    out[top - 38:top - 2, cx - 34:cx + 34, :3] = cage
    out[top - 38:top - 2, cx - 34:cx + 34, 3] = 255
    for rx in (cx - 34, cx - 12, cx + 10, cx + 30):
        out[top - 38:top - 2, rx:rx + 4, :3] = rib
    out[top - 4:top - 2, cx - 38:cx + 38, :3] = rib
    out[top - 4:top - 2, cx - 38:cx + 38, 3] = 255
    for k in range(14):  # a pitched roof
        out[top - 52 + k, cx - 38 + k * 2:cx + 38 - k * 2, :3] = rib if k % 5 else np.array([0x3a, 0x33, 0x4e], np.uint8)
        out[top - 52 + k, cx - 38 + k * 2:cx + 38 - k * 2, 3] = 255
    out[top - 66:top - 52, cx, :3] = rib
    out[top - 66:top - 52, cx, 3] = 255
    return out


def mid_arr() -> np.ndarray:
    G = 292
    W = 800
    mid = np.zeros((620, W, 4), np.uint8)
    d = B.haze(B.snap(Image.open(os.path.join(B.RAW, "wl_mid_d_raw.png"))), 0.30)
    gr = B.ground_row(d)
    # the trench line again (the right part of mid_d: dugout doors, the shored line), then the ground row: its first 24 px are a Bayer seam against the band's end
    B.blend_into(mid, d[:, 0:520], 0, G - gr, 24)  # the left part of mid_d (the watchtower, the chimney, the shored line); the mesa and the wall stay out: the mast stands in their place
    ms = mast_silhouette()
    # the mast stands on the ground row at x 640 (a dark mound hides its foot)
    ox, oy = 430 - ms.shape[1] // 2, G - ms.shape[0] + 14  # screen x = px - 0.15 (camera x - 320): ~500 from camera x 16300, entering the right edge at ~15600
    for yy in range(ms.shape[0]):
        for xx in range(ms.shape[1]):
            if ms[yy, xx, 3]:
                mid[oy + yy, ox + xx] = ms[yy, xx]
    B.extend_down(mid, G, 620, (0x2c, 0x28, 0x38), start=30, span=120)
    return mid


def near_arr() -> np.ndarray:
    NW = 5400
    NH = 340 + 220
    na = B.snap(Image.open(os.path.join(A, "near_a.png")))
    nc = B.snap(Image.open(os.path.join(A, "near_c.png")))
    near = np.zeros((NH, NW, 4), np.uint8)
    BOT = 340
    x = 0
    k = 0
    order = [(na, False), (nc, False), (na, True), (nc, True)]
    while x < NW - 200:  # the same rotation as wl_bands.py, run on past 4400
        pic, flip = order[k % 4]
        arr = pic[:, ::-1] if flip else pic
        near_h = arr.shape[0]
        B.blend_into(near, arr, x, BOT - near_h, 0)
        x += arr.shape[1] + (70 if pic is nc else 36) + (0 if k % 4 != 3 else 60)
        k += 1
    B.extend_down(near, BOT - 60, NH, (0x1d, 0x1b, 0x29), start=40, span=100, top_k=0.9)
    return near[:, 4400:]


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    Image.fromarray(ribtip(), "RGBA").save(OUT / "ribtip.png")
    Image.fromarray(mid_arr(), "RGBA").save(OUT / "mid_arr.png")
    na = near_arr()
    Image.fromarray(na, "RGBA").save(OUT / "near_arr.png")
    print("ribtip", "mid_arr", mid_arr().shape, "near_arr", na.shape)


if __name__ == "__main__":
    main()
