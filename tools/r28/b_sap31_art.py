"""Run 31 B: the rebuilt Sapheart's poses from ONE PixelLab drawing (art/wip/r31b/body_c3.png, create_image_pro, logged in
docs/pixellab_log_r31.md). Few poses, many patterns: the poses differ only in its veins (an offline recolour of our own drawing):
  idle_a  the veins dim amber (rest)            idle_b  one step brighter (the pulse)
  tell    the veins crimson (the danger)        dash    = tell (the charge)
  dead    the veins gone out (grey-brown)
Writes assets/bosses/forest/sapheart31_<pose>.png (160 x 168, alpha 0/255).
  python tools/r28/b_sap31_art.py
"""
import colorsys
import os
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, "art", "wip", "r31b", "body_c3.png")
OUT = os.path.join(ROOT, "assets", "bosses", "forest")
CRIMSON = ["5a1e2e", "7a1e3a", "c02a5a", "e0507a", "ff4f88"]


def hexrgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def glow(p, min_v=0.45):
    h, s, v = colorsys.rgb_to_hsv(*[x / 255.0 for x in p[:3]])
    return 0.04 < h < 0.13 and s > 0.7 and v >= min_v, (h, s, v)


def recolour(im, fn, min_v=0.45):
    out = im.copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            p = px[x, y]
            if p[3] == 0:
                continue
            g, hsv = glow(p, min_v)
            if g:
                px[x, y] = fn(hsv) + (255,)
    return out


def scaled(k):
    def f(hsv):
        h, s, v = hsv
        r, g, b = colorsys.hsv_to_rgb(h, s, v * k)
        return (round(r * 255), round(g * 255), round(b * 255))
    return f


def crimson(hsv):
    v = hsv[2]
    i = min(len(CRIMSON) - 1, max(0, int((v - 0.45) / 0.55 * len(CRIMSON))))
    return hexrgb(CRIMSON[i])


def dead(hsv):
    h, s, v = hsv
    r, g, b = colorsys.hsv_to_rgb(h, s * 0.3, v * 0.32)
    return (round(r * 255), round(g * 255), round(b * 255))


def main():
    im = Image.open(SRC).convert("RGBA")
    a = im.split()[3].point(lambda x: 255 if x >= 128 else 0)
    im.putalpha(a)
    poses = {"idle_a": recolour(im, scaled(0.72)), "idle_b": recolour(im, scaled(0.84)), "tell": recolour(im, crimson),
             "dash": recolour(im, crimson), "dead": recolour(im, dead, 0.3)}  # the dead heart: every ember out
    for n, p in poses.items():
        p.save(os.path.join(OUT, "sapheart31_%s.png" % n))
        print("wrote sapheart31_%s.png" % n)


if __name__ == "__main__":
    main()
