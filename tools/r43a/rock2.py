"""Run 43 lane A, N1: the Snow's SECOND ROCK. The S5 ridge (and S6's mountain) were one navy strata slab (tools/r41a/ridge_rock.py): ledges had no faces.
Here the same solid masses (the layout's collision polygons, the same mask as ridge_rock) are repainted as FROST-SHATTERED BLOCKS from PixelLab pictures:
the rock bank in art/wip/r43a/rock/ (create_image_pro 128 px, style = our own kept ridge rock, palette = the Snow ramp + the hollow ice ramp; kept candidates only):
  - the mass is cut into jittered Voronoi blocks (wide, flat: ~140 x 64) and every block takes one picture of the bank (a window, mirrored by hand, per-block offset),
  - the block borders are drawn as cracks (dark, 1-2 px) with a lit lip under the upper block,
  - pale ice veins (the vein pictures' teal pixels) are stamped across the blocks and the borders so the pattern is one thing, not tiles,
  - the whole rock is darkened a step and by depth (Bayer-dithered steps, as ridge_rock): a face is DARKER than the band behind it; the 3 px lip stays.
Only pixels that still hold ridge_rock's strata colour are repainted (planks, props and talus drawn after it are untouched).
  python tools/r43a/rock2.py ridge            (reads the originals in art/wip/r43a/orig_<piece>/, writes art/arenas/snow/<piece>/play/)
  python tools/r43a/rock2.py ridge --out <dir> --seed 7     (a trial into <dir>)
"""
from __future__ import annotations

import json
import shutil
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r37a"))
sys.path.insert(0, str(ROOT / "tools" / "r40b"))
sys.path.insert(0, str(ROOT / "tools" / "r41a"))
import s6_rock as S  # noqa: E402
from snowkit import _names, palette  # noqa: E402

BANK = ROOT / "art" / "wip" / "r43a" / "rock"
NAVY = ["#0d1024", "#131833", "#1a2142", "#222b54", "#2c3764", "#394572", "#4a577f", "#5e6a90", "#767f9e", "#8f8aa0"]
ICE = ["#12242f", "#193340", "#21434d", "#2c545b", "#3b666a", "#507a76", "#6a8e83", "#8aa28f"]  # the hollow ramp: swatch teal = 3..7
HEX = lambda h: tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))  # noqa: E731
NAVY_RGB = np.array([HEX(h) for h in NAVY], dtype=np.uint8)
ICE_RGB = np.array([HEX(h) for h in ICE], dtype=np.uint8)
BAY = S.BAY


def rects(txt: str, name: str):
    import re
    m = re.search(name + r" = Array\[Rect2\]\(\[(.*?)\]\)\n", txt, re.S)
    out = []
    if m:
        for r in re.finditer(r"Rect2\(([^)]*)\)", m.group(1)):
            out.append([float(t) for t in r.group(1).split(",")])
    return out


def world_mask(d: dict) -> tuple[np.ndarray, int, int, int]:
    top, bottom, w = int(d["top"]), int(d["bottom"]), int(d["room_w"])
    w = ((w + 639) // 640) * 640
    h = bottom - top
    im = Image.new("L", (w, h), 0)
    dr = ImageDraw.Draw(im)
    for c in d["chunks"]:
        x0 = int(c["x0"])
        path = ROOT / c["path"].replace("res://", "")
        for poly in S.chunk_polys(path):
            dr.polygon([(x + x0, y - top) for x, y in poly], fill=255)
        txt = path.read_text(encoding="utf-8")
        for r in rects(txt, "walls") + rects(txt, "ice_walls"):
            dr.rectangle([r[0] + x0, r[1] - top, r[0] + x0 + r[2] - 1, r[1] - top + r[3] - 1], fill=255)
    return np.array(im) > 0, w, h, top


def strata_rock(solid: np.ndarray, w: int, h: int, top: int) -> np.ndarray:
    """ridge_rock.py's colour per pixel (world), so we can tell which pixels are still untouched."""
    dist = ndi.distance_transform_edt(np.pad(solid, 1, constant_values=False))[1:-1, 1:-1]
    ramp = np.array(palette(_names("belltower", 1, 8)), dtype=np.uint8)
    t = S.tones(w, h, top).astype(np.float32)
    yy, xx = np.mgrid[0:h, 0:w]
    q = np.clip((dist - 8.0) / 34.0, 0.0, 3.0)
    lo = np.floor(q)
    steps = lo + ((q - lo) > BAY[yy % 4, xx % 4])
    ti = np.clip(t - steps, 0, 7).astype(np.int32)
    return ramp[ti]


def load_bank(names: list[str], keep_ice: bool = False) -> list[dict]:
    """each picture as (kind, level) per pixel: kind 0 navy (level 0..8), 1 ice (level 0..7)."""
    out = []
    lut = {tuple(c): ("n", i) for i, c in enumerate(NAVY_RGB.tolist())}
    lut.update({tuple(c): ("i", i) for i, c in enumerate(ICE_RGB.tolist())})
    for n in names:
        a = np.array(Image.open(BANK / (n + ".png")).convert("RGB"))
        kind = np.zeros(a.shape[:2], np.int8)
        lev = np.zeros(a.shape[:2], np.int8)
        for y in range(a.shape[0]):
            for x in range(a.shape[1]):
                k, v = lut.get(tuple(a[y, x]), ("n", 3))
                if k == "i" and not keep_ice:  # the rock pictures' teal frost patches read as moss/leaves (the lead, 21 Nov): they become plain dim rock; only the vein stamps carry ice
                    k, v = "n", 4
                kind[y, x] = 0 if k == "n" else 1
                lev[y, x] = v
        out.append({"name": n, "kind": kind, "lev": lev})
    return out


def normalise(bank: list[dict], target: float) -> None:
    """every rock picture is moved to the same mean navy level (a bright picture made a visible pale rectangle in the first trial)."""
    for b in bank:
        nv = b["kind"] == 0
        mean = float(b["lev"][nv].mean())
        dl = int(round(target - mean))
        b["lev"] = np.clip(b["lev"].astype(np.int32) + dl, 0, 8).astype(np.int8)
        b["delta"] = dl


def vnoise(h: int, w: int, cell: int, seed: int) -> np.ndarray:
    return S.vnoise(h, w, cell, seed)


def voronoi(w: int, h: int, sx: int, sy: int, aniso: float, rs: np.random.RandomState):
    """nearest and second-nearest jittered site per pixel (distance scaled in y by aniso) -> (id, d1, d2). Sites are rows of blocks, each row offset."""
    ni, nj = w // sx + 3, h // sy + 3
    jx = rs.rand(nj, ni)
    jy = rs.rand(nj, ni)
    sites = np.zeros((nj, ni, 2), np.float32)
    for j in range(nj):
        for i in range(ni):
            sites[j, i, 0] = (i - 1) * sx + jx[j, i] * sx + (sx * 0.5 if j % 2 else 0.0)
            sites[j, i, 1] = (j - 1) * sy + jy[j, i] * sy
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    gi = np.clip((xx // sx).astype(np.int32) + 1, 1, ni - 2)
    gj = np.clip((yy // sy).astype(np.int32) + 1, 1, nj - 2)
    d1 = np.full((h, w), 1e9, np.float32)
    d2 = np.full((h, w), 1e9, np.float32)
    best = np.zeros((h, w), np.int32)
    for dj in range(-2, 3):
        for di in range(-2, 3):
            jj = np.clip(gj + dj, 0, nj - 1)
            ii = np.clip(gi + di, 0, ni - 1)
            sxp = sites[jj, ii, 0]
            syp = sites[jj, ii, 1]
            dd = np.sqrt((xx - sxp) ** 2 + ((yy - syp) * aniso) ** 2)
            sid = jj * ni + ii
            better = dd < d1
            d2 = np.where(better, d1, np.minimum(d2, dd))
            best = np.where(better, sid, best)
            d1 = np.where(better, dd, d1)
    return best, d1, d2, ni, nj


def main() -> int:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    opts = {a[2:].split("=")[0]: (a.split("=", 1)[1] if "=" in a else "1") for a in sys.argv[1:] if a.startswith("--")}
    piece = args[0] if args else "ridge"
    seed = int(opts.get("seed", 43))
    d = json.loads((ROOT / "data" / "snow" / f"{piece}_r38.json").read_text(encoding="utf-8"))
    solid, w, h, top = world_mask(d)
    dist = ndi.distance_transform_edt(np.pad(solid, 1, constant_values=False))[1:-1, 1:-1].astype(np.float32)
    rs = np.random.RandomState(seed)
    cfg = json.loads((BANK / "bank.json").read_text(encoding="utf-8"))
    bank = load_bank([b["name"] for b in cfg["rock"]])
    vein_bank = load_bank([b["name"] for b in cfg["veins"]], keep_ice=True)
    normalise(bank, float(opts.get("mean", 3.2)))
    print("means:", {b["name"]: b["delta"] for b in bank})
    weights = np.array([b.get("w", 1.0) for b in cfg["rock"]], np.float64)
    weights /= weights.sum()
    yy, xx = np.mgrid[0:h, 0:w]

    # 1. blocks
    sx, sy, aniso = int(opts.get("sx", 150)), int(opts.get("sy", 64)), float(opts.get("aniso", 2.0))
    sid, d1, d2, ni, nj = voronoi(w, h, sx, sy, aniso, rs)
    nn = vnoise(h, w, 13, seed + 1) * 4.0 - 2.0
    border = (d2 - d1 + nn * 0.5) < 2.2
    # per-block picture, mirror, offset, extra darkening
    nb = ni * nj
    pick = rs.choice(len(bank), size=nb, p=weights)
    flip = rs.rand(nb) < 0.5
    ox = rs.randint(0, 128, nb)
    oy = rs.randint(0, 128, nb)
    cshift = rs.choice([0, 0, 0, 1], size=nb)
    kind = np.zeros((h, w), np.int8)
    lev = np.zeros((h, w), np.int8)
    for pi, b in enumerate(bank):
        m = pick[sid] == pi
        if not m.any():
            continue
        px = (xx + ox[sid]) % 128
        px = np.where(flip[sid], 127 - px, px)
        py = (yy + oy[sid]) % 128
        kind[m] = b["kind"][py[m], px[m]]
        lev[m] = b["lev"][py[m], px[m]]
    # 2. depth: darker than the band behind, darker with depth into the rock (Bayer-dithered steps, as ridge_rock)
    q = np.clip((dist - 6.0) / 30.0, 0.0, 3.0)
    lo = np.floor(q)
    steps = lo + ((q - lo) > BAY[yy % 4, xx % 4])
    base = float(opts.get("base", 1.0))
    shift = base + cshift[sid] * 0.0 + steps
    shift = shift.astype(np.int32) + (cshift[sid] > 0).astype(np.int32)
    # 3. veins stamped over the blocks (their teal pixels only), every ~170 px, across the borders
    vk = np.zeros((h, w), bool)
    vl = np.zeros((h, w), np.int8)
    area_cols = np.where(solid.any(axis=0))[0]
    n_st = int(w / float(opts.get("vein_gap", 170)))
    for _ in range(n_st):
        v = vein_bank[rs.randint(len(vein_bank))]
        x0 = int(rs.randint(0, max(1, w - 128)))
        cols = solid[:, x0:x0 + 128]
        rows = np.where(cols.sum(axis=1) > 40)[0]
        if rows.size == 0:
            continue
        y0 = int(np.clip(rs.choice(rows) - 64 + rs.randint(-30, 30), 0, h - 128))
        km = v["kind"] == 1
        lv = v["lev"]
        if rs.rand() < 0.5:
            km = km[:, ::-1]
            lv = lv[:, ::-1]
        sub_k = vk[y0:y0 + 128, x0:x0 + 128]
        sub_l = vl[y0:y0 + 128, x0:x0 + 128]
        take = km & (lv >= 3) & (dist[y0:y0 + 128, x0:x0 + 128] > 12.0)  # veins only deep in a mass, never on a thin floor strip
        win = np.zeros_like(take)  # the lead (21 Nov): the biggest stamps read as bare twigs: only a 76 px window of each stamp is used
        wx, wy = int(rs.randint(0, 52)), int(rs.randint(0, 52))
        win[wy:wy + 76, wx:wx + 76] = True
        take &= win
        sub_k[take] = True
        sub_l[take] = lv[take]
    # 4. compose: border cracks, then colours
    rgb = np.zeros((h, w, 3), np.uint8)
    navy_lev = np.clip(lev.astype(np.int32) - shift, 0, 9)
    ice_lev = np.clip(lev.astype(np.int32) - shift, 0, 7)
    rgb[...] = NAVY_RGB[navy_lev]
    isice = kind == 1
    rgb[isice] = ICE_RGB[ice_lev[isice]]
    # veins over everything
    # ice veins: pale ice-blue (the Snow's own blue steps, never the hollow's green): a 1 px lighter core inside a 1 px body (the picture's vein pixels, grown by one), fading with depth
    vmap = np.array([0, 0, 0, 5, 6, 7, 8, 9], dtype=np.int32)  # the veins' teal level -> a navy step
    core = np.clip(vmap[np.clip(vl.astype(np.int32), 0, 7)] - (shift // 2), 0, 9)
    body = ndi.binary_dilation(vk, iterations=1) & ~vk & (dist > 6.0)
    grown = ndi.maximum_filter(np.where(vk, core, 0), size=3)
    rgb[body] = NAVY_RGB[np.clip(grown[body] - 3, 0, 9)]
    rgb[vk] = NAVY_RGB[core[vk]]
    # cracks: the border pixels go darkest; a lit lip (one step up) on the row just under a crack
    crack = border & (dist > 3.0)
    rgb[crack] = NAVY_RGB[np.clip(0 + (steps[crack] * 0).astype(np.int32), 0, 8)]
    below = np.zeros_like(crack)
    below[1:] = crack[:-1] & ~crack[1:]
    lipc = below & (dist > 4.0) & (steps < 2)
    rgb[lipc] = NAVY_RGB[np.clip(navy_lev[lipc] + 2, 0, 8)]

    # 4b. a ragged outline (the lead: ruler-straight sides): chips 1-4 px deep along the SIDES and undersides (never the lit top lip), art only, inside the collision polygon
    n_chip = vnoise(h, w, 9, seed + 7)
    n_chip2 = vnoise(h, w, 23, seed + 8)
    top_edge = solid.copy()
    top_edge[1:] &= ~solid[:-1]
    lab, nlab = ndi.label(top_edge, structure=np.array([[0, 0, 0], [1, 1, 1], [0, 0, 0]]))
    sizes = ndi.sum(top_edge, lab, range(1, nlab + 1))
    long_top = np.isin(lab, [k + 1 for k, sz in enumerate(sizes) if sz >= 24])  # a flat top 24+ px wide keeps its lit lip
    protect = long_top.copy()
    for k in range(1, 6):
        sh = np.zeros_like(long_top)
        sh[k:] = long_top[:-k]
        protect |= sh
    depth_cut = np.clip((n_chip - 0.52) * 14.0 + (n_chip2 - 0.5) * 6.0, 0.0, 4.0)
    chip = solid & (dist <= depth_cut + 0.5) & (dist > 0.0) & ~protect & (depth_cut > 0.6)
    if opts.get("chips", "1") == "0":
        chip[:] = False

    # 5. write: only pixels that still hold the strata colour are repainted
    orig = strata_rock(solid, w, h, top)
    outdir = Path(opts["out"]) if "out" in opts else ROOT / "art" / "arenas" / "snow" / piece / "play"
    outdir.mkdir(parents=True, exist_ok=True)
    srcdir = ROOT / "art" / "wip" / "r43a" / f"orig_{piece}"
    srcdir.mkdir(parents=True, exist_ok=True)
    (srcdir / ".gdignore").write_text("", encoding="utf-8")  # Godot must not import the originals (they are inputs of this tool and of tests/r43_a_n1_n5_test.gd, read as raw files)
    body = solid & (dist > 3.0)
    tot = 0
    hit = 0
    for c in d["chunks"]:
        x0 = int(c["x0"])
        live = ROOT / "art" / "arenas" / "snow" / piece / "play" / (str(c["id"]) + ".png")
        keep = srcdir / (str(c["id"]) + ".png")
        if not keep.exists():
            shutil.copyfile(live, keep)
        a = np.array(Image.open(keep).convert("RGBA"))
        cw = a.shape[1]
        sl = (slice(0, h), slice(x0, x0 + cw))
        b = body[sl] & (a[..., 3] > 0)
        same = (a[..., :3] == orig[sl]).all(axis=2)
        m = b & same
        tot += int(b.sum())
        hit += int(m.sum())
        a[..., :3][m] = rgb[sl][m]
        ch = chip[sl] & (a[..., 3] > 0)
        a[..., 3][ch] = 0
        a[..., :3][ch] = 0
        Image.fromarray(a).save(outdir / (str(c["id"]) + ".png"), optimize=True)
    print("%s rock2: %d of %d body px repainted (%.1f%%), %d blocks, %d veins" % (piece, hit, tot, 100.0 * hit / max(1, tot), nb, n_st))
    return 0


if __name__ == "__main__":
    sys.exit(main())
