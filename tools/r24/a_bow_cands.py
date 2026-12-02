#!/usr/bin/env python3
"""Run 24 lane A (item 4): the bow's big hit in its OWN shape (Run 23's honest list: the puncture is its 3rd look made bigger). Candidates of
the new calamity/pierce-through (tools/pixelfx/src/fx/calamity/pierce-through.js: a solid shaft out the far side drawn forward to a point, a
long flat star, the exit spray forward; no ring, no ball, no dotted streak) beside K = the shipped puncture, next to the hero at his contact
drawing, with the Run 23 tool (tools/r23/a_fx_cands.py: render, speck filter, ink outline, sheet).
  python tools/r24/a_bow_cands.py [--render]   -> assets/wip/fx/r23a_bowshape_<L>_sagitta/, proofs/r24/a/fx_pick/bowshape_sagitta.png
"""
from __future__ import annotations

import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r23"))
import a_fx_cands as r23  # noqa: E402

r23.OUT = ROOT / "proofs" / "r24" / "a" / "fx_pick"
CANDS = {
    "K": {"approved": "hit_r23a_sagitta_big", "why": "now (Run 23): the puncture, a hot half-star and a back-spray cone (the 3rd bow look, bigger)"},
    "A": {"effect": "calamity/pierce-through", "extra": {"height": 14, "reach": 46, "spark": 0.42, "seed": 5, "thick": 2, "star": 22}, "keep": 12, "minblob": 3, "pivot": "0,-14",
          "why": "through: a 46 px solid shaft (5 px thick at the hit) out the far side drawn forward, a long flat star, the exit spray forward"},
    "B": {"effect": "calamity/pierce-through", "extra": {"height": 14, "reach": 36, "spark": 0.5, "seed": 9, "thick": 2, "star": 26}, "keep": 7, "minblob": 3, "pivot": "0,-14",
          "why": "A shorter (36 px shaft) with a bigger star (26) and a wider spray: compact and bright"},
    "C": {"effect": "calamity/pierce-through", "extra": {"height": 14, "reach": 60, "spark": 0.55, "seed": 5, "thick": 3, "star": 22}, "keep": 13, "minblob": 3, "pivot": "0,-14",
          "why": "A longer (60 px shaft, 7 px thick at the hit), a wider spray: the most 'through'"},
}


def main() -> int:
    if "--render" in sys.argv:
        for letter, c in CANDS.items():
            r23.render("bowshape", letter, c, "sagitta")
    r23.sheet("bowshape", "sagitta", CANDS)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
