"""Run 20 C, R3 (GG: "the kill: the blade goes to the head, with more gore"): its head caves under the blade, baked offline from its own
lying drawing (assets/cutscenes/end/desire_lying.png cell 0), whole pixels, palette colours only:
  cave_0  the impact: the skull pressed 2 px down along the blade's line, a dark crack, the first ichor in it
  cave_1  the split: the two halves of the head forced apart (left 1 px, right 2 px), the gap dark with ichor, the brow reddened
  cave_2  settled: as cave_1, the ichor running out of the split onto the shore
The blade's line is x = BLADE_X of the UNFLIPPED drawing (the game shows it mirrored: world x = IT_X + (159 - x) - 87).

python tools/r20/anim_head_kill.py -> assets/cutscenes/end/desire_cave.png (3 cells of 160x160) + a 4x sheet in proofs/r20/c/
"""
from __future__ import annotations

from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "assets/cutscenes/end/desire_lying.png"
OUT = ROOT / "assets/cutscenes/end/src/desire_cave_split.png"  # GG 10:08 "not full gore": the split head is kept OUT of the game (an alternative for GG)
BLADE_X = 129
HEAD = (115, 110, 145, 151)  # x0, y0, x1, y1 of the head (hair included) in the unflipped cell
INK = (0x0b, 0x09, 0x12)
NIGHT = (0x1a, 0x15, 0x26)
ICHOR_D = (0x4e, 0x10, 0x30)
ICHOR = (0x9a, 0x1d, 0x3c)
ICHOR_HI = (0xe8, 0xb6, 0x6c)
SKIN_SHADE = (0x7a, 0x3f, 0x48)


def head_top(a: np.ndarray, x: int) -> int:
    for y in range(HEAD[1], HEAD[3]):
        if a[y, x, 3] > 0:
            return y
    return HEAD[3]


def shift_region(a: np.ndarray, x0: int, x1: int, dx: int, dy: int) -> np.ndarray:
    """Move the head's pixels in columns [x0, x1) by (dx, dy); what they uncover is cleared."""
    b = a.copy()
    y0, y1 = HEAD[1], HEAD[3]
    region = a[y0:y1, x0:x1].copy()
    b[y0:y1, x0:x1] = 0
    # keep the body that is not head under the moved part (only pixels inside the head box move)
    ny0, nx0 = y0 + dy, x0 + dx
    for yy in range(region.shape[0]):
        for xx in range(region.shape[1]):
            p = region[yy, xx]
            if p[3] > 0:
                ty, tx = ny0 + yy, nx0 + xx
                if 0 <= ty < b.shape[0] and 0 <= tx < b.shape[1]:
                    b[ty, tx] = p
    return b


def put(a: np.ndarray, x: int, y: int, c: tuple[int, int, int]) -> None:
    if 0 <= y < a.shape[0] and 0 <= x < a.shape[1]:
        a[y, x, :3] = c
        a[y, x, 3] = 255


STUB = (128, 106, 139, 122)  # the blade's stub PixelLab drew in the split (unflipped x0, y0, x1, y1): recoloured to his blade
BLADE_COLS = {(217, 203, 176): (176, 141, 87), (184, 165, 138): (156, 106, 66), (144, 124, 141): (156, 106, 66),
              (110, 86, 130): (107, 66, 48), (118, 108, 152): (107, 66, 48), (107, 76, 138): (107, 66, 48)}


def snap(a: np.ndarray) -> np.ndarray:
    sys_path = str(ROOT / "tools" / "rig")
    import sys
    if sys_path not in sys.path:
        sys.path.insert(0, sys_path)
    from rig_bake import palette
    pal = palette()
    out = a.copy()
    keep = a[..., 3] >= 128
    rgb = a[..., :3][keep].astype(np.int32)
    d = ((rgb[:, None, :] - pal[None, :, :]) ** 2).sum(-1)
    out[keep, :3] = pal[d.argmin(1)]
    out[..., 3] = np.where(keep, 255, 0)
    return out


def main() -> None:
    """R3 (Run 20): the caved head is PixelLab's inpaint of the head region of its own lying drawing (assets/cutscenes/end/src/
    cave_pl0.png: the skull split by a downward blow, ichor in the white hair and on the ground; the blade's stub it drew is recoloured
    to his blade, which the hero's plunge lines up with). Cells: 0 the hit (the split, no ichor on the ground yet), 1-3 the wound with
    a drip running down out of the split (a 3-drawing loop, so the still body is never a held drawing)."""
    raw = np.array(Image.open(ROOT / "assets/cutscenes/end/src/cave_pl0.png").convert("RGBA"))
    for y in range(STUB[1], STUB[3]):
        for x in range(STUB[0], STUB[2]):
            p = tuple(int(v) for v in raw[y, x, :3])
            if raw[y, x, 3] > 0 and p in BLADE_COLS:
                raw[y, x, :3] = BLADE_COLS[p]
    cave = snap(raw)
    lying = np.array(Image.open(SRC).convert("RGBA"))[:, 0:160].copy()
    # the hit: the split, but the ground under the head is still clean (the lying drawing's own pixels there)
    hit = cave.copy()
    hit[146:, 100:160] = lying[146:, 100:160]
    cells = [hit]
    for k in range(3):
        c = cave.copy()
        for x, y0 in ((BLADE_X - 2, 128), (BLADE_X + 3, 132)):
            y = y0 + (k * 4 + (x % 3)) % 12  # a drip slides down out of the split, a pixel step at a time
            put(c, x, y, ICHOR)
            put(c, x, y + 1, ICHOR_D)
        cells.append(c)
    strip = np.concatenate(cells, axis=1)
    Image.fromarray(strip).save(OUT)
    sheet = Image.fromarray(np.concatenate([lying] + cells, axis=1)).crop((0, 80, 800, 160))
    sheet = sheet.resize((sheet.width * 4, sheet.height * 4), Image.NEAREST)
    bg = Image.new("RGBA", sheet.size, (52, 50, 70, 255))
    bg.alpha_composite(sheet)
    p = ROOT / "proofs/r20/c/head_cave_sheet.png"
    p.parent.mkdir(parents=True, exist_ok=True)
    bg.save(p)
    print(OUT, p)


if __name__ == "__main__":
    main()
