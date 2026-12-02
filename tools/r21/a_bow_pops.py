#!/usr/bin/env python3
"""Run 21 lane A (P2): the bow audit's pop number, from the per-tick log of tools/r21/a_bow_audit.gd (numbers only).

  python tools/r21/a_bow_pops.py proofs/r21/a_bow/audit_<label>.json

For every two ticks of one shot it takes the two body drawings on screen (strip cell, aligned on each clip's anchor = his feet) and finds
the whole-body shift (dx, dy in -14..14) that best lays one silhouette on the other (most shared opaque pixels). A drawing redrawn in place
(an arm moving, a hand flung back) has its best shift at 0; a body that jumps has it at the jump. pop = the largest |shift| of the shot.
Also prints the audit's hold (same picture, ticks) and the bow hand's jump.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
ART = ROOT / "assets" / "approved" / "hero_pl"
DATA = ROOT / "data" / "anim" / "hero_pl"
_cells: dict = {}


def cell(clip: str, i: int) -> tuple[np.ndarray, tuple[int, int]] | None:
    key = (clip, i)
    if key not in _cells:
        js = DATA / f"{clip}.json"
        png = ART / f"{clip}.png"
        if not js.exists() or not png.exists():
            _cells[key] = None
        else:
            meta = json.loads(js.read_text(encoding="utf-8"))
            cw, ch = meta["cell"]
            im = np.array(Image.open(png).convert("RGBA"))
            _cells[key] = (im[:ch, i * cw:(i + 1) * cw, 3] == 255, tuple(meta["anchor"]))
    return _cells[key]


def best_shift(a, b) -> tuple[int, int]:
    ma, (ax, ay) = a
    mb, (bx, by) = b
    R = 14
    H = max(ma.shape[0], mb.shape[0]) + 2 * R + 40
    W = max(ma.shape[1], mb.shape[1]) + 2 * R + 40
    ox, oy = W // 2, H - R - 10  # the shared feet point

    def put(m, axx, ayy):
        c = np.zeros((H, W), bool)
        y0, x0 = oy - ayy, ox - axx
        c[y0:y0 + m.shape[0], x0:x0 + m.shape[1]] = m
        return c
    A = put(ma, ax, ay)
    B = put(mb, bx, by)
    best, bs = -1, (0, 0)
    for dy in range(-R, R + 1):
        Bs = np.roll(B, dy, axis=0)
        for dx in range(-R, R + 1):
            n = int(np.logical_and(A, np.roll(Bs, dx, axis=1)).sum())
            if n > best or (n == best and abs(dx) + abs(dy) < abs(bs[0]) + abs(bs[1])):
                best, bs = n, (dx, dy)
    return bs


def main() -> int:
    d = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
    worst = 0.0
    for s in d["shots"]:
        rows = [r for r in s["rows"] if r["move"]]
        pop, at = 0.0, ""
        for p, r in zip(rows, rows[1:]):
            if (p["anim"], p["fr"]) == (r["anim"], r["fr"]):
                continue
            a, b = cell(p["anim"], p["fr"]), cell(r["anim"], r["fr"])
            if a is None or b is None:
                continue
            dx, dy = best_shift(a, b)
            m = (dx * dx + dy * dy) ** 0.5
            if m > pop:
                pop, at = m, f"{p['anim']}:{p['fr']}->{r['anim']}:{r['fr']} ({dx},{dy})"
        s["shift_pop"] = round(pop, 1)
        worst = max(worst, pop) if s["kind"] == "quick" else worst
        print(f"{s['ctx']:5s} {s['band']:8s} {s['kind']:6s} pop {pop:4.1f} {at:52s} hold {s['hold']:3d} bowpop {s['bowpop']:4.1f} clips {','.join(s['clips'])}")
    print("worst quick-shot pop", round(worst, 1))
    Path(sys.argv[1]).write_text(json.dumps(d), encoding="utf-8")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
