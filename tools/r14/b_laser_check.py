#!/usr/bin/env python3
"""Run 14 lane B: the laser's first frame must not black out (or white out) the scene around it.

  python -I tools/r14/b_laser_check.py <frames root>      every <root>/laser_*/ dir: f001 = the frame before, f002 = the shot's first frame

For each shot: the share of the screen (HUD rows left out) that got darker by more than 0.06 luminance must stay under 2 % (a faint aim line that ends with the shot is about 1 %)
(Run 13's disc: about 9 % in the Pitch room and the Chamber), the share that got brighter by more than 0.30 under 6.5 % (the beam itself is
about 2-3 %; Run 13's white disc at sunset: about 10 %), and the mean brightness of everything that did not get brighter must not fall.
Exit 1 when any shot fails.
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image

HUD_ROWS = 50


def lum(p: Path) -> np.ndarray:
    a = np.asarray(Image.open(p).convert("RGB")).astype(np.float32) / 255.0
    return (a * np.array([0.299, 0.587, 0.114], dtype=np.float32)).sum(-1)[HUD_ROWS:]


def main() -> int:
    root = Path(sys.argv[1])
    bad = 0
    dirs = sorted(d for d in root.glob("laser_*") if d.is_dir())
    if not dirs:
        print("no laser_* dirs under", root)
        return 1
    for d in dirs:
        a, b = d / "f001.png", d / "f002.png"
        if not a.exists() or not b.exists():
            print(f"{d.name}: frames missing  FAIL")
            bad += 1
            continue
        la, lb = lum(a), lum(b)
        diff = lb - la
        darker = float((diff < -0.06).mean()) * 100.0
        whiter = float((diff > 0.30).mean()) * 100.0
        away = diff <= 0.02  # everything the beam and its light did not brighten
        mean_before, mean_after = float(la[away].mean()), float(lb[away].mean())
        ok = darker < 2.0 and whiter < 6.5 and mean_after >= mean_before - 0.004
        print(f"{d.name}: darker {darker:.2f} %  much brighter {whiter:.2f} %  mean away from the beam {mean_before:.4f} -> {mean_after:.4f}  {'ok' if ok else 'FAIL'}")
        bad += 0 if ok else 1
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
