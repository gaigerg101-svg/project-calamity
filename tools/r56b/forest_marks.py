#!/usr/bin/env python3
"""Run 56 lane B: one landmark at each of the Forest's four lesson spots (WORLD > R56 BACKGROUNDS; data/world_r56/bands/forest.json), so
"where I learned the dash" is a place. Each stands on the floor line (its base 6 px under y 320, behind the chunk's play art: z -12 under
the ForestLevel's -9 = -21, the play art's -19 hides the base), palette-snapped, nothing lighter than 0.30 (never brighter than the fighters).
The rule: the landmark stands BESIDE its lesson's spot, on the far side from his approach (he walks right), never on the spot itself:
  the first Mawroot (wakes at ForestLevel.WAKE_X 900): the arched fallen trunk at x 1120..;
  the shrine (SHRINE_X 1400, its sprite 1366..1434): carved standing stones from x 1446;
  the Gold Bloom (s2, x 1620): a second ring of carved stones from x 1690;
  the dash pit (PIT_X0 2600 .. PIT_X1 2785): the broken rope bridge's posts on the FAR lip, from x 2795 (the landing he dashes to;
  on the near lip their ropes hung behind his head at the spot he dashes from: moved 18:42).

    python tools/r56b/forest_marks.py
"""
from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
RAW = ROOT / "proofs/r56/b/raw"
OUT = ROOT / "art/arenas/forest56"
RES = "res://art/arenas/forest56/"
FLOOR = 320
MARKS = [("mawroot", "b42_trunk_1", 1120, "left"), ("shrine", "b43_stones_0", 1446, "left"), ("bloom", "b43_stones_3", 1690, "left"),
         ("dash_pit", "b44_posts_1", 2795, "left")]


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    pieces = []
    for name, src, x, anchor in MARKS:
        dst = OUT / f"mark_{name}_r56.png"
        # the stones keep their own colours (snapped, <= 0.30); the trunk and the posts came back near-black on the dark forest (unreadable
        # in game, 18:25): their values are spread over 0.07..0.30 (rank-mapped, own hues kept), still under the fighters
        mode = ["snap", str(RAW / f"{src}.png"), str(dst), "--max=0.30"] if "stones" in src else             ["band", str(RAW / f"{src}.png"), str(dst), "--lo=0.07", "--hi=0.30", "--chroma=1.0", "--gamma=0.8"]
        subprocess.run([sys.executable, str(ROOT / "tools/r56b/tone.py")] + mode, check=True, capture_output=True)
        im = Image.open(dst).convert("RGBA")
        im = im.crop(im.split()[3].getbbox())
        im.save(dst)
        px = x if anchor == "left" else x - im.size[0]
        pieces.append({"name": name, "png": RES + dst.name, "rate": 1.0, "x": px, "y": FLOOR + 6 - im.size[1], "z": -12})
    data = {"_about": "Run 56 lane B: the Forest's lesson-spot landmarks (R56Bands; WORLD > R56 BACKGROUNDS). Built by tools/r56b/forest_marks.py.",
            "_rule": "one landmark beside each lesson spot (the first Mawroot, the shrine, the Gold Bloom, the dash pit), on the far side, on the floor line",
            "spaces": {"forest": {"pieces": pieces}}}
    (ROOT / "data/world_r56/bands/forest.json").write_text(json.dumps(data, indent=1) + "\n", newline="\n")
    print(json.dumps(pieces))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
