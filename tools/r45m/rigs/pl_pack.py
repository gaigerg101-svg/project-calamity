"""Run 45 lane M: packs a PixelLab skeleton take (N frames of one cell size, f_00.png ...) into an enemy's EXTRA sheet: named clips picked from the take's frames (frame lists + holds), the
colours snapped to the global palette + the shipped sheet's own colours (alpha 0 / 255), a contact sheet, the colour-removed silhouette sheet and the measured reach of the strike frames.
python tools/r45m/rigs/pl_pack.py <enemy> <take dir> [--write]       enemies: mawroot, rot_crow
A clip entry: name -> (frames, holds, raw, loop). holds are relative weights (raw=False: stretched over the state's data ticks) or ticks (raw=True: played as drawn; loop = repeat).
Clips named <shipped clip>_r45 REPLACE that clip for the enemy while its r45 row is ON (IchorEnemy._show); other names are the attack clips the data names.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import clipkit as ck  # noqa: E402
from PIL import Image  # noqa: E402

ROOT = ck.ROOT
sys.path.insert(0, str(ROOT / "tools" / "rig"))
import numpy as np  # noqa: E402
import rig_bake as rb  # noqa: E402


def rotsprite(im: Image.Image, deg: float, pivot: tuple[float, float]) -> Image.Image:
    """RotSprite-style rotation about `pivot` (clockwise on screen when deg > 0): Scale2x x3, nearest sample at the inverse-rotated centre, so no new colours and 1 px lines."""
    a = np.array(im.convert("RGBA"))
    u = rb.pack(a)
    for _ in range(3):
        u = rb.scale2x(u)
    H, W = a.shape[:2]
    ys, xs = np.mgrid[0:H, 0:W]
    cx, cy = pivot
    th = np.radians(deg)
    dx, dy = xs + 0.5 - cx, ys + 0.5 - cy
    sx = cx + dx * np.cos(th) + dy * np.sin(th)  # inverse rotation
    sy = cy - dx * np.sin(th) + dy * np.cos(th)
    ix = np.clip(np.floor(sx * 8).astype(int), 0, W * 8 - 1)
    iy = np.clip(np.floor(sy * 8).astype(int), 0, H * 8 - 1)
    inb = (sx >= 0) & (sx < W) & (sy >= 0) & (sy < H)
    out = rb.unpack(u[iy, ix])
    out[~inb] = 0
    return Image.fromarray(out)


def tuck_legs(im: Image.Image) -> Image.Image:
    """A diving bird tucks its legs: the neutral-grey leg pixels in the bottom 22 rows go, then the black outline bits left on their own (small components) go too."""
    a = np.array(im.convert("RGBA"))
    ys, xs = np.nonzero(a[..., 3] > 127)
    y0 = int(ys.max()) - 22
    r, g, b = a[..., 0].astype(int), a[..., 1].astype(int), a[..., 2].astype(int)
    grey = (abs(r - g) < 7) & (abs(g - b) < 7) & (r > 55) & (r < 150)
    zone = np.zeros(a.shape[:2], bool)
    zone[y0:] = True
    a[grey & zone] = 0
    for _ in range(4):  # the thin leftover outline of the legs: pixels of the zone with 4 or fewer opaque neighbours go
        o = (a[..., 3] > 127).astype(int)
        n = sum(np.roll(np.roll(o, dy, 0), dx, 1) for dy in (-1, 0, 1) for dx in (-1, 0, 1) if (dy or dx))
        a[(o == 1) & (n <= 4) & zone] = 0
    op = a[..., 3] > 127
    seen = np.zeros(op.shape, bool)
    H, W = op.shape
    for sy in range(H):
        for sx in range(W):
            if op[sy, sx] and not seen[sy, sx]:
                comp = [(sy, sx)]
                seen[sy, sx] = True
                k = 0
                while k < len(comp):
                    cy, cx = comp[k]
                    k += 1
                    for ny, nx in ((cy + 1, cx), (cy - 1, cx), (cy, cx + 1), (cy, cx - 1), (cy + 1, cx + 1), (cy - 1, cx - 1), (cy + 1, cx - 1), (cy - 1, cx + 1)):
                        if 0 <= ny < H and 0 <= nx < W and op[ny, nx] and not seen[ny, nx]:
                            seen[ny, nx] = True
                            comp.append((ny, nx))
                if len(comp) < 60:
                    for cy, cx in comp:
                        a[cy, cx] = 0
    return Image.fromarray(a)


def crimson_eyes(im: Image.Image) -> Image.Image:
    """The eyes (cyan pixels set in the dark hood: dark pixels around them) go the danger crimson, for the tell and the throw."""
    a = np.array(im.convert("RGBA"))
    r, g, b = a[..., 0].astype(int), a[..., 1].astype(int), a[..., 2].astype(int)
    cy = (a[..., 3] > 127) & (r < 140) & (g > 175) & (b > 195)
    dark = ((0.3 * r + 0.59 * g + 0.11 * b) < 48) & (a[..., 3] > 127)
    H, W = cy.shape
    for y, x in zip(*np.nonzero(cy)):
        y0, y1, x0, x1 = max(0, y - 2), min(H, y + 3), max(0, x - 2), min(W, x + 3)
        if dark[y0:y1, x0:x1].sum() >= 8:
            a[y, x, :3] = (255, 74, 96) if (g[y, x] > 215) else (224, 49, 74)
    return Image.fromarray(a)


def gold_ring(im: Image.Image, grow: int) -> Image.Image:
    """Solid gold RAYS round the lit bulb (its centre = the centroid of the bright gold pixels, 8 rays from its half extent + 2 outward, 3 + 2 * grow px long, 1 px wide, a pixel of ink behind each): the Gold Bloom's tell reads as a flare, never as a ball or a bubble and never dotted."""
    a = np.array(im.convert("RGBA"))
    r, g, b = a[..., 0].astype(int), a[..., 1].astype(int), a[..., 2].astype(int)
    m = (a[..., 3] > 127) & (r > 225) & (g > 150) & (b < 110)
    ys, xs = np.nonzero(m)
    cx, cy = xs.mean(), ys.mean()
    r0 = max(xs.max() - xs.min(), ys.max() - ys.min()) / 2.0 + 2
    out = a.copy()
    import math
    ln = 3 + 2 * grow
    for k in range(8):
        t = math.radians(22.5 + 45 * k)
        for s in range(ln + 1):
            x, y = int(round(cx + (r0 + s) * math.cos(t))), int(round(cy + (r0 + s) * math.sin(t)))
            if 0 <= x < a.shape[1] and 0 <= y < a.shape[0] and a[y, x, 3] == 0:
                out[y, x] = (255, 201, 52, 255) if s < ln - 1 else (224, 138, 20, 255)
    return Image.fromarray(out)


def shell_glow(im: Image.Image, frac: float) -> Image.Image:
    """The orange lava cracks of a shell go the danger crimson (a share `frac` of them, spread evenly): the Tortoise's tell builds, its strike and its open recovery stay lit."""
    a = np.array(im.convert("RGBA"))
    r, g, b = a[..., 0].astype(int), a[..., 1].astype(int), a[..., 2].astype(int)
    m = (a[..., 3] > 127) & (r > g + 28) & (r > 110) & (b < 110)
    ys, xs = np.nonzero(m)
    for k, (y, x) in enumerate(zip(ys, xs)):
        if (k * 37) % 100 < frac * 100:
            lum = int(r[y, x]) + int(g[y, x])
            a[y, x, :3] = (255, 59, 47) if lum > 300 else ((224, 49, 74) if lum > 200 else (122, 63, 72))
    return Image.fromarray(a)


def pad(im: Image.Image, size: tuple[int, int], off: tuple[int, int]) -> Image.Image:
    c = Image.new("RGBA", size, (0, 0, 0, 0))
    c.alpha_composite(im.convert("RGBA"), off)
    return c


CFG = {
    "mawroot": {
        "cell": (120, 112), "anchor": (48, 110), "sheet": ROOT / "assets/enemies/forest/mawroot/mawroot", "src": ROOT / "proofs/r45/m/work/stump_src.png",
        "clips": {
            "bite_tell": ([0, 1, 2, 3, 4], [8, 7, 7, 7, 7], False, False),
            "bite_strike": ([5, 6, 7], [3, 4, 3], False, False),
            "bite_recover": ([8, 9, 10, 11, 12, 13, 14], [11, 11, 11, 11, 10, 10, 10], False, False),
            "idle_r45": ([12, 13, 14, 13], [14, 14, 14, 14], True, True),
            "hurt_r45": ([3, 2], [6, 8], True, False),
            "death_r45": ([2, 3, 1], [8, 8, 40], True, False),
        },
        "strike": ["bite_strike"],
    },
    "ram": {
        "cell": (128, 88), "anchor": (64, 80), "sheet": ROOT / "assets/enemies/snow/ram/ram", "src": ROOT / "proofs/r45/m/work/ram/ram_src.png",
        "clips": {
            "charge_tell": ([0, 1, 2, 3, 4, 5, 6], [6, 6, 6, 6, 6, 5, 5], False, False),
            "charge_strike": ([7, 8, 9], [6, 6, 6], True, False),
            "charge_recover": ([10, 11, 12, 13, 14, 13], [12, 12, 12, 12, 12, 10], True, False),
        },
        "loop_from": {"charge_strike": 0},
        "strike": ["charge_strike"],
    },
    "gold_bloom": {
        "cell": (96, 96), "anchor": (48, 93), "sheet": ROOT / "assets/enemies/forest/gold_bloom/gold_bloom", "src": ROOT / "proofs/r45/m/work/bloom/bloom_src.png",
        "clips": {
            "seed_tell": ([0, 1, 2, 3, 4], [8, 8, 8, 8, 8], False, False),
            "seed_spit": ([5, 6, 7], [2, 2, 2], False, False),
            "seed_recover": ([8, 9, 10, 11, 12, 13, 14], [6, 6, 6, 6, 6, 5, 5], False, False),
        },
        "rings": {"seed_tell": {2: 0, 3: 0, 4: 1}, "seed_spit": {0: 1, 1: 2}},
        "strike": ["seed_spit"],
    },
    "cub": {
        "cell": (128, 96), "anchor": (64, 81), "sheet": ROOT / "assets/enemies/snow/cub/cub", "src": ROOT / "proofs/r45/m/work/cub/cub_src.png",
        "clips": {
            "pounce_tell": ([0, 1, 2, 3, 4, 5, 6], [5, 5, 5, 5, 5, 5, 5], False, False),
            "pounce_strike": ([7, 8, 9], [10, 12, 12], True, False),
            "pounce_recover": ([10, 11, 12, 13, 14], [8, 8, 8, 9, 9], False, False),
        },
        "strike": ["pounce_strike"],
    },
    "tortoise": {
        "cell": (144, 80), "anchor": (53, 72), "sheet": ROOT / "assets/enemies/snow/tortoise/tortoise", "src": ROOT / "proofs/r45/m/work/tortoise/tortoise_src.png",
        "clips": {
            "snap_tell": ([0, 1, 2, 3, 4], [8, 8, 7, 7, 7], False, False),
            "snap_strike": ([5, 6, 7], [4, 4, 4], False, False),
            "snap_recover": ([8, 9, 10, 11, 12, 13, 14], [9, 9, 9, 9, 8, 8, 8], False, False),
        },
        "glow": {"snap_tell": [0.1, 0.25, 0.45, 0.65, 0.85], "snap_strike": [1.0, 1.0, 1.0], "snap_recover": [1.0, 0.9, 0.8, 0.65, 0.5, 0.4, 0.3]},
        "strike": ["snap_strike"],
    },
    "wisp": {
        "cell": (96, 80), "anchor": (48, 78), "sheet": ROOT / "assets/enemies/snow/wisp/wisp", "src": ROOT / "proofs/r45/m/work/wisp/wisp_src.png",
        "clips": {
            "needle_tell": ([0, 1, 2, 3, 4], [8, 8, 8, 8, 8], False, False),
            "needle_strike": ([5, 6, 7], [2, 2, 2], False, False),
            "needle_recover": ([8, 9, 10, 11, 12, 13, 14], [5, 5, 5, 5, 5, 5, 5], False, False),
        },
        "eyes": {"needle_tell": [1, 2, 3, 4], "needle_strike": [0, 1, 2]},
        "strike": ["needle_strike"],
    },
    "rot_crow": {
        "cell": (160, 140), "anchor": (72, 134), "pad": ((160, 140), (16, 24)), "sheet": ROOT / "assets/enemies/forest/rot_crow/rot_crow", "src": ROOT / "proofs/r45/m/work/crow_src.png",
        "pivot": (72, 134 - 36),
        "clips": {
            "dive_tell": ([1, 2, 3, 4, 5, 6], [7, 7, 7, 7, 6, 6], False, False),
            "dive_strike": ([7, 8, 9], [12, 12, 12], True, False),
            "dive_steep": ([7, 8, 9], [12, 12, 12], True, False),
            "dive_recover": ([10, 11, 12, 13, 14], [8, 8, 8, 8, 8], False, False),
            "idle_r45": ([0, 12], [40, 40], True, True),
            "fly_r45": ([2, 4, 7, 9], [6, 6, 6, 6], True, True),
            "hurt_r45": ([1, 0], [6, 8], True, False),
            "death_r45": ([1, 14, 11], [8, 10, 40], True, False),
        },
        "rot": {"dive_strike": 34.0, "dive_steep": 58.0},
        "tuck": ["dive_tell", "dive_recover", "fly_r45", "hurt_r45"],
        "strike": ["dive_strike", "dive_steep"],
    },
}


def main() -> None:
    name = sys.argv[1]
    d = Path(sys.argv[2])
    write = "--write" in sys.argv
    cfg = CFG[name]
    ck.use_source_colours(cfg["src"])
    files = sorted(d.glob("f_*.png"))
    raw = [Image.open(f).convert("RGBA") for f in files]
    cell = cfg["cell"]
    if "pad" in cfg:
        raw = [pad(r, cfg["pad"][0], cfg["pad"][1]) for r in raw]
    out: dict[str, list[Image.Image]] = {}
    meta: dict[str, dict] = {}
    for cname, (idx, holds, israw, loop) in cfg["clips"].items():
        if cname in cfg.get("rot", {}):
            out[cname] = [ck.snap(rotsprite(tuck_legs(raw[i]), cfg["rot"][cname], cfg["pivot"])) for i in idx]
        else:
            srcs = [tuck_legs(raw[i]) if cname in cfg.get("tuck", []) else raw[i] for i in idx]  # a bird in flight has its legs tucked (the perched clips keep them)
            out[cname] = [ck.snap(crimson_eyes(srcs[k]) if k in cfg.get("eyes", {}).get(cname, []) else (shell_glow(srcs[k], cfg["glow"][cname][k]) if cname in cfg.get("glow", {}) else srcs[k])) for k in range(len(idx))]
            for k, grow in cfg.get("rings", {}).get(cname, {}).items():
                out[cname][k] = ck.snap(gold_ring(out[cname][k], grow))
        for im in out[cname]:
            assert im.size == tuple(cell), (cname, im.size, cell)
        meta[cname] = {"holds": holds, "fps": 10, "loop": loop, "raw": israw}
        if loop and israw:
            meta[cname]["loop_from"] = 0
        if cname in cfg.get("loop_from", {}):
            meta[cname]["loop_from"] = cfg["loop_from"][cname]
        if cname in ("dive_strike", "dive_steep"):
            meta[cname]["loop_from"] = 1  # the dive plays its 3 drawings, then repeats the last two until the swoop ends (data active_f)
    pg = ROOT / "proofs/r45/m" / name
    pg.mkdir(parents=True, exist_ok=True)
    ck.contact_sheet(out, pg / f"{name}_r45_3x.png", pg / f"{name}_r45_sil_3x.png", scale=2, holds={k: v[1] for k, v in cfg["clips"].items()})
    for cname in cfg["strike"]:
        for k, im in enumerate(out[cname]):
            a = im.getchannel("A").point(lambda v: 255 if v > 127 else 0)
            bb = a.getbbox()
            print(cname, k, "front x from anchor", bb[2] - cfg["anchor"][0], "back x", bb[0] - cfg["anchor"][0], "top y from feet", bb[1] - cfg["anchor"][1])
    for cname, frs in out.items():
        print(cname, len(frs), "min neighbour diff %", round(min(ck.diff_pct(frs[i], frs[i + 1]) for i in range(len(frs) - 1)), 2) if len(frs) > 1 else None)
    if write:
        entry = ck.write_extra_sheet(Path(str(cfg["sheet"]) + "_r45.png"), out, tuple(cell), tuple(cfg["anchor"]), meta)
        ck.merge_extra(Path(str(cfg["sheet"]) + ".json"), entry)
        print("wrote", str(cfg["sheet"]) + "_r45.png")


if __name__ == "__main__":
    main()
