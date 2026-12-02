#!/usr/bin/env python3
"""sword_layer: the ONE sword, drawn once, as its own layer (Run 07, lane A, rule 1).

    python -I tools/pixellab/sword_layer.py            # writes assets/approved/hero_pl/sword/sword_t{1,4,8}.png + data/anim/hero_pl/sword.json
    python -I tools/pixellab/sword_layer.py --sheet out.png

The blade, crossguard and grip are measured from the long-sword key of the hero (assets/wip/hero_pixellab/base/east_longsword.png: a 2 px blade, about 32 px
from the guard to the tip) and drawn straight (pointing forward) as a master drawing per tier. Tier 1 is the hero's cream steel; tiers 4 and 8 are the big
weapon (longer, 3 px wide, the tier palette of data/weapon_tiers.json). Each master is then pre-rotated OFFLINE with RotSprite at 32 angles (11.25 degrees
apart; Scale2x three times = 8x, rotate with nearest neighbour, pick back down to 1x by the most frequent colour of each 8x8 block) into one sheet row of
32 cells. Nothing is rotated or scaled in the game: HeroPLVisual picks the cell by angle (0 = the blade points forward, clockwise on screen, 90 = down).
Cell 96x96, grip (the hand pixel) at (48, 48).
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent.parent
OUT_DIR = ROOT / "assets" / "approved" / "hero_pl" / "sword"
JSON_OUT = ROOT / "data" / "anim" / "hero_pl" / "sword.json"
CELL = 96
GRIP = (48, 48)
ANGLES = 32
STEP = 360.0 / ANGLES
TIERS = (1, 4, 8)

# the hero's own steel colours (the drawings are snapped to these, art/palette.json master)
CREAM, WHITE, TAN = (217, 203, 176), (244, 238, 224), (184, 165, 138)
GOLD, LEATHER, LEATHER_D, INK = (176, 141, 87), (107, 66, 48), (59, 34, 31), (35, 32, 43)


def hexrgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)


def tier_palette(tier: int) -> dict[str, tuple[int, int, int]]:
    if tier == 1:
        return {"hi": WHITE, "a": CREAM, "b": TAN, "gold": GOLD, "gold_d": (156, 106, 66), "grip": LEATHER, "grip_d": LEATHER_D}
    d = json.loads((ROOT / "data" / "weapon_tiers.json").read_text(encoding="utf-8"))["weapons"]["ferrum"]["tiers"][tier - 1]
    cls = json.loads((ROOT / "data" / "weapon_tiers.json").read_text(encoding="utf-8"))["classes"]
    p = {c: hexrgb(h) for c, h in zip(cls, d["palette"])}
    return {"hi": p["hi"], "a": p["a"], "b": p["b"], "gold": p["gold"], "gold_d": p["gold_d"], "grip": p["grip"], "grip_d": p["grip_d"]}


def master(tier: int) -> np.ndarray:
    """The straight sword (pointing +x) on a 96x96 cell, grip pixel at (48, 48). Tier 1: 2 px blade. Tiers 4 and 8: 3 px blade, longer."""
    p = tier_palette(tier)
    im = np.zeros((CELL, CELL, 4), np.uint8)
    gx, gy = GRIP

    def put(x: int, y: int, c: tuple[int, int, int]) -> None:
        im[gy + y, gx + x] = (*c, 255)

    big = tier != 1
    blade_len = {1: 31, 4: 37, 8: 39}[tier]          # guard to tip; tier 4 / 8 follow the reach 1.17 / 1.22 of data/weapon_tiers.json
    # grip and pommel behind the hand
    for x in range(-4, 1):
        put(x, 0, p["grip"])
        put(x, 1, p["grip_d"])
    put(-5, 0, p["gold"])
    put(-5, 1, p["gold_d"])
    put(-6, 0, p["gold_d"])
    # crossguard: a bar across the blade, 7 px tall on the big tiers, 5 on the small
    gx0 = 2
    half = 3 if big else 2
    for y in range(-half, half + 2 if big else half + 1):
        put(gx0, y, p["gold"] if y <= 0 else p["gold_d"])
        put(gx0 + 1, y, p["gold_d"]) if abs(y) == half else None
    # blade
    x0 = gx0 + 2
    rows = (-1, 0, 1) if big else (0, 1)
    for i in range(blade_len):
        x = x0 + i
        for r in rows:
            if big:
                c = p["hi"] if r == -1 else (p["a"] if r == 0 else p["b"])
            else:
                c = p["a"] if r == 0 else p["b"]
            put(x, r, c)
        if i >= blade_len - 3:  # the tip tapers to one row and the highlight runs along its edge
            pass
    tip_x = x0 + blade_len - 1
    # taper: the last two columns lose their outer rows
    for r in rows[-1:]:
        im[gy + r, gx + tip_x] = (0, 0, 0, 0)
    if big:
        im[gy - 1, gx + tip_x - 1] = (0, 0, 0, 0)
        put(tip_x + 1, 0, p["hi"])
    else:
        put(tip_x, 0, p["hi"])
        put(tip_x - 1, 0, p["hi"])
    # the lit edge: the top row is the highlight on the first third of the small blade
    if not big:
        for i in range(0, blade_len // 3):
            put(x0 + i, 0, p["a"])
        for i in range(blade_len // 3, blade_len - 3):
            put(x0 + i, 0, p["a"])
    return im


# ---------------------------------------------------------------- RotSprite
def _pack(img: np.ndarray) -> np.ndarray:
    a = img.astype(np.uint32)
    return (a[..., 0] << 24) | (a[..., 1] << 16) | (a[..., 2] << 8) | (a[..., 3] // 255 * 255)


def _unpack(p: np.ndarray) -> np.ndarray:
    out = np.zeros(p.shape + (4,), np.uint8)
    out[..., 0] = (p >> 24) & 255
    out[..., 1] = (p >> 16) & 255
    out[..., 2] = (p >> 8) & 255
    out[..., 3] = p & 255
    return out


def scale2x(p: np.ndarray) -> np.ndarray:
    """Scale2x (AdvMAME2x) on packed colours: 0 is transparent."""
    h, w = p.shape
    pad = np.pad(p, 1, mode="edge")
    B = pad[0:h, 1:w + 1]   # up
    D = pad[1:h + 1, 0:w]   # left
    F = pad[1:h + 1, 2:w + 2]  # right
    H = pad[2:h + 2, 1:w + 1]  # down
    E = p
    out = np.empty((h * 2, w * 2), p.dtype)
    out[0::2, 0::2] = np.where((D == B) & (B != F) & (D != H), D, E)
    out[0::2, 1::2] = np.where((B == F) & (B != D) & (F != H), F, E)
    out[1::2, 0::2] = np.where((D == H) & (D != B) & (H != F), D, E)
    out[1::2, 1::2] = np.where((H == F) & (D != H) & (B != F), F, E)
    return out


def rotsprite(img: np.ndarray, angle_cw_deg: float, pivot: tuple[int, int], opaque_share: float = 0.35) -> np.ndarray:
    """RotSprite: Scale2x x3 (8x), rotate with nearest neighbour about the pivot pixel's centre, take the most frequent colour of each 8x8 block.
    angle: clockwise on screen (y down). A block is opaque when at least `opaque_share` of its 64 samples are."""
    h, w = img.shape[:2]
    p = _pack(img)
    for _ in range(3):
        p = scale2x(p)
    H, W = p.shape
    th = math.radians(angle_cw_deg)
    c, s = math.cos(-th), math.sin(-th)  # inverse rotation: destination -> source
    px, py = (pivot[0] + 0.5) * 8.0, (pivot[1] + 0.5) * 8.0
    ys, xs = np.mgrid[0:H, 0:W]
    dx, dy = xs + 0.5 - px, ys + 0.5 - py
    sx = np.floor(c * dx - s * dy + px).astype(int)
    sy = np.floor(s * dx + c * dy + py).astype(int)
    ok = (sx >= 0) & (sx < W) & (sy >= 0) & (sy < H)
    rot = np.zeros((H, W), p.dtype)
    rot[ok] = p[sy[ok], sx[ok]]
    # downscale 8x by the most frequent opaque colour
    blocks = rot.reshape(h, 8, w, 8).transpose(0, 2, 1, 3).reshape(h, w, 64)
    opaque = (blocks & 255) == 255
    n_op = opaque.sum(axis=2)
    cols = np.unique(blocks[opaque]) if opaque.any() else np.array([], p.dtype)
    best = np.zeros((h, w), p.dtype)
    best_n = np.zeros((h, w), np.int32)
    for col in cols.tolist():
        n = (blocks == col).sum(axis=2)
        better = n > best_n
        best[better] = col
        best_n[better] = n[better]
    best[n_op < opaque_share * 64] = 0
    return _unpack(best)


COLUMNS = 16  # 32 angles as 2 rows of 16 cells (1536 x 192): inside the folder's size budget (tools/lint_rules.json), cell k is at column k % 16, row k // 16


def sheet(tier: int) -> np.ndarray:
    m = master(tier)
    cells = [rotsprite(m, k * STEP, GRIP) for k in range(ANGLES)]
    rows = [np.concatenate(cells[r * COLUMNS:(r + 1) * COLUMNS], axis=1) for r in range(ANGLES // COLUMNS)]
    return np.concatenate(rows, axis=0)


def tip_of(tier: int) -> float:
    m = master(tier)
    ys, xs = np.where(m[..., 3] == 255)
    return float(xs.max() - GRIP[0])


def build() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    info = {"cell": [CELL, CELL], "grip": list(GRIP), "angles": ANGLES, "step": STEP, "columns": COLUMNS, "tiers": {}, "about": "Run 07 A: tools/pixellab/sword_layer.py. angle 0 = forward, clockwise on screen (90 = down); cell k = angle k * step"}
    for t in TIERS:
        sh = sheet(t)
        Image.fromarray(sh, "RGBA").save(OUT_DIR / f"sword_t{t}.png")
        info["tiers"][str(t)] = {"sheet": f"sword/sword_t{t}.png", "len": tip_of(t)}
        print(f"tier {t}: {ANGLES} cells in {sh.shape[1] // CELL} columns, tip {tip_of(t):.0f} px from the grip")
    JSON_OUT.write_text(json.dumps(info, indent=1), encoding="utf-8")


def preview(path: Path) -> None:
    rows = []
    for t in TIERS:
        sh = Image.open(OUT_DIR / f"sword_t{t}.png").convert("RGBA")
        rows.append(sh)
    W = rows[0].width
    k = 1
    sm = Image.new("RGBA", (W, CELL * len(rows)), (60, 70, 90, 255))
    for i, r in enumerate(rows):
        sm.alpha_composite(r, (0, i * CELL))
    # crop each cell to the sword's area to make it readable: 2 rows of 16
    out = Image.new("RGBA", (16 * CELL * k, 6 * CELL * k), (60, 70, 90, 255))
    for i, r in enumerate(rows):
        for half in range(2):
            strip = r.crop((0, half * CELL, 16 * CELL, (half + 1) * CELL))
            out.alpha_composite(strip, (0, (i * 2 + half) * CELL))
    out.convert("RGB").save(path)


if __name__ == "__main__":
    if len(sys.argv) > 2 and sys.argv[1] == "--sheet":
        preview(Path(sys.argv[2]))
    else:
        build()
