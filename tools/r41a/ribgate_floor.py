"""Run 41 lane A: THE RIB GATE's floor (the join's play pictures), repainted from the layout's own polygons after tools/r37a/snow_play.py (SNOW_DATA_NAME=join_r38 ... join).
Run 40's join floor was a flat near-white mauve block on the left half (one colour, 117,100,111) and a cobble texture on the right (SNOW_AUDIT J1: "the near-white pink floor strip"). Here:
  x 0 -> 260   snow at dusk: a lit 2 px rim (belltower_08/07), 13 px of dusk-blue snow (06..05) with dithered drifts, dark frozen earth under it (04..03), strata
  x 260 -> 960 the snow thins (its depth falls from 13 px to 2 px of patches), the body goes to ASH: dusk-grey strata (gate_04..07), a dim warm rim (gate_08/07)
  x 960 -> 1280 ash all the way, stubble (dead grass cut short, 3-9 px blades with a lit tip) thickening to the right, a few charred stumps. Luma stays under 130 (never white).
  python tools/r41a/ribgate_floor.py          (after snow_play join)
The ash ramp (B's first Wasteland screen continues it): gate_04 #383345, gate_05 #4b4357, gate_06 #5f5465, gate_07 #75646f, gate_08 #8d7578.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r37a"))
sys.path.insert(0, str(ROOT / "tools" / "r40b"))
import s6_rock as S  # noqa: E402

BAY = S.BAY


def c(h: str) -> np.ndarray:
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], dtype=np.uint8)


SNOW = [c(h) for h in ("5e6a90", "4a577f", "394572", "394572", "2c3764", "2c3764", "222b54")]  # rim, rim2, then the snow body
EARTH_N = [c(h) for h in ("222b54", "1a2142", "222b54", "1a2142", "131833")]
ASH = [c(h) for h in ("5f5465", "4b4357", "383345", "4b4357", "383345", "292636")]
ASH_RIM = [c("8d7578"), c("75646f")]
BLADE, TIP, STUMP = c("383345"), c("75646f"), c("1d1b29")


def main() -> int:
    d = json.loads((ROOT / "data" / "snow" / "join_r38.json").read_text(encoding="utf-8"))
    W, H = int(d["room_w"]), int(d["bottom"]) - int(d["top"])
    top = int(d["top"])
    im = Image.new("L", (W, H), 0)
    dr = ImageDraw.Draw(im)
    for ch in d["chunks"]:
        for poly in S.chunk_polys(ROOT / ch["path"].replace("res://", "")):
            dr.polygon([(x + int(ch["x0"]), y - top) for x, y in poly], fill=255)
    solid = np.array(im) > 0
    y0 = np.where(solid.any(0), solid.argmax(0), H)
    rs = np.random.RandomState(41)
    xs = np.arange(W)
    k = np.clip((xs - 260.0) / 700.0, 0.0, 1.0)
    n1 = np.convolve(rs.rand(W + 40), np.ones(9) / 9.0, mode="same")[20:20 + W]
    n2 = np.convolve(rs.rand(W + 40), np.ones(23) / 23.0, mode="same")[20:20 + W]
    snow_depth = np.clip(13.0 * (1.0 - k) ** 1.2 + 6.0 * (n2 - 0.5) * (1.0 - 0.6 * k) + 2.0 * (n1 > 0.52) * k, 0.0, 17.0)
    yy, xx = np.mgrid[0:H, 0:W]
    dep = yy - y0[None, :]
    out = np.zeros((H, W, 4), dtype=np.uint8)
    # patches, not stripes (the lead, head 2: "4-5 smooth parallel sine-wave colour bands"): a tone field from two value noises, wide and low (30 x 9 cells, 9 x 3), broken by single lighter flecks
    # and short dark cracks; the ramp index is the field's value (dithered at the patch edges), a step darker with depth
    def vn(cx_: int, cy_: int, seed: int) -> np.ndarray:
        g = np.random.RandomState(seed).rand(H // cy_ + 3, W // cx_ + 3).astype(np.float32)
        im_ = Image.fromarray((g * 255).astype(np.uint8)).resize((W + 2 * cx_, H + 2 * cy_), Image.BICUBIC)
        return np.asarray(im_, dtype=np.float32)[cy_:cy_ + H, cx_:cx_ + W] / 255.0

    field = 0.55 * vn(30, 9, 3) + 0.30 * vn(11, 4, 4) + 0.15 * vn(5, 2, 5)
    field = np.clip((field - 0.5) * 1.8 + 0.5, 0.0, 1.0)
    base_i = np.floor(field * 4.99 + (BAY[yy % 4, xx % 4] - 0.5) * 0.9 - np.clip((dep - 16) / 36.0, 0.0, 1.5)).astype(int)
    band = base_i
    kk = k[None, :]
    mixa = BAY[yy % 4, xx % 4] < np.clip((kk - 0.05) * 1.6, 0.0, 1.0)  # ash takes over from the left to x ~ 960
    body_n = np.stack([EARTH_N[i] for i in range(len(EARTH_N))])[np.clip(band, 0, len(EARTH_N) - 1)]
    body_a = np.stack([ASH[i] for i in range(len(ASH))])[np.clip(band, 0, len(ASH) - 1)]
    body = np.where(mixa[..., None], body_a, body_n)
    # snow over the earth: its depth by column, a dithered lower edge
    sdep = snow_depth[None, :]
    in_snow = (dep >= 2) & (dep < sdep) | ((dep >= sdep) & (dep < sdep + 3) & (BAY[yy % 4, xx % 4] < 0.5) & (sdep > 1.0))
    snow_i = np.clip((dep - 2) // 4, 0, 4) + 2
    snow_col = np.stack(SNOW)[np.clip(snow_i, 2, 6)]
    col = np.where(in_snow[..., None], snow_col, body)
    # the rim: two rows, snow blue where snow lies (depth >= 4), ash rose-grey where it does not
    snowy = (snow_depth[None, :] >= 4.0) | ((n1[None, :] > 0.6) & (k[None, :] < 0.5))
    col = np.where(((dep == 0) & snowy[0:1])[..., None], SNOW[0], col)
    col = np.where(((dep == 1) & snowy[0:1])[..., None], SNOW[1], col)
    col = np.where(((dep == 0) & ~snowy[0:1])[..., None], ASH_RIM[0], col)
    col = np.where(((dep == 1) & ~snowy[0:1])[..., None], ASH_RIM[1], col)
    # depth: darken in dithered steps below 40 px
    q = np.clip((dep - 34.0) / 30.0, 0.0, 2.0)
    lo = np.floor(q)
    dark = (lo + ((q - lo) > BAY[yy % 4, xx % 4])).astype(int)
    darker = np.where(mixa[..., None], np.stack(ASH)[np.clip(band + dark, 0, 5)], np.stack(EARTH_N)[np.clip(band + dark, 0, 4)])
    col = np.where((dark > 0)[..., None], darker, col)
    body_mask = solid & (dep >= 0)
    out[body_mask, :3] = col[body_mask]
    out[body_mask, 3] = 255
    # stubble and stumps above the rim
    for x in range(4, W - 4):
        dens = 0.05 + 0.55 * k[x]
        if rs.rand() < dens * 0.45 and y0[x] < H:
            hgt = int(rs.randint(3, 10))
            lean = int(rs.randint(-2, 3))
            for j in range(hgt):
                X = x + int(round(lean * j / max(1, hgt)))
                Y = y0[x] - 1 - j
                if 0 <= X < W and 0 <= Y < H and not solid[Y, X]:
                    out[Y, X, :3] = TIP if j >= hgt - 1 else BLADE
                    out[Y, X, 3] = 255
    # clods: the lip is never a ruler line: bumps 2-4 px high, 4-9 px wide, every 7-22 px, in the lip's own colour (the walk line is unchanged: the bumps are art over it)
    x = 6
    while x < W - 12:
        wd = int(rs.randint(4, 10))
        ht = int(rs.randint(2, 5))
        for dx in range(wd):
            X = x + dx
            if y0[X] >= H:
                continue
            hh = int(round(ht * np.sqrt(max(0.0, 1.0 - ((dx - wd / 2.0) / (wd / 2.0 + 0.5)) ** 2))))
            snowy_x = snow_depth[X] >= 4.0
            for j in range(hh):
                Y = y0[X] - 1 - j
                if 0 <= Y < H and not solid[Y, X]:
                    out[Y, X, :3] = (SNOW[0] if j == hh - 1 else SNOW[2]) if snowy_x else (ASH_RIM[0] if j == hh - 1 else ASH_RIM[1] if j == hh - 2 else ASH[1])
                    out[Y, X, 3] = 255
        x += wd + int(rs.randint(3, 16))
    for sx, sw, sh in ((190, 13, 8), (452, 11, 7), (688, 15, 9), (934, 12, 7), (1128, 14, 8)):  # stones: a rounded rock on the lip, lit upper left, a dark underside, a snow cap on the left of the gate
        for dx in range(sw):
            X = sx + dx
            if X >= W or y0[X] >= H:
                continue
            hh = int(round(sh * np.sqrt(max(0.0, 1.0 - ((dx - sw / 2.0) / (sw / 2.0 + 0.3)) ** 2))))
            for j in range(hh):
                Y = y0[X] + 1 - 1 - j
                if 0 <= Y < H:
                    top_row = j == hh - 1
                    col = ASH_RIM[0] if top_row and dx < sw * 0.6 else (ASH_RIM[1] if top_row else (ASH[0] if dx < sw * 0.35 else (ASH[1] if dx < sw * 0.75 else ASH[2])))
                    if top_row and sx < 700 and snow_depth[X] >= 3.0:
                        col = SNOW[0]
                    out[Y, X, :3] = col
                    out[Y, X, 3] = 255
    for x in (640, 705, 790, 905, 1010, 1100, 1170):  # charred stumps: a 4-6 px post with a split top
        if y0[x] < H:
            hgt = int(rs.randint(8, 15))
            wd = int(rs.randint(4, 7))
            for j in range(hgt):
                for dx in range(wd):
                    X, Y = x + dx, y0[x] + 1 - j
                    if 0 <= X < W and 0 <= Y < H:
                        out[Y, X, :3] = TIP if (dx == 0 and j > 1) else (BLADE if dx < wd - 1 else STUMP)
                        out[Y, X, 3] = 255
            for dx in range(1, wd - 1, 2):
                Y = y0[x] + 1 - hgt - 1
                if 0 <= Y < H:
                    out[Y, x + dx, :3] = TIP
                    out[Y, x + dx, 3] = 255
    for ch in d["chunks"]:
        x0 = int(ch["x0"])
        p = ROOT / "art" / "arenas" / "snow" / "join" / "play" / (str(ch["id"]) + ".png")
        a = np.array(Image.open(p).convert("RGBA"))
        cw = a.shape[1]
        a[:] = 0
        a[:, :, :] = out[:, x0:x0 + cw]
        Image.fromarray(a).save(p, optimize=True)
    print("rib gate floor: %d solid px painted, snow depth %.1f -> %.1f px" % (int(body_mask.sum()), float(snow_depth[:100].mean()), float(snow_depth[-100:].mean())))
    return 0


if __name__ == "__main__":
    sys.exit(main())
