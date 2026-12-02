#!/usr/bin/env python3
"""head_restore (Run 11 A7, critic b2: in Starfall's arms-up running drawings the raised arms cover the head, no hair, no cap): pastes the head
of a source drawing of the same clip (cap and face, rows HEAD_TOP..HEAD_BOT of the source) IN FRONT of the arms of each target drawing,
lined up by the waist, so the arms read as raised beside / behind the head. Offline, one full-body drawing per drawing.

    python -I tools/pixellab/pops/head_restore.py magic_starfall_run <source drawing> <first target> <last target>
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[3]


def waist_x(c: np.ndarray) -> float:
    m = c[34:39, :, 3] > 127
    xs = np.where(m.any(axis=0))[0]
    return float(xs.mean()) if len(xs) else 32.0


def main() -> int:
    clip, src, t0, t1 = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]), int(sys.argv[4])
    info = json.loads((ROOT / "data" / "anim" / "hero_pl" / f"{clip}.json").read_text(encoding="utf-8"))
    w = int(info["cell"][0])
    p = ROOT / "assets" / "approved" / "hero_pl" / f"{clip}.png"
    a = np.array(Image.open(p).convert("RGBA"))
    s = a[:, src * w:(src + 1) * w].copy()
    rows = np.where((s[..., 3] > 127).any(axis=1))[0]
    top = int(rows.min())
    bot = top + 11  # cap + face, above the shoulders
    cols = np.where((s[top:bot, :, 3] > 127).any(axis=0))[0]
    x0, x1 = int(cols.min()), int(cols.max()) + 1
    head = s[top:bot, x0:x1]
    sw = waist_x(s)
    for i in range(t0, t1 + 1):
        c = a[:, i * w:(i + 1) * w]
        dx = int(round(waist_x(c) - sw))
        for yy in range(head.shape[0]):
            for xx in range(head.shape[1]):
                px = head[yy, xx]
                tx = x0 + xx + dx
                if px[3] > 127 and 0 <= tx < w:
                    c[top + yy, tx] = px
        print(f"{clip} d{i}: head pasted at dx {dx}")
    Image.fromarray(a).save(p)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
