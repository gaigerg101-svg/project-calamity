#!/usr/bin/env python3
"""Run 62 lane H: the Headmaster's contrast against the hall behind him (tools/r18/art_checks.py contrast_pair: the share of his outline whose inner
band is within 0.12 luminance of the backdrop band; FAIL at >= 0.25), from film62h.gd --only=contrast pairs (c<k>_full.png / c<k>_bg.png, sRGB).
python tools/r62h/contrast62h.py <dir with c*_full.png>"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "r18"))
import art_checks  # noqa: E402


def main() -> int:
    d = Path(sys.argv[1])
    lows, gaps = [], []
    for f in sorted(d.glob("c*_full.png")):
        full = np.asarray(Image.open(f).convert("RGB")).astype(np.int16)
        bg = np.asarray(Image.open(str(f).replace("_full", "_bg")).convert("RGB")).astype(np.int16)
        mask = np.abs(full - bg).sum(axis=2) > 0
        pos = Path(str(f).replace("_full.png", "_pos.txt"))
        if pos.exists():  # only his own box: the hall's candles and dust animate between the two stills
            bx, by = (int(v) for v in pos.read_text().split())
            box = np.zeros_like(mask)
            box[max(0, by - 100):by + 4, max(0, bx - 70):bx + 70] = True
            mask &= box
        r = art_checks.contrast_pair(full.astype(np.uint8), bg.astype(np.uint8), mask)
        print(f.name, "mask px", int(mask.sum()), r)
        if r.get("n"):
            lows.append(r["low"])
            gaps.append(r["median_gap"])
    if lows:
        print("MEAN low %.3f (fail >= %.2f)  median gap %.3f  worst low %.3f" % (sum(lows) / len(lows), art_checks.CONTRAST_FAIL, sum(gaps) / len(gaps), max(lows)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
