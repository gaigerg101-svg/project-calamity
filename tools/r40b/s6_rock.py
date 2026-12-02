"""Run 40 lane B: S6's play-plane rock as STRATA AND SLABS, after tools/r37a/snow_play.py (lane A's painter, read only here).
The R38 painter tiled a 'slate' picture over every odd 640 px section of the mountain: on the far column (x 1920-2559) it read as horizontal smeared stripes with a
venetian-blind gradient and a straight seam at the shoulder (the lead, 20:13). Here every solid mass of the piece (the mouth's column, the cavern floor, the buttress, the
shoulder, the far column, the shelf) gets one world-aligned rock: strata 9-34 px thick that undulate, slabs 70-260 px long cut in every stratum (joints never aligned
between strata, each slab one tone off its neighbour), a lit top edge and a dark under-lip per stratum, fractures that wander down through 2-4 strata; it darkens with
depth from the faces in Bayer-dithered steps. The 3 px lip under every face (the painter's frost and lit edge) is kept; planks and chains outside the rock are untouched.
Same method as tools/r38w/mountain_r39.py's wall (the background), one ramp step lighter: the play plane is the nearest rock.
  python tools/r40b/s6_rock.py        (after: SNOW_DATA_NAME=mountain_r38 python tools/r37a/snow_play.py mountain)
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r37a"))
from snowkit import _names, palette  # noqa: E402

PIECE = "mountain"
BAY = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], dtype=np.float32) / 16.0


def chunk_polys(path: Path) -> list[list[tuple[float, float]]]:
    s = path.read_text(encoding="utf-8")
    m = re.search(r"^ground = (.*)$", s, re.M)
    out = []
    for pv in re.findall(r"PackedVector2Array\(([^)]*)\)", m.group(1) if m else ""):
        nums = [float(v) for v in pv.split(",") if v.strip()]
        out.append(list(zip(nums[0::2], nums[1::2])))
    return out


def vnoise(h: int, w: int, cell: int, seed: int) -> np.ndarray:
    g = np.random.RandomState(seed).rand(h // cell + 3, w // cell + 3).astype(np.float32)
    return np.asarray(Image.fromarray((g * 255).astype(np.uint8)).resize((w + 2 * cell, h + 2 * cell), Image.BICUBIC), dtype=np.float32)[cell:cell + h, cell:cell + w] / 255.0


def tones(w: int, h: int, top: int) -> np.ndarray:
    """World-aligned tone index (0 darkest .. 7) of the rock, before depth: strata, slabs, lit tops, dark under-lips, joints, fractures."""
    rs = np.random.RandomState(40)
    yy, xx = np.mgrid[0:h, 0:w]
    wy = yy + top
    n1 = vnoise(h, w, 90, 4)
    n2 = vnoise(h, w, 37, 5)
    u = wy + 9.0 * n1 + 3.0 * np.sin(xx / 61.0) + 2.0 * n2
    th = (9 + 25 * rs.rand(400) ** 1.5).astype(int)
    edges = np.cumsum(th) - 1400
    bi = np.searchsorted(edges, u)
    tone = 3 + ((bi * 7919 + 13) % 3)
    Lb = 70 + (bi * 104729) % 190
    ob = (bi * 7777) % 211
    wob = ((bi * 13 + yy // 7) % 3)
    sj = (xx + ob + wob) // Lb
    tone = tone + ((sj * 31 + bi * 17) % 3 - 1)
    up = np.zeros_like(bi)
    up[1:] = bi[:-1]
    dn = np.zeros_like(bi)
    dn[:-1] = bi[1:]
    top_edge = bi != up
    bot_edge = bi != dn
    tone = np.where(top_edge, tone + 2, tone)
    tone = np.where(bot_edge & ~top_edge, tone - 2, tone)
    joint = ((xx + ob + wob) % Lb) < 1
    tone = np.where(joint & ~top_edge, 0, tone)
    tone = np.clip(tone, 0, 7)
    for _ in range(w // 220 + 2):  # fractures through 2-4 strata
        x = int(rs.randint(20, w - 20))
        y = int(rs.randint(0, h - 1))
        for _s in range(int(rs.randint(60, 200))):
            if 0 <= y < h and 0 <= x < w:
                tone[y, x] = 0
                if rs.rand() < 0.35 and x + 1 < w:
                    tone[y, x + 1] = max(0, int(tone[y, x + 1]) - 2)
            y += 1
            x += int(rs.choice([-1, 0, 0, 1]))
    return tone


def main() -> int:
    d = json.loads((ROOT / "data" / "snow" / f"{PIECE}_r38.json").read_text(encoding="utf-8"))
    top, bottom, w = int(d["top"]), int(d["bottom"]), int(d["room_w"])
    h = bottom - top
    im = Image.new("L", (w, h), 0)
    dr = ImageDraw.Draw(im)
    for c in d["chunks"]:
        x0 = int(c["x0"])
        for poly in chunk_polys(ROOT / c["path"].replace("res://", "")):
            dr.polygon([(x + x0, y - top) for x, y in poly], fill=255)
    solid = np.array(im) > 0
    dist = ndi.distance_transform_edt(np.pad(solid, 1, constant_values=False))[1:-1, 1:-1]
    ramp = np.array(palette(_names("belltower", 1, 8)), dtype=np.uint8)  # 8 tones, dark to light (the wall behind uses 1..7: this plane is a step nearer)
    t = tones(w, h, top).astype(np.float32)
    yy, xx = np.mgrid[0:h, 0:w]
    q = np.clip((dist - 8.0) / 34.0, 0.0, 3.0)  # three steps darker over ~100 px of depth, dithered
    lo = np.floor(q)
    steps = lo + ((q - lo) > BAY[yy % 4, xx % 4])
    ti = np.clip(t - steps, 0, 7).astype(np.int32)
    rock = ramp[ti]
    body = solid & (dist > 3.0)
    n = 0
    for c in d["chunks"]:
        x0 = int(c["x0"])
        p = ROOT / "art" / "arenas" / "snow" / PIECE / "play" / (str(c["id"]) + ".png")
        a = np.array(Image.open(p).convert("RGBA"))
        cw = a.shape[1]
        b = body[:, x0:x0 + cw] & (a[..., 3] > 0)
        a[..., :3][b] = rock[:, x0:x0 + cw][b]
        Image.fromarray(a).save(p, optimize=True)
        n += int(b.sum())
    print("s6 rock: %d px repainted over %d chunks" % (n, len(d["chunks"])))
    print("s6 corbels: %d" % corbels(d, top))
    return 0


def _c(h: str) -> np.ndarray:
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)] + [255], dtype=np.uint8)


# a carved stone corbel driven into the cave wall (16 x 13 px; '.' empty, L lit top, M face, D dark face, U underside, S shadow, R ring, r ring's dark)
CORBEL = [
    "...LLLLLLLLLL...",
    "..LLLLLLLLLLLM..",
    "..MMMMMMMMMMMDS.",
    "..MMMMMMMMMMMDS.",
    "..MMMMMMMMMMDDS.",
    "...DMMMMMMMMDDS.",
    "....UUUUUUUUUSS.",
    ".....UUUUUUUSS..",
    "......UUUUUSS...",
    ".......rRr.S....",
    ".......R.R......",
    ".......rRr......",
]
CORBEL_COL = {"L": "767f9e", "M": "4a577f", "D": "2c3764", "U": "222b54", "S": "131833", "R": "8f8aa0", "r": "5e6a90"}


def corbels(d: dict, top: int) -> int:
    """The hanging walkways' chains (snow_play: two solid chains 150 px up from the board's ends, an 8 x 6 iron bracket at the top in mid air) hang from a stone corbel
    carved into the cave wall: the bracket becomes a corbel with a ring bolt, so nothing hangs from nothing (WORLD_RULES R10)."""
    cols = {k: _c(v) for k, v in CORBEL_COL.items()}
    dark = np.array([0x22, 0x2B, 0x54], dtype=np.uint8)
    lit = np.array([0x4A, 0x57, 0x7F], dtype=np.uint8)
    n = 0
    for c in d["chunks"]:
        x0 = int(c["x0"])
        p = ROOT / "art" / "arenas" / "snow" / PIECE / "play" / (str(c["id"]) + ".png")
        a = np.array(Image.open(p).convert("RGBA"))
        hh, cw = a.shape[:2]
        changed = False
        x1 = x0 + cw
        for (px, py, pw) in d.get("plats", []):
            cx0, cx1 = max(int(px), x0), min(int(px) + int(pw), x1)  # clipped at the chunk's cuts, as the chunk (and snow_play) has it
            if cx1 - cx0 <= 0:
                continue
            lx = cx0 - x0
            pw = cx1 - cx0
            y0 = int(py) - top
            for ex in (lx + 4, lx + int(pw) - 5):
                by_top, by_bot = y0 - 153, y0 - 148  # the bracket rows (y0 - 150 - 3 .. y0 - 150 + 2)
                if not (4 <= ex < cw - 4 and 0 <= by_top and by_bot < hh):
                    continue
                if not (np.array_equal(a[by_top, ex, :3], lit) and np.array_equal(a[by_bot, ex, :3], dark)):
                    continue
                a[by_top:by_bot + 1, ex - 4:ex + 4] = 0  # the old bracket
                oy = by_top - 6
                for r, row in enumerate(CORBEL):
                    for k, ch in enumerate(row):
                        if ch == ".":
                            continue
                        X, Y = ex - 8 + k, oy + r
                        if 0 <= X < cw and 0 <= Y < hh:
                            a[Y, X] = cols[ch]
                for Y in range(oy + len(CORBEL), y0):  # the chain runs on up into the ring
                    if a[Y, ex - 1, 3] == 0 and a[Y, ex, 3] == 0:
                        a[Y, ex - 1:ex + 1] = _c("5e6a90") if (Y % 6) else _c("222b54")
                n += 1
                changed = True
        if changed:
            Image.fromarray(a).save(p, optimize=True)
    return n


if __name__ == "__main__":
    sys.exit(main())
