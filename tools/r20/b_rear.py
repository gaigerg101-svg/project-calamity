#!/usr/bin/env python3
"""Run 20 lane B (GG live: "more polish ... basic attack animations"; the audit: the monster's shared cast strike `m_strike` was 3
near-identical drawings over 30 ticks, a cape flick): the crawl form REARS AND SCREECHES (6 keyed poses) on lane C's rig of its crawl
drawing (tools/rig/gallop.py PARTS, f721), baked by tools/rig/rig_bake.py (RotSprite, palette snap, outline close: zero-mixel by
construction). The pipeline's method (docs/design/ANIM_PIPELINE.md): motion authored on the rig; the bake ships.

python tools/r20/b_rear.py -> assets/bosses/desire_r15/src_r20b/rear_rig.json; then rig_bake.py rear_rig.json <dir>
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "rig"))
from gallop import PARTS, ROOT  # noqa: E402

OUT = ROOT / "assets/bosses/desire_r15/src_r20b"


def key(trot: float, dy: float, hind: float, front: float, lift: float, cape: float, head: float) -> dict:
    return {
        "lift": lift,
        "torso": {"rot": trot, "dx": 0.0, "dy": dy},
        "hind_near": {"rot": hind}, "hind_far": {"rot": hind - 5.0},
        "front_near": {"rot": front}, "front_far": {"rot": front - 6.0},
        "hind_shin": {"rot": 0.75 * max(0.0, -hind)},
        "front_fore": {"rot": -0.5 * max(0.0, front)},
        "cape": {"rot": cape}, "head": {"rot": head},
    }


#                 torso  dy   hind   front  lift cape  head
FRAMES = [
    key(5.0, 3.0, -34.0, 14.0, 0.0, 2.0, -4.0),     # 0 gather: chest down onto the claws, head low (anticipation)
    key(-10.0, 1.0, -18.0, -26.0, 2.0, -4.0, 4.0),  # 1 rear: the chest comes up, the fore claws leave the deck
    key(-20.0, 0.0, -8.0, -48.0, 4.0, -9.0, -6.0),  # 2 apex: reared high, claws up, the head thrown back (the screech)
    key(-6.0, 0.0, -14.0, -16.0, 1.0, 7.0, 12.0),   # 3 thrust: it snaps forward, the head driven out (the shots leave)
    key(3.0, 2.0, -26.0, 8.0, 0.0, 9.0, 5.0),       # 4 settle: the claws slam back down, the cape still rising (it lags)
    key(2.0, 1.0, -22.0, 4.0, 0.0, 4.0, 1.0),       # 5 recover: back toward the crouch
]


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    rig = {"source": "assets/cutscenes/r20_pipeline/src/f721.png", "parts": PARTS, "frames": FRAMES, "ground": 121}
    (OUT / "rear_rig.json").write_text(json.dumps(rig, indent=1), encoding="utf-8")
    print(OUT / "rear_rig.json")


if __name__ == "__main__":
    main()
