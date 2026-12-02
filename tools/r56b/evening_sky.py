#!/usr/bin/env python3
"""Run 56 lane B: the evening's sky (WORLD > R56 BACKGROUNDS; data/world_r56/bands/evening.json): the town's sky (the Mill Yard's far, the
dead god's face) toned to the indigo night ramp (tools/r56b/tone.py band --ramp), then 46 one-pixel stars on the flat night sky only
(a 5x5 block of one colour around the pixel, rows 2..150, seeded 5656; palette #9a8cb8 / #8173a6 / #b3a2c4).

    python tools/r56b/evening_sky.py
"""
from __future__ import annotations

import random
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
RAMP = "#0d1024,#131833,#1c1838,#1a2142,#2a2450,#222b54,#3b3368,#2c3764,#50467f,#394572,#685b94,#4a577f,#8173a6,#767f9e"


def main() -> int:
    out = ROOT / "art/arenas/evening56/sky_r56.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run([sys.executable, str(ROOT / "tools/r56b/tone.py"), "band", str(ROOT / "art/arenas/training56/far.png"), str(out),
                    "--lo=0.03", "--hi=0.24", "--chroma=1.0", "--gamma=1.2", "--ramp=" + RAMP], check=True, capture_output=True)
    a = np.asarray(Image.open(out).convert("RGBA")).copy()
    rnd = random.Random(5656)
    h, w = a.shape[:2]
    cols = [(0x9a, 0x8c, 0xb8), (0x81, 0x73, 0xa6), (0xb3, 0xa2, 0xc4)]
    n = tries = 0
    while n < 46 and tries < 5000:
        tries += 1
        x, y = rnd.randrange(2, w - 2), rnd.randrange(2, 150)
        blk = a[y - 2:y + 3, x - 2:x + 3, :3].reshape(-1, 3)
        if (blk == blk[0]).all():
            c = cols[0 if rnd.random() < 0.6 else (1 if rnd.random() < 0.7 else 2)]
            a[y, x, :3] = c
            n += 1
    Image.fromarray(a, "RGBA").save(out)
    print(out, "stars", n)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
