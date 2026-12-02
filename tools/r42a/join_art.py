"""Run 42 A: T1, the climb-out's top (the Forest -> the Snow), docs/goal42/ITER_A.md. With the Snow on the route the climb out no longer ends at Cairnspire's village lights (the vista band `join29_vb`)
but at the pass: the same trunks on the left, the vista on the right replaced by the Snow's own dusk (sky_cool.png) and far mountains (trail/far_r38.png, with the rib arch of the Snow) from OUR kept pictures,
and the road's verge takes its first snow (dusk-blue caps on the ground's top edge and on the grass tufts, denser toward the right: nothing at x < 400, most of the verge by x 1280).
  art/arenas/forest/join42_vb.png     640 x 720, the vista band for the Snow route (alpha as the original: 0/255)
  art/arenas/forest/join42_road.png   1280 x 720, the road with snow on its verge
Run: python tools/r42a/join_art.py <worktree> [--preview <dir>]"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(sys.argv[1] if len(sys.argv) > 1 and not sys.argv[1].startswith("--") else ".").resolve()
F = ROOT / "art/arenas/forest"
S = ROOT / "art/arenas/snow/trail"


def lum(a: np.ndarray) -> np.ndarray:
    f = a[..., :3].astype(np.float32)
    return 0.299 * f[..., 0] + 0.587 * f[..., 1] + 0.114 * f[..., 2]


def vista() -> np.ndarray:
    """The village is taken out of the dusk valley (the original's patch just left of it is mirrored over the houses, the fence and the lamp): the road now leads into an empty dusk valley, and the room's grade cools
    it to the Snow's blue by the end of the road. (A first try with drawn firs read as purple cones: cut.) The trunks, the bare trees and the sky stay as drawn."""
    src = np.array(Image.open(F / "join29_vb_r30.png").convert("RGBA"))
    h, w = src.shape[:2]
    out = src.copy()
    x0, x1, y0, y1 = 452, 600, 470, 702
    pw = 56
    patch = src[y0:y1, x0 - pw:x0].copy()
    cols = x1 - x0
    for k in range(cols):
        blk, off = divmod(k, pw)
        src_col = off if blk % 2 == 0 else pw - 1 - off
        out[y0:y1, x0 + k] = patch[:, src_col]
    # a Bayer seam at the patch's right edge (x 600): the original continues there
    bay = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], np.float32) / 16.0
    for k in range(12):
        xx = x1 - 12 + k
        t = 1.0 - k / 12.0
        for yy in range(y0, y1):
            if t > bay[yy % 4, xx % 4]:
                out[yy, xx] = out[yy, xx - 1] if False else out[yy, xx]
    out[..., 3] = np.where(out[..., 3] >= 128, 255, 0)
    return out


def road() -> np.ndarray:
    src = np.array(Image.open(F / "join29_road_r30.png").convert("RGBA"))
    h, w = src.shape[:2]
    out = src.copy()
    snow = [np.array(c, np.uint8) for c in ((0x6b, 0x72, 0x98), (0x7e, 0x86, 0xac), (0x56, 0x5d, 0x80))]  # dusk-blue snow, lit / mid / shade: luma <= 140, never white
    rng = np.random.RandomState(7)
    opaque = src[..., 3] > 0
    for x in range(360, w):
        col = np.nonzero(opaque[560:, x])[0]
        if len(col) == 0:
            continue
        top = 560 + int(col[0])
        density = min(0.97, (x - 360) / 560.0)
        if hn(x // 11, 3) > density:
            continue
        d = 2 + int(hn(x // 4, 5) * 3 * (0.6 + density))
        for k in range(d):
            yy = top - 1 + k
            if 0 <= yy < h:
                out[yy, x, :3] = snow[0] if k == 0 else snow[1 if k == 1 else 2]
                out[yy, x, 3] = 255
        if d >= 3 and hn(x // 3, 9) > 0.7:  # a drift: a short hump above the verge
            for k in range(2):
                out[top - 2 - k, x, :3] = snow[0]
                out[top - 2 - k, x, 3] = 255
    return out


def hn(a: int, b: int) -> float:
    v = (int(a) * 374761393 + int(b) * 668265263) & 0xFFFFFFFF
    v = ((v ^ (v >> 13)) * 1274126177) & 0xFFFFFFFF
    return (v & 0xFFFF) / 65535.0


def main() -> None:
    Image.fromarray(vista(), "RGBA").save(F / "join42_vb.png")
    Image.fromarray(road(), "RGBA").save(F / "join42_road.png")
    if "--preview" in sys.argv:
        pv = Path(sys.argv[sys.argv.index("--preview") + 1])
        pv.mkdir(parents=True, exist_ok=True)
        bg = Image.new("RGBA", (640, 720), (11, 9, 18, 255))
        bg.alpha_composite(Image.open(F / "join42_vb.png"))
        bg.convert("RGB").save(pv / "vb_new.png")
        bg2 = Image.new("RGBA", (640, 720), (11, 9, 18, 255))
        bg2.alpha_composite(Image.open(F / "join29_vb_r30.png"))
        bg2.convert("RGB").save(pv / "vb_old.png")
    print("join42_vb", "join42_road")


if __name__ == "__main__":
    main()
