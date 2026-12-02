"""Run 27 lane S: pack Seren's clips into assets/npc/seren/seren.png + seren.json (the enemies' sheet format NpcArt reads: cell, anchor,
clips {row, frames, fps, loop, holds}). Every drawing is snapped to the palette (tools/r20/anim_compare.ship: alpha 0/255) and set on the feet
line (its lowest body pixel on y = ANCHOR_Y, the sword ignored: the lowest row with >= 3 opaque pixels).
Clip sources: proofs/r27/s/clips/<src>/NNNN.png (the skeleton redraws) and the base drawing; a "breath" drawing = the base with every row
above the belt moved down 1 px (the rig bake fallback, no generation).
python tools/r27/s_pack.py"""
from __future__ import annotations

import json
import os
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r20"))
from anim_compare import ship  # noqa: E402

CLIPS_DIR = ROOT / "proofs" / "r27" / "s" / "clips"
BASE = ROOT / "assets" / "npc" / "seren" / "src" / "base_1.png"
OUT = ROOT / "assets" / "npc" / "seren"
CELL = (96, 80)
ANCHOR = (40, 77)  ## the feet row is ANCHOR_Y - 1 (the row on the floor line, as the enemies' sheets)
BELT_Y = 52  ## rows above this move for the breath drawing


def despeckle(a: np.ndarray, min_px: int = 6) -> np.ndarray:
    """Drop opaque islands smaller than min_px pixels (the skeleton redraw leaves stray specks)."""
    from collections import deque
    m = a[..., 3] > 0
    seen = np.zeros_like(m)
    h, w = m.shape
    for y in range(h):
        for x in range(w):
            if m[y, x] and not seen[y, x]:
                q, comp = deque([(y, x)]), []
                seen[y, x] = True
                while q:
                    cy, cx = q.popleft()
                    comp.append((cy, cx))
                    for dy in (-1, 0, 1):
                        for dx in (-1, 0, 1):
                            ny, nx = cy + dy, cx + dx
                            if 0 <= ny < h and 0 <= nx < w and m[ny, nx] and not seen[ny, nx]:
                                seen[ny, nx] = True
                                q.append((ny, nx))
                if len(comp) < min_px:
                    for cy, cx in comp:
                        a[cy, cx] = 0
    return a


OUTLINE_FROM = [(0x0b, 0x09, 0x12), (0x1a, 0x15, 0x26)]
OUTLINE_TO = (0x23, 0x20, 0x2b)  ## the hero's own outline colour (golem_char): the judge saw her outline as crisper/darker than his


def soften_outline(a: np.ndarray) -> np.ndarray:
    """Her silhouette's edge pixels in ink / night become the hero's outline colour (his softer outline); the inside stays."""
    op = a[..., 3] > 0
    pad = np.pad(op, 1)
    edge = op & ~(pad[:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, :-2] & pad[1:-1, 2:])
    for c in OUTLINE_FROM:
        m = edge & (a[..., 0] == c[0]) & (a[..., 1] == c[1]) & (a[..., 2] == c[2])
        a[m, 0], a[m, 1], a[m, 2] = OUTLINE_TO
    return a


def load(p: Path) -> np.ndarray:
    return soften_outline(despeckle(ship(Image.open(p).convert("RGBA"))[0]))


def feet_y(a: np.ndarray) -> int:
    rows = (a[..., 3] > 0).sum(1)
    ys = np.where(rows >= 3)[0]
    return int(ys.max()) if len(ys) else ANCHOR[1]


def on_line(a: np.ndarray) -> np.ndarray:
    s = ANCHOR[1] - 1 - feet_y(a)
    b = np.roll(a, s, axis=0)
    if s > 0:
        b[:s] = 0
    elif s < 0:
        b[s:] = 0
    return b


def breath(a: np.ndarray) -> np.ndarray:
    b = a.copy()
    b[1:BELT_Y + 1] = a[0:BELT_Y]
    b[0] = 0
    # the row the torso left behind at the belt: keep the original belt row (no gap)
    b[BELT_Y] = np.where(b[BELT_Y][..., 3:4] > 0, b[BELT_Y], a[BELT_Y])
    return b


def frames(src: str, idx: list[int]) -> list[np.ndarray]:
    return [on_line(load(CLIPS_DIR / src / ("%04d.png" % i))) for i in idx]


def main() -> None:
    base = on_line(load(BASE))
    rows: list[tuple[str, list[np.ndarray], list[int], bool]] = []
    have = lambda s: (CLIPS_DIR / s / "0000.png").exists()  # noqa: E731
    rows.append(("idle", [base, breath(base)], [12, 12], True))
    if have("walk"):
        rows.append(("walk", frames("walk", list(range(8))), [6] * 8, True))
    if have("thrust"):
        t = frames("thrust", list(range(7)))
        # the Duelist's thrust row: 0-4 draw back (the tell), 5-7 the thrust, 8 back to guard (GiltDuelist._frame_index picks them)
        rows.append(("thrust", t + [t[6], t[0]], [4, 4, 4, 4, 4, 2, 3, 6, 8], False))
        rows.append(("stance", [t[0], breath(t[0])], [12, 12], True))
        rows.append(("hurt", [t[3], t[4], t[2]], [6, 6, 6], False))  # the stagger after a parry: she reels on the draw-back drawings
        rows.append(("block", [t[0], t[1]], [6, 12], False))
    if have("talk"):
        rows.append(("talk", frames("talk", [0, 1, 2]), [8, 8, 8], True))
    if have("offer_hand"):
        rows.append(("offer_hand", frames("offer_hand", [0, 1, 2, 3]), [5, 5, 6, 30], False))
    if have("sit"):
        rows.append(("sit", frames("sit", [0, 1, 2]), [6, 8, 30], False))
    if have("step_back"):
        rows.append(("step_back", frames("step_back", [0, 1, 2, 3, 4]), [5, 5, 5, 6, 30], False))
    # hand cleanup of the skeleton redraw's strays (seen at 4x): the sit's first drawing has the blade's lavender smeared round the boots
    # (rows 70+) and a 3 px fleck off the ponytail
    for name, fr, _h, _l in rows:
        if name == "sit":
            a0 = fr[0]
            lav = (a0[..., 0] == 0x76) & (a0[..., 1] == 0x6c) & (a0[..., 2] == 0x98)
            band = np.zeros_like(lav)
            band[70:, :] = True
            a0[lav & band] = 0
            a0[33:38, 21:24] = 0 if a0[33:38, 21:24, 3].sum() < 255 * 4 else a0[33:38, 21:24]
    n = max(len(r[1]) for r in rows)
    sheet = np.zeros((CELL[1] * len(rows), CELL[0] * n, 4), np.uint8)
    meta = {"id": "seren", "cell": list(CELL), "anchor": list(ANCHOR), "clips": {}}
    for r, (name, fr, holds, loop) in enumerate(rows):
        for i, a in enumerate(fr):
            sheet[r * CELL[1]:(r + 1) * CELL[1], i * CELL[0]:(i + 1) * CELL[0]] = a
        meta["clips"][name] = {"row": r, "frames": len(fr), "fps": max(1, round(60 / max(1, sum(holds) / len(holds)))), "loop": loop, "holds": holds}
    Image.fromarray(sheet, "RGBA").save(OUT / "seren.png")
    (OUT / "seren.json").write_text(json.dumps(meta, indent=1))
    print("seren.png", sheet.shape, [r[0] for r in rows])


if __name__ == "__main__":
    main()
