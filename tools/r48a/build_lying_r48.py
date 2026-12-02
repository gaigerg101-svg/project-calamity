"""Run 48 lane A: the lying breath, re-picked from Run 47's own takes (no new generation).

Run 47's loop (tools/r47/build_lying.py -> desire_lying_r47.png) put one model drawing between each pair of the old poses, frame f2 of each take:
  * between poses 0 and 1, which are near twins (7 % of pixels differ), its drawing 'a' is the whole body redrawn and shifted (65 % vs both
    neighbours): played twice a cycle it is a full-body twitch where the old loop is still;
  * between 2 and 3 (the wing lift, 52 %) its drawing 'c' sits beside pose 2 (25 % / 51 %): the lift is still one 51 % jump.
This build keeps the old poses 0..3 byte for byte and takes, from the same three takes (assets/wip/r47a/takes/ly_b_t1, ly_c_t1; ly_a_t1 dropped),
the frames that sit between their pins, cleaned by build_lying's own chain (snap to the pins' ramp, specks, debris, the outline pass, aligned):
  [P0, P1, b f1, P2, c f2, c f3, P3]  -> steps 0.07 0.27 0.38 0.25 0.39 0.34 (Run 47's loop: 0.65 0.64 0.41 0.21 0.25 0.51; the old: 0.07 0.33 0.52)
Then (--edge, default on) each new drawing's 1 px outline takes the colour the nearer pin has on the same edge pixel, where that pin has an edge
pixel there: the pins keep ~30 % near-dark shades on their outline and the cleaner paints every edge the darkest colour, so a pin / new / pin
alternation would flash its outline (Run 47 ITER_A: the lunge-windup pair).
Writes assets/cutscenes/end/desire_lying_r48.png (7 cells 160x160) + desire_lying_r48.json (the Run 47 json's format: sequence [0..6..1], holds 6/5,
66 ticks a cycle as the old [0,1,2,3,2,1] x 11).

  python tools/r48a/build_lying_r48.py [--pick=b1,c2,c3] [--edge=0]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/r47"))
sys.path.insert(0, str(ROOT / "tools/r48a"))
import build_lying as BL  # noqa: E402
import clean_desire as CD  # noqa: E402
from lying_mid import share  # noqa: E402

CELL = 160
OUT = ROOT / "assets/cutscenes/end/desire_lying_r48.png"
OUT_JSON = ROOT / "assets/cutscenes/end/desire_lying_r48.json"
TAKE_OF = {"a": 0, "b": 1, "c": 2}


def edge_of(m: np.ndarray) -> np.ndarray:
    p = np.pad(m, 1)
    h, w = m.shape
    clear4 = ~p[0:h, 1:w + 1] | ~p[2:h + 2, 1:w + 1] | ~p[1:h + 1, 0:w] | ~p[1:h + 1, 2:w + 2]
    return m & clear4


def edge_match(a: np.ndarray, left: np.ndarray, right: np.ndarray) -> np.ndarray:
    """a's edge pixels take the colour of the nearer pin's edge pixel at the same place (left first when both match equally)."""
    out = a.copy()
    ea = edge_of(a[..., 3] > 0)
    dl, dr = share(left, a), share(a, right)
    order = [left, right] if dl <= dr else [right, left]
    done = np.zeros_like(ea)
    for pin in order:
        ep = edge_of(pin[..., 3] > 0)
        m = ea & ep & ~done
        out[m, :3] = pin[m, :3]
        done |= m
    return out


def main(argv: list[str]) -> int:
    o = dict(a[2:].split("=", 1) for a in argv[1:] if a.startswith("--") and "=" in a)
    picks = o.get("pick", "b1,c2,c3").split(",")
    edge = o.get("edge", "1") != "0"
    sheet = np.array(Image.open(BL.SRC).convert("RGBA"))
    pins = [sheet[:, k * CELL:(k + 1) * CELL].copy() for k in range(6)]
    ramp = CD.ramp_from(pins[:4], 3)
    outline = CD.outline_colour(ramp)
    new: dict[str, np.ndarray] = {}
    for p in picks:
        k = TAKE_OF[p[0]]
        f = CD.TAKES / BL.TAKES[k] / f"f{int(p[1:])}.png"
        im = np.array(Image.open(f).convert("RGBA"))
        a = CD.snap_frame(im, ramp)
        a = CD.specks_and_holes(a)
        a, _ = CD.drop_debris(a, 12)
        a = CD.outline_pass(a, outline)
        a = BL.align(a, np.maximum(pins[k], pins[k + 1]))
        if edge:
            a = edge_match(a, pins[k], pins[k + 1])
        new[p] = a
    cells: list[np.ndarray] = []
    names: list[str] = []
    for k in range(4):
        cells.append(pins[k])
        names.append(f"P{k}")
        for p in picks:
            if TAKE_OF[p[0]] == k:
                cells.append(new[p])
                names.append(p)
    strip = np.concatenate(cells, 1)
    n = len(cells)
    Image.fromarray(strip).save(OUT)
    seq = list(range(n)) + list(range(n - 2, 0, -1))
    holds = [6 if i % 2 == 0 else 5 for i in range(len(seq))]
    pins_at = [i for i, nm in enumerate(names) if nm.startswith("P")]
    meta = {"cell": [CELL, CELL], "n": n, "anchor": [87, 152], "left": 0, "right": 159, "sequence": seq, "holds": holds, "pins": pins_at,
            "cells": names, "source": "tools/r48a/build_lying_r48.py",
            "note": "the old poses 0..3 (desire_lying.png, copied) and Run 47's take frames that sit between them (ly_b f1, ly_c f2 + f3; ly_a dropped: a "
                    "full-body redraw between two near-twin poses); sequence = indices into this strip, holds in ticks (%d a cycle, as the old)" % sum(holds)}
    OUT_JSON.write_text(json.dumps(meta, indent=1), encoding="utf-8")
    steps = [share(x, y) for x, y in zip(cells, cells[1:])]
    print(f"{OUT.name}: {n} cells {names}, sequence {seq}, holds {holds} ({sum(holds)} ticks)")
    print("steps " + " ".join(f"{s:.2f}" for s in steps) + f"  max {max(steps):.2f}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
