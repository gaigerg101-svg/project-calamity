#!/usr/bin/env python3
"""trim_cap: caps the gold trim (b08d57) of hero drawings at CAP px (idle 22 x 1.3), Run 10 lane A (critic, b1: the repaired down-air and dash
slash had 41-57 trim px and read as gold armour).

    python -I tools/pixellab/pops/trim_cap.py [--cap=29] clip [clip ...]
Per drawing over the cap, the trim pixels deepest in the coat (most cloth neighbours) become slate (4a4e5c) first; the face (top 13 rows) is
never touched. Alpha and every other pixel stay. Writes the installed strip in place.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import clip_measure as cm  # noqa: E402

TRIM = np.array([0xB0, 0x8D, 0x57])
SLATE = np.array([0x4A, 0x4E, 0x5C])
CLOTH = [(0x23, 0x20, 0x2B), (0x2E, 0x27, 0x42), (0x4A, 0x4E, 0x5C)]
HEAD_ROWS = 13


def cap_cell(c: np.ndarray, cap: int) -> int:
    op = c[..., 3] > 127
    trim = op & (c[..., :3] == TRIM).all(-1)
    n = int(trim.sum())
    if n <= cap:
        return 0
    rows = np.nonzero(op.any(axis=1))[0]
    top = int(rows[0])
    cloth = np.zeros(op.shape, bool)
    for col in CLOTH:
        cloth |= op & (c[..., :3] == np.array(col)).all(-1)
    h, w = op.shape
    cand = []
    for y, x in zip(*np.nonzero(trim)):
        if y - top < HEAD_ROWS:
            continue
        k = 0
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                yy, xx = y + dy, x + dx
                if (dy or dx) and 0 <= yy < h and 0 <= xx < w and cloth[yy, xx]:
                    k += 1
        cand.append((k, y, x))
    cand.sort(reverse=True)
    m = 0
    for k, y, x in cand[: n - cap]:
        c[y, x, :3] = SLATE
        m += 1
    return m


def main() -> int:
    cap = 29
    clips = []
    for a in sys.argv[1:]:
        if a.startswith("--cap="):
            cap = int(a[6:])
        else:
            clips.append(a)
    for clip in clips:
        info = json.loads((cm.CLIPS / f"{clip}.json").read_text(encoding="utf-8"))
        cw, ch = info["cell"]
        p = cm.STRIPS / f"{clip}.png"
        s = np.array(Image.open(p).convert("RGBA"))
        tot = []
        for i in range(s.shape[1] // cw):
            cell = s[:ch, i * cw:(i + 1) * cw]
            tot.append(cap_cell(cell, cap))
            s[:ch, i * cw:(i + 1) * cw] = cell
        Image.fromarray(s).save(p)
        print(clip, "trim px moved to slate per drawing:", tot)
    return 0


if __name__ == "__main__":
    sys.exit(main())
