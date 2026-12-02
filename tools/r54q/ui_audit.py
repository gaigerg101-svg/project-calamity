#!/usr/bin/env python3
"""Run 54 lane Q: the UI audit's numbers from the probe's stills (tools/r54q/ui_probe.tscn writes <dir>/<screen>_<off|on>.png).
The UI is drawn in code (UiStyle: m5x7 at its native 16, 7 px capitals), so the text is found by its colours: for every UiStyle text colour in a still,
its pixels' background = the most common colour within 2 px that is not near a text colour (the ink shadow counts as background: it is what the eye reads the letter against); colours matched within 30 (the grade shifts them); the WCAG ratio text : background.
  python tools/r54q/ui_audit.py <dir> [--pass=off]      prints one line per screen + colour (>= 40 px of it): "<screen> <colour name> px=<n> bg=<hex> ratio=<r>"
"""
import sys
from collections import Counter
from pathlib import Path
from PIL import Image

TEXT = {"CREAM": "f8f2e0", "SOFT": "b5b4d0", "DIM": "766c98", "GOLD": "ffc934", "GOLD_HI": "fff08a", "GOLD_MID": "e08a14",
        "WARN": "e0314a", "GOOD": "86e03a", "CLOTH": "4a4166"}
INK = (0x0b, 0x09, 0x12)


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def lum(c):
    def f(v):
        v = v / 255.0
        return v / 12.92 if v <= 0.03928 else ((v + 0.055) / 1.055) ** 2.4
    return 0.2126 * f(c[0]) + 0.7152 * f(c[1]) + 0.0722 * f(c[2])


def ratio(a, b):
    la, lb = lum(a), lum(b)
    return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)


def near(a, b, tol=30):
    return abs(a[0] - b[0]) + abs(a[1] - b[1]) + abs(a[2] - b[2]) <= tol


def audit(png):
    im = Image.open(png).convert("RGB")
    w, h = im.size
    px = im.load()
    cols = {n: rgb(v) for n, v in TEXT.items()}
    textset = set(cols.values()) | {INK}
    out = []
    for name, c in cols.items():
        pts = [(x, y) for y in range(h) for x in range(w) if near(px[x, y], c)]
        if len(pts) < 40:
            continue
        c = Counter(px[x, y] for (x, y) in pts).most_common(1)[0][0]  # the colour as drawn (the screen's grade shifts it)
        bg = Counter()
        for (x, y) in pts[::3]:
            for dy in (-2, -1, 0, 1, 2):
                for dx in (-2, -1, 0, 1, 2):
                    xx, yy = x + dx, y + dy
                    if 0 <= xx < w and 0 <= yy < h:
                        q = px[xx, yy]
                        if not any(near(q, t, 40) for t in cols.values()):
                            bg[q] += 1
        if not bg:
            continue
        b = bg.most_common(1)[0][0]
        out.append((name, len(pts), "%02x%02x%02x" % b, ratio(c, b)))
    return out


def main():
    d = Path(sys.argv[1])
    p = "off"
    for a in sys.argv[2:]:
        if a.startswith("--pass="):
            p = a.split("=", 1)[1]
    for png in sorted(d.glob("*_%s.png" % p)):
        for name, n, bg, r in audit(png):
            flag = " LOW" if r < 4.5 else ""
            print("%s %s px=%d bg=%s ratio=%.1f%s" % (png.stem, name, n, bg, r, flag))


if __name__ == "__main__":
    main()
