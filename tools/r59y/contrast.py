#!/usr/bin/env python3
"""Run 59 lane Y, N9: the play pieces' brightness against the band right behind them, from the room's OWN stills (tools/r59y/shots.py:
<room>_t030.png with everything, <room>_band.png with the play layer hidden, pieces.json = each piece's screen rect at that frame).
A piece's pixels = where the two stills differ inside its rect; its value step = |median lum (shown) - median lum (band)| over those pixels
(lum = Rec.709 luma of the sRGB values, 0..1). PASS when every piece steps >= --min (0.15). The hero is listed too.

  python tools/r59y/contrast.py proofs/r59/y/after2 [--min=0.15] [--csv=out.csv]
"""
import json, sys
from pathlib import Path
import numpy as np
from PIL import Image

def lum(a):
    a = a.astype(float) / 255.0
    return 0.2126 * a[..., 0] + 0.7152 * a[..., 1] + 0.0722 * a[..., 2]

def main() -> int:
    d = Path(sys.argv[1]); mn = 0.15
    for a in sys.argv[2:]:
        if a.startswith("--min="): mn = float(a.split("=", 1)[1])
    pieces = json.loads((d / "pieces.json").read_text())
    worst = []; fails = 0; n = 0
    for room, plist in sorted(pieces.items()):
        sp = d / f"{room}_t030.png"; bp = d / f"{room}_band.png"
        if not sp.exists() or not bp.exists():
            continue
        S = np.array(Image.open(sp).convert("RGB")); B = np.array(Image.open(bp).convert("RGB"))
        line = []
        for p in plist:
            x, y, w, h = p["rect"]
            x0, y0, x1, y1 = max(0, x), max(0, y), min(640, x + w), min(360, y + h)
            if x1 <= x0 or y1 <= y0:
                continue
            s = S[y0:y1, x0:x1]; b = B[y0:y1, x0:x1]
            m = np.abs(s.astype(int) - b.astype(int)).sum(axis=2) > 24
            if m.sum() < 6:
                continue
            ls = float(np.median(lum(s)[m])); lb = float(np.median(lum(b)[m]))
            step = abs(ls - lb); n += 1
            nm = p["name"].split("_")[0] + ("_" + p["name"].split("_")[1] if p["name"].startswith("Trainer") else "")
            ok = step >= mn
            fails += 0 if ok else 1
            line.append(f"{nm}:{step:.2f}{'' if ok else '!'}")
            worst.append((step, room, nm, round(ls, 2), round(lb, 2)))
        print(f"{room}: " + " ".join(line))
    worst.sort()
    print("lowest 8:", worst[:8])
    print(f"N9 contrast: {n - fails} of {n} pieces step >= {mn}; {'PASS' if fails == 0 else 'FAIL'}")
    return 0 if fails == 0 else 1

if __name__ == "__main__":
    sys.exit(main())
