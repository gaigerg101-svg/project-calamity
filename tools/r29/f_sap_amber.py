"""Run 29 lane F: the Sapheart's flesh dim amber at rest (a palette swap on the existing drawings, no redraw, no PixelLab).
The resting slit and the veins between the bark plates are dark red-brown (hue 0-15, sat >= 0.35) in idle_a/idle_b; this maps each to the
world's dim Ichor amber (hue ~26, lightness lifted a little, never past ichor_2 #e08a14) and writes sapheart29_idle_a/_b.png beside them.
The tell keeps its crimson (danger only on a tell). Alpha untouched (0/255).
  python tools/r29/f_sap_amber.py
"""
import colorsys
import os
import sys
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DIR = os.path.join(ROOT, "assets", "bosses", "forest")


def amber(rgb):
    h, l, s = colorsys.rgb_to_hls(*(c / 255.0 for c in rgb))
    hd = h * 360.0
    if not ((hd <= 16.0 or hd >= 350.0) and s >= 0.35 and 0.08 <= l <= 0.4):
        return None
    nl = min(0.34, l * 1.35)
    ns = min(0.82, s * 1.15)
    r, g, b = colorsys.hls_to_rgb(26.0 / 360.0, nl, ns)
    return (round(r * 255), round(g * 255), round(b * 255))


def main() -> int:
    for n in ("idle_a", "idle_b"):
        src = Image.open(os.path.join(DIR, "sapheart2_%s.png" % n)).convert("RGBA")
        px = src.load()
        changed = 0
        for y in range(src.height):
            for x in range(src.width):
                p = px[x, y]
                if p[3] == 0:
                    continue
                m = amber(p[:3])
                if m is not None:
                    px[x, y] = (m[0], m[1], m[2], 255)
                    changed += 1
        out = os.path.join(DIR, "sapheart29_%s.png" % n)
        src.save(out)
        print("R29F AMBER %s changed=%d -> %s" % (n, changed, os.path.relpath(out, ROOT)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
