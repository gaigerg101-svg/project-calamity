"""Run 47 lane A, Block B: a calm breathing loop for the ending's lying Desire (a NEW file next to assets/cutscenes/end/desire_lying.png, which is never edited).

The ending shot (game/story/ending_shot.gd, closed) draws it lying on the shore from desire_lying.png: 6 drawings played [0,1,2,3,2,1], 11 ticks each = 5.5 drawings/s (the idle bar
is 7.5). This keeps the SAME poses (the drawings 0..3 are the pins, copied untouched) and puts one model drawing between each pair of neighbours (3 new, played forward and
back like the pins): [0 a 1 b 2 c 3 c 2 b 1 a], 66 ticks (the same 66), 5-6 ticks each = 10.9 drawings/s, hold <= 6. Nothing new moves: the model is asked for the breath between two of
the lying drawings; the cleanup is the Hall's (snap to the pins' colours, no specks, outline pass, alpha 0/255).

  python tools/r47/build_lying.py [--pick=1,1,1]   (which model frame of each take, 0 = f1)
Writes assets/cutscenes/end/desire_lying_r47.png (7 cells 160x160 = pin0, a, pin1, b, pin2, c, pin3) and desire_lying_r47.json (cell, anchor, the sequence and the holds).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import clean_desire as CD  # noqa: E402

ROOT = CD.ROOT
SRC = ROOT / "assets/cutscenes/end/desire_lying.png"
OUT = ROOT / "assets/cutscenes/end/desire_lying_r47.png"
OUT_JSON = ROOT / "assets/cutscenes/end/desire_lying_r47.json"
TAKES = ["ly_a_t1", "ly_b_t1", "ly_c_t1"]
CELL = 160


def align(a: np.ndarray, ref: np.ndarray) -> np.ndarray:
    """Shift a by up to +-3 px so its silhouette matches the pins' (the model may drift the whole figure by a pixel or two)."""
    best, bs = (0, 0), -1.0
    ma = a[..., 3] > 0
    mr = ref[..., 3] > 0
    for dy in range(-3, 4):
        for dx in range(-3, 4):
            s = np.roll(np.roll(ma, dy, 0), dx, 1)
            sc = float((s & mr).sum()) / max(1, int((s | mr).sum()))
            if sc > bs:
                bs, best = sc, (dy, dx)
    out = np.zeros_like(a)
    dy, dx = best
    src = a
    ys0, ys1 = max(0, dy), min(CELL, CELL + dy)
    xs0, xs1 = max(0, dx), min(CELL, CELL + dx)
    out[ys0:ys1, xs0:xs1] = src[ys0 - dy:ys1 - dy, xs0 - dx:xs1 - dx]
    return out


def main(argv: list[str]) -> int:
    o = dict(a[2:].split("=", 1) for a in argv[1:] if a.startswith("--") and "=" in a)
    pick = [int(v) for v in o.get("pick", "1,1,1").split(",")]
    sheet = np.array(Image.open(SRC).convert("RGBA"))
    pins = [sheet[:, k * CELL:(k + 1) * CELL].copy() for k in range(6)]
    ramp = CD.ramp_from(pins[:4], 3)
    outline = CD.outline_colour(ramp)
    cells: list[np.ndarray] = []
    for k in range(4):
        cells.append(pins[k])
        if k == 3:
            break
        take = CD.TAKES / TAKES[k]
        fs = sorted(take.glob("f*.png"), key=lambda p: int(p.stem[1:]))
        im = np.array(Image.open(fs[1 + pick[k]]).convert("RGBA"))
        a = CD.snap_frame(im, ramp)
        a = CD.specks_and_holes(a)
        a, _ = CD.drop_debris(a, 12)
        a = CD.outline_pass(a, outline)
        ref = np.maximum(pins[k], pins[k + 1])
        a = align(a, ref)
        cells.insert(len(cells), a)  # the new drawing follows its first pin; the next pin is appended on the next loop
    # cells so far: p0 a p1 b p2 c p3 (the loop appends the pin first, then the new one)
    strip = np.concatenate(cells, 1)
    Image.fromarray(strip).save(OUT)
    n = len(cells)
    seq = list(range(n)) + list(range(n - 2, 0, -1))  # 0..6 then 5..1
    holds = [6 if i % 2 == 0 else 5 for i in range(len(seq))]
    assert sum(holds) == 66, sum(holds)
    meta = {"cell": [CELL, CELL], "n": n, "anchor": [87, 152], "left": 0, "right": 159, "sequence": seq, "holds": holds, "pins": [0, 2, 4, 6], "source": "tools/r47/build_lying.py",
            "note": "the same poses as desire_lying.png 0..3 (copied), one model breath drawing between each pair; sequence = indices into this strip, holds in ticks (66 in all, as the old cycle)"}
    OUT_JSON.write_text(json.dumps(meta, indent=1), encoding="utf-8")
    print(f"{OUT.name}: {n} cells, sequence {seq}, holds {holds}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
