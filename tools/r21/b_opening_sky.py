#!/usr/bin/env python3
"""Run 21 lane B (P1): the opening's storm sky in three parallax layers, composed from the kit; no mock-up is read.

  art/arenas/opening/r21/far.png   640 x 400  the deep sky: a cool night gradient lifted round the moon (upper right, the light source),
                                              far cloud strata rim-lit silver on the moon side, thin cirrus streaks (the
                                              calm band), the academy's bell tower far off on its crag in haze, small far islands
  art/arenas/opening/r21/mid.png   640 x 760  mid cloud banks and floating rock islands, kept to the screen's edges (a calm band in the
                                              middle where he falls)
  art/arenas/opening/r21/near.png  640 x 720  near dark storm cloud at the left and right edges, wraps vertically (the fast layer)

The room (rooms/finale/opening.gd, OpeningSkyStack) scrolls them at 3% / 8% / 30% of the debris field's scroll. Pieces: PixelLab
text-only (docs/pixellab_log_r21.md) + the shared kit clouds.

    python tools/r21/b_opening_sky.py         writes the three layers + proofs/r21/b/opening_sky_preview.png
"""
from __future__ import annotations

import math
import random
import sys
import zlib
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r18"))
import kit  # noqa: E402
import sky  # noqa: E402
from kit import Canvas, c  # noqa: E402

OUT = ROOT / "art" / "arenas" / "opening" / "r21"
MOON = (500, 70)  # the moon's centre in the far layer
W = 640


def _hex(h: str) -> tuple[int, int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255)


def pal(name: str) -> tuple[int, int, int, int]:
    import json
    if not hasattr(pal, "_m"):
        p = json.load(open(ROOT / "art/palette.json", encoding="utf-8"))
        pal._m = {e["name"]: _hex(e["hex"]) for e in p["master"] + p["extended"]}  # type: ignore[attr-defined]
    return pal._m[name]  # type: ignore[attr-defined]


def ramp(names: list[str], v: float, x: int, y: int) -> tuple[int, int, int, int]:
    """kit.ramp_at over full palette names (belltower_*, yard_*, ...): ordered 4x4 dither between neighbouring steps."""
    v = min(max(v, 0.0), 1.0) * (len(names) - 1)
    i = int(v)
    if i >= len(names) - 1:
        return pal(names[-1])
    f = v - i
    if f < 0.38 or f > 0.62:  # flat steps, dithered only in a narrow seam between them (a dithered sky read as dot noise in the 2x awakening)
        return pal(names[i + 1] if f > 0.5 else names[i])
    return pal(names[i + 1]) if (x + y) % 2 == 0 else pal(names[i])


def rim(im: Image.Image, light: tuple[int, int], cols: list[str], depth: int = 2, strength: float = 1.0) -> Image.Image:
    """A moonlit rim: opaque pixels whose neighbour toward the light is clear (the edge facing the moon) step up to `cols` (first =
    the outermost pixel). `light` is the unit step toward the light, e.g. (1, -1) for the upper right."""
    a = np.asarray(im.convert("RGBA")).copy()
    op = a[..., 3] > 0
    H, Wd = op.shape
    lx, ly = light
    for d in range(depth):
        sh = np.zeros_like(op)
        dx, dy = lx * (d + 1), ly * (d + 1)
        ys0, ys1 = max(0, -dy), min(H, H - dy)
        xs0, xs1 = max(0, -dx), min(Wd, Wd - dx)
        sh[ys0:ys1, xs0:xs1] = op[ys0 + dy:ys1 + dy, xs0 + dx:xs1 + dx]
        edge = op & ~sh
        if d == 0:
            first = edge
        else:
            edge = edge & ~first
        col = np.array(pal(cols[min(d, len(cols) - 1)])[:3], np.uint8)
        if strength < 1.0:  # sparse rim: every other pixel (the far clouds)
            yy, xx = np.mgrid[0:H, 0:Wd]
            edge = edge & (((xx + yy) % 2) == 0)
        a[edge, :3] = col
    return Image.fromarray(a, "RGBA")


def haze(im: Image.Image, k: float, to: str) -> Image.Image:
    a = np.asarray(im.convert("RGBA")).astype(np.float32)
    t = np.array(pal(to)[:3], np.float32)
    a[..., :3] = a[..., :3] * (1 - k) + t * k
    return Image.fromarray(a.clip(0, 255).astype(np.uint8), "RGBA")


def piece(name: str, gain: float = 1.0, gamma: float = 1.0, cap: float = 1.0, only: tuple | None = None, flip: bool = False) -> Image.Image:
    im = kit.load_piece(name)
    if flip:
        im = im.transpose(Image.FLIP_LEFT_RIGHT)
    return kit.snap(im, gain=gain, gamma=gamma, cap=cap, only=only)


def cloud(name: str, gain: float, seed: int, flip: bool = False) -> Image.Image:
    im = kit.load_piece(name)
    if name in ("pl_cloud_bank", "pl_cloud_storm", "pl_cloud_tower"):
        im = kit.round_ends(kit.ragged_bottom(im, 14, seed % 97), seed % 31)
    if flip:
        im = im.transpose(Image.FLIP_LEFT_RIGHT)
    return kit.snap(im, gain=gain, gamma=1.1, only=kit.CLOUD_FAMILIES)


def alpha01(im: Image.Image) -> Image.Image:
    a = np.asarray(im.convert("RGBA")).copy()
    a[..., 3] = np.where(a[..., 3] >= 128, 255, 0)
    return Image.fromarray(a, "RGBA")


# ------------------------------------------------------------------ far
def far() -> Canvas:
    H = 400
    cv = Canvas(W, H)
    mx, my = MOON
    # the sky: cool night from the top, lifted round the moon (the light), a dim rose glow low (the warm side)
    top = ["belltower_01", "belltower_02", "dream_01", "belltower_03", "dream_02"]
    for y in range(H):
        for x in range(W):
            v = 0.06 + 0.5 * (y / H) ** 1.3
            d = math.hypot((x - mx) * 0.8, (y - my) * 1.1)
            v += 0.45 * max(0.0, 1.0 - d / 230.0) ** 2
            cv.put(x, y, ramp(top, v, x, y))
    # (no warm horizon band: even thin and dithered it read as flat hills; the warm side is the tower's window and the lit moss)
    # thin far streaks across the middle (cirrus: long, 1-3 px, low contrast; depth in the calm band, never a shape)
    rng = random.Random(zlib.crc32(b"streaks21"))
    for k in range(16):
        y0 = rng.randint(50, 320)
        x0 = rng.randint(-40, W - 40)
        ln = rng.randint(50, 190)
        th = rng.choice((1, 2, 2, 3))
        drift = rng.choice((-1, 0, 0, 1))
        for i in range(ln):
            u = i / ln
            t = max(1, round(th * math.sin(u * math.pi) ** 0.6))
            x = x0 + i
            y = y0 + round(drift * u * 3)
            lit = max(0.0, 1.0 - math.hypot(x - mx, y - my) / 300.0)
            for j in range(t):
                col = "belltower_03" if j else ("belltower_05" if lit > 0.4 else "belltower_04")
                if 0 <= x < W and (j == 0 or (x + y) % 3):
                    cv.put(x, y + j, pal(col))
    # the moon, behind its own torn clouds (PixelLab), held under the hero's brightest values
    moon = kit.round_ends(kit.load_piece("pl21_moon_2"), 7)
    moon = kit.snap(moon, gain=0.9, cap=0.8, only=("belltower_", "dream_0", "night", "ink", "lavender", "steel", "arcanum_1"))
    cv.paste(moon, mx - 64, my - 64)
    # far cloud strata: high banks, sparse silver rim on the moon side, dim
    for name, x, y, g, s, fl in (("pl_cloud_bank", -120, 10, 0.5, 11, False), ("pl_cloud_bank", 370, 92, 0.52, 3, True),
                                 ("pl_cloud_storm", -170, 170, 0.55, 9, False), ("pl_cloud_bank", 480, 230, 0.56, 21, False)):
        cl = rim(cloud(name, g, s, fl), (1, -1), ["belltower_07", "belltower_06"], depth=1, strength=0.5)
        cv.paste(cl, x, y)
    # the bell tower, far off on its crag, in haze (its one window keeps a dim warm light)
    bt = Image.open(ROOT / "art/kit/src/pl21_belltower.png").convert("RGBA")
    bt = kit.load_piece_img(bt)
    bt = kit.snap(haze(bt, 0.42, "belltower_04"), gain=0.95)
    cv.paste(bt, 168, 34)
    # small far islands, hazier still
    for name, x, y, k, fl in (("pl21_farisl_0", 372, 236, 0.55, False), ("pl21_farisl_2", 560, 210, 0.58, True),
                              ("pl21_farisl_3", 440, 300, 0.5, False)):
        im = kit.load_piece(name)
        if fl:
            im = im.transpose(Image.FLIP_LEFT_RIGHT)
        cv.paste(kit.snap(haze(im, k, "belltower_04"), gain=0.9), x, y)
    # the academy far below, a skyline of spires on its rock in the haze (pl_spires, its castle only, hazed to the night), the low cloud over its foot
    sp = kit.load_piece("pl_spires").crop((0, 0, 320, 84))
    warm = np.asarray(sp.convert("RGBA")).astype(np.int32)
    lit = (warm[..., 0] > warm[..., 2] + 40) & (warm[..., 3] > 0)  # its lit windows: kept warm (the warm side of the night, far below)
    sp = kit.snap(haze(sp, 0.62, "belltower_02"), gain=0.8, only=("belltower_", "dream_0", "night", "ink", "yard_0"))
    spa = np.asarray(sp).copy()
    spa[lit] = np.array(pal("ichor_1"), np.uint8)
    sp = Image.fromarray(spa, "RGBA")
    cv.paste(sp, 170, 268)
    # a low cloud bank in front of the tower's crag foot (the tower stands in the storm, not on the frame's edge)
    for name, x, y, g, s in (("pl_cloud_storm", -60, 236, 0.6, 17), ("pl_cloud_bank", 300, 300, 0.58, 29), ("pl_cloud_storm", 420, 330, 0.55, 31)):
        cv.paste(rim(cloud(name, g, s), (1, -1), ["belltower_06"], depth=1), x, y)
    calm(cv, (320, 200), (230, 140), 0.8)
    return cv


def calm(cv: Canvas, centre: tuple[int, int], radii: tuple[int, int], k: float) -> None:
    """The band where he falls: an ellipse whose contrast is pulled toward one cool dark value (fading out at its rim), re-snapped."""
    a = np.asarray(cv.im).astype(np.float32)
    H, Wd = a.shape[:2]
    yy, xx = np.mgrid[0:H, 0:Wd]
    d = np.sqrt(((xx - centre[0]) / radii[0]) ** 2 + ((yy - centre[1]) / radii[1]) ** 2)
    w = np.clip(1.4 - d, 0, 1)[..., None] * k
    rgb = a[..., :3]
    L = (0.299 * rgb[..., 0] + 0.587 * rgb[..., 1] + 0.114 * rgb[..., 2])[..., None]
    tgt = np.concatenate([L * 0.7 + 8, L * 0.72 + 10, L * 0.95 + 26], -1)  # cool, a step darker
    tgt = 0.4 * tgt + 0.6 * np.array(pal("belltower_02")[:3], np.float32)
    a[..., :3] = rgb * (1 - w) + tgt * w
    op = a[..., 3] > 0
    im = kit.snap(Image.fromarray(a.clip(0, 255).astype(np.uint8), "RGBA"))
    arr = np.asarray(im).copy()
    arr[~op] = 0
    cv.im = Image.fromarray(arr)
    cv.px = cv.im.load()


# ------------------------------------------------------------------ mid
def mid() -> Canvas:
    H = 760
    cv = Canvas(W, H)
    # cloud banks at the edges, rim-lit from the upper right
    for name, x, y, g, s, fl in (("pl_cloud_bank", -170, 40, 0.7, 41, False), ("pl_cloud_tower", 470, 110, 0.7, 43, True),
                                 ("pl_cloud_storm", -150, 330, 0.72, 47, False), ("pl_cloud_bank", 480, 420, 0.7, 53, True),
                                 ("pl_cloud_puff", -60, 600, 0.75, 59, False), ("pl_cloud_storm", 470, 650, 0.7, 61, True)):
        cv.paste(rim(cloud(name, g, s, fl), (1, -1), ["belltower_08", "belltower_07"], depth=2), x, y)
    # floating islands at mid distance, a little hazed (they pass him, he never stands on them)
    for name, x, y, k, fl in (("pl21_island_1", -40, 240, 0.28, False), ("pl21_island_3", 500, 290, 0.3, True),
                              ("pl21_island_0", 10, 520, 0.3, True), ("pl21_island_2", 520, 590, 0.32, False)):
        im = kit.load_piece(name)
        if fl:
            im = im.transpose(Image.FLIP_LEFT_RIGHT)
        im = kit.snap(haze(im, k + 0.2, "belltower_03"), gain=0.7)  # hazier than the footholds: never mistaken for one
        cv.paste(rim(im, (1, -1), ["belltower_06"], depth=1), x, y)
    kit.drop_small(cv, 60)
    calm(cv, (320, 260), (200, 300), 0.7)  # whatever drifts into his band goes quiet
    return cv


# ------------------------------------------------------------------ near
def near() -> Canvas:
    """Dark storm cloud at the screen's edges, the silhouettes of the nearest weather (kit cloud pieces, near-black, a cool rim on the
    moon side); tiles vertically: a piece that crosses the bottom is pasted again at the top."""
    H = 720
    cv = Canvas(W, H)
    rows = (("pl_cloud_storm", -200, 30, False, 71), ("pl_cloud_bank", 470, 150, True, 73), ("pl_cloud_tower", -190, 300, False, 79),
            ("pl_cloud_storm", 480, 420, True, 83), ("pl_cloud_bank", -210, 560, False, 89), ("pl_cloud_tower", 500, 640, True, 97))
    for name, x, y, fl, seed in rows:
        cl = cloud(name, 0.32, seed, fl)
        cl = rim(cl, (1, -1), ["belltower_04"], depth=1, strength=0.5 if x > 0 else 1.0)
        cv.paste(cl, x, y)
        if y + cl.height > H:
            cv.paste(cl, x, y - H)
    return cv


# ------------------------------------------------------------------ the footholds (the room skins its own debris pieces with these)
TOPPAD = 4  ## rows kept above the standing row (the island's lit rim); the room draws each at (0, -TOPPAD) on its piece


def widen(im: Image.Image, x0: int, x1: int, stand: int, w: int, seed: int) -> Image.Image:
    """The opaque top x0..x1 (inclusive) of a piece, widened to exactly w columns by repeating slices of its middle (each slice from a
    different place, so no run repeats), cropped from TOPPAD rows over its standing row."""
    a = np.asarray(im.convert("RGBA"))
    a = a[:, x0:x1 + 1]
    rng = random.Random(seed)
    while a.shape[1] < w:
        need = min(w - a.shape[1], 12)
        mid = a.shape[1] // 2 + rng.randint(-20, 20)
        src = rng.randint(a.shape[1] // 4, a.shape[1] * 3 // 4 - need)
        a = np.concatenate([a[:, :mid], a[:, src:src + need], a[:, mid:]], 1)
    a = a[max(0, stand - TOPPAD):]
    out = Image.fromarray(np.ascontiguousarray(a), "RGBA")
    return alpha01(out)


def footholds() -> dict:
    out = {}
    # whole islands, never widened (repeated slices showed seams): the room sizes each lesson's foothold to its island's top
    for k, (name, x0, x1, stand, fl) in enumerate((("pl21_island_0", 22, 137, 17, False), ("pl21_island_2", 30, 129, 17, True),
                                                   ("pl21_island_0", 22, 137, 17, True))):
        im = kit.load_piece(name)
        if fl:
            im = im.transpose(Image.FLIP_LEFT_RIGHT)
            x0, x1 = im.width - 1 - x1, im.width - 1 - x0
        im = kit.snap(im, gain=0.84)
        out[f"island_{k}"] = widen(im, x0, x1, stand, 0, 7 + k)
    # the islets (the drift lesson's stones): five different ones (the lead: the four cones looked alike), each cropped to its own width
    # (the room centres it on its 48 px stone) from TOPPAD rows over its standing row
    for k, (name, x0, x1, stand, g, fl) in enumerate((("pl21_islet_3", 7, 55, 7, 0.62, False), ("pl21_islet_ma9", 3, 60, 19, 0.7, False),
                                                       ("pl21_islet_ro0", 3, 61, 13, 0.55, False), ("pl21_islet_ma12", 4, 59, 18, 0.7, True),
                                                       ("pl21_islet_ro10", 6, 58, 9, 0.55, True))):
        im = kit.load_piece(name)
        if fl:
            im = im.transpose(Image.FLIP_LEFT_RIGHT)
            x0, x1 = im.width - 1 - x1, im.width - 1 - x0
        im = kit.snap(im, gain=g)
        a = np.asarray(im)[:, x0:x1 + 1]
        out[f"islet_{k}"] = alpha01(Image.fromarray(np.ascontiguousarray(a[max(0, stand - TOPPAD):]), "RGBA"))
    return out


def preview(f: Canvas, m: Canvas, n: Canvas, scroll: int) -> Image.Image:
    out = Image.new("RGBA", (640, 360), pal("night"))
    out.alpha_composite(f.im.crop((0, int(scroll * 0.015), 640, int(scroll * 0.015) + 360)))
    mo = int(scroll * 0.08)
    out.alpha_composite(m.im.crop((0, mo, 640, mo + 360)))
    no = int(scroll * 0.3) % 720
    tile = Image.new("RGBA", (640, 1440))
    tile.alpha_composite(n.im, (0, 0))
    tile.alpha_composite(n.im, (0, 720))
    out.alpha_composite(tile.crop((0, no, 640, no + 360)))
    return out


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    f, m, n = far(), mid(), near()
    for cv, name, used in ((f, "far", ["pl21_moon_2", "pl21_belltower", "pl21_farisl_0", "pl21_farisl_2", "pl21_farisl_3", "pl_cloud_wisp",
                                       "pl_cloud_bank", "pl_cloud_storm", "pl_spires", "code: gradient, rim light, calm band"]),
                           (m, "mid", ["pl21_island_0", "pl21_island_1", "pl21_island_2", "pl21_island_3", "pl_cloud_bank", "pl_cloud_tower",
                                       "pl_cloud_storm", "pl_cloud_puff", "code: rim light"]),
                           (n, "near", ["code: periodic edge cloud"])):
        p = OUT / f"{name}.png"
        cv.save(p)
        kit.record(p, "tools/r21/b_opening_sky.py", used)
        print("wrote", p.relative_to(ROOT), cv.im.size)
    # the hand catch's sky (P4): the same far and mid layers, flattened, so the cut lands in the sky he was falling through
    cs = Image.new("RGBA", (640, 400), pal("night"))
    cs.alpha_composite(f.im)
    cs.alpha_composite(m.im.crop((0, 0, 640, 400)))
    cs.alpha_composite(n.im.crop((0, 0, 640, 400)))
    cs = alpha01(cs)
    cs.save(OUT / "catch_sky.png")
    kit.record(OUT / "catch_sky.png", "tools/r21/b_opening_sky.py", ["far.png + mid.png + near.png (this script)"])
    fh = footholds()
    for name, im in fh.items():
        p = OUT / "pieces" / f"{name}.png"
        p.parent.mkdir(parents=True, exist_ok=True)
        im.save(p)
        kit.record(p, "tools/r21/b_opening_sky.py", ["pl21_island_0", "pl21_island_2"] if name.startswith("island") else ["pl21_islet_3", "pl21_islet_ma9", "pl21_islet_ro0", "pl21_islet_ma12", "pl21_islet_ro10"])
    print("wrote", len(fh), "footholds")
    pdir = ROOT / "proofs" / "r21" / "b"
    pdir.mkdir(parents=True, exist_ok=True)
    row = Image.new("RGBA", (644 * 3, 360), (0, 0, 0, 255))
    for i, s in enumerate((0, 1200, 2400)):
        row.alpha_composite(preview(f, m, n, s), (i * 644, 0))
    row.save(pdir / "opening_sky_preview.png")


if __name__ == "__main__":
    main()
