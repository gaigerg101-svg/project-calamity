"""Run 63 W (W1, WORLD > R63 YARD): the yard's first-pass kit and backdrops, every file a recolour of our own kept art (no generation, no
mock-up). Lane A paints over any of these files BY NAME (docs/goal63/W1_YARD_TABLE.md). Re-run: python tools/r63w/yard_kit.py

Method: a luminance-quantile map. The source's opaque pixels are ranked by luminance; each pixel takes the target ramp's colour at its rank's
quantile, so the result uses ONLY the ramp's colours (palette biomes or a kept picture's own colours) and alpha stays 0 / 255.
Backdrops:
  B2 DUSK (rooms 4-6): far = art/arenas/training31/far.png (the old yard's far: the carved face and hand, unseen on today's route) on the cool
     belltower ramp (blue hour: the sky goes slate blue, the warm sunset gone); mid = art/arenas/training56/mid.png (the far bank's firs, unseen) on
     the same ramp's dark half.
  B3 NIGHTFALL (rooms 7-9): far = art/arenas/evening/sky.png (indigo night, stars, the mountain; the evening scene is skipped with NO DIALOGUE ON),
     mid = art/arenas/evening/mid.png (the valley's houses, lit windows): copied as they are.
Kit (assets/world/yard63/): pave / face per kit, the JUMP room's pale terrace face, the DROP room's pale timber planks and stone posts.
"""
from __future__ import annotations

import json
import os
import sys

from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
KIT = os.path.join(ROOT, "assets", "world", "tutorial58")
OUT_KIT = os.path.join(ROOT, "assets", "world", "yard63")
OUT_BG = os.path.join(ROOT, "art", "arenas", "yard63")


def hx(s: str) -> tuple[int, int, int]:
    s = s.lstrip("#")
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16))


def lum(c: tuple[int, int, int]) -> float:
    return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]


def palette() -> dict:
    return json.load(open(os.path.join(ROOT, "art", "palette.json"), encoding="utf-8"))


def own_colours(path: str) -> list[tuple[int, int, int]]:
    """A kept picture's own opaque colours, dark -> light (a ramp that matches it exactly)."""
    im = Image.open(path).convert("RGBA")
    cols = {p[:3] for p in im.getdata() if p[3] == 255}
    return sorted(cols, key=lum)


def ramp_map(src: Image.Image, ramp: list[tuple[int, int, int]], lo: float = 0.0, hi: float = 1.0) -> Image.Image:
    """Each opaque pixel -> ramp[quantile of its luminance among the picture's opaque pixels], the quantile squeezed into [lo, hi]."""
    im = src.convert("RGBA")
    px = list(im.getdata())
    ls = sorted(lum(p[:3]) for p in px if p[3] == 255)
    n = len(ls)
    if n == 0:
        return im
    import bisect
    out = []
    cache: dict[tuple[int, int, int], tuple[int, int, int]] = {}
    for p in px:
        if p[3] != 255:
            out.append((0, 0, 0, 0))
            continue
        c = p[:3]
        if c not in cache:
            q = bisect.bisect_left(ls, lum(c)) / max(1, n - 1)
            q = lo + (hi - lo) * min(1.0, max(0.0, q))
            cache[c] = ramp[min(len(ramp) - 1, int(round(q * (len(ramp) - 1))))]
        out.append(cache[c] + (255,))
    res = Image.new("RGBA", im.size)
    res.putdata(out)
    return res


def all_palette(pal: dict) -> list[tuple[int, int, int]]:
    cols = {hx(c["hex"]) for c in pal["master"]}
    for v in pal["biomes"].values():
        cols |= {hx(c) for c in v}
    for c in pal.get("extended", []):
        cols.add(hx(c["hex"] if isinstance(c, dict) else c))
    return sorted(cols)


def tint(src: Image.Image, target: tuple[int, int, int], f: float, cols: list[tuple[int, int, int]], lift: float = 0.0) -> Image.Image:
    """Each opaque pixel blended f toward `target` (and lifted toward white by `lift`), then snapped to the nearest palette colour."""
    im = src.convert("RGBA")
    out = []
    cache: dict[tuple[int, int, int], tuple[int, int, int]] = {}
    for p in im.getdata():
        if p[3] != 255:
            out.append((0, 0, 0, 0))
            continue
        c = p[:3]
        if c not in cache:
            b = [c[k] + (target[k] - c[k]) * f for k in range(3)]
            b = [v + (255 - v) * lift for v in b]
            cache[c] = min(cols, key=lambda q: (q[0] - b[0]) ** 2 * 0.3 + (q[1] - b[1]) ** 2 * 0.59 + (q[2] - b[2]) ** 2 * 0.11)
        out.append(cache[c] + (255,))
    res = Image.new("RGBA", im.size)
    res.putdata(out)
    return res


def save(im: Image.Image, path: str) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    im.save(path)
    print("wrote", os.path.relpath(path, ROOT).replace("\\", "/"), im.size)


def main() -> int:
    pal = palette()
    bio = {k: [hx(c) for c in v] for k, v in pal["biomes"].items()}
    blue = bio["belltower"][:11]  # navy -> slate -> the cool lilac grey (no warm sunset steps)
    moss = bio["hollow"][2:10]  # teal-green greys for the moss joints
    earth = bio["gate"][1:11]  # packed earth
    pale = own_colours(os.path.join(KIT, "r59", "wall59_a.png"))  # the yard's own pale ashlar
    flag = own_colours(os.path.join(KIT, "r59", "wall59_b.png"))
    oak = [hx(c) for c in ["#3b221f", "#6b4230", "#9c6a42", "#b08d57", "#b8a58a", "#d4b496", "#e6cdaa"]]

    # ---- backdrops
    # far_b2 / mid_b2 / far_b3 / mid_b3 are lane A's paintings since 03:05 (r63a 1350992a8: 1920 px wide, three views per band, the seam at x 960):
    # never written here again (the first-pass recolours this script made are in git history: r63w ac38aa6e8)
    _ = blue

    # ---- ground courses per kit
    cols = all_palette(pal)
    for n in range(6):
        src = Image.open(os.path.join(KIT, "pave_%d.png" % n))
        save(tint(src, hx("#3b666a"), 0.30, cols), os.path.join(OUT_KIT, "pave_moss_%d.png" % n))  # grey stone, moss in it
        save(tint(src, hx("#6b4230"), 0.35, cols), os.path.join(OUT_KIT, "pave_earth_%d.png" % n))  # packed earth
        save(tint(src, hx("#b8a58a"), 0.30, cols, 0.08), os.path.join(OUT_KIT, "pave_flag_%d.png" % n))  # pale warm flags
        save(ramp_map(src, pale, 0.40, 1.0), os.path.join(OUT_KIT, "pave_pale_%d.png" % n))
    for n in range(4):
        src = Image.open(os.path.join(KIT, "face_%d.png" % n))
        save(tint(src, hx("#3b666a"), 0.25, cols), os.path.join(OUT_KIT, "face_moss_%d.png" % n))
        save(tint(src, hx("#6b4230"), 0.30, cols), os.path.join(OUT_KIT, "face_earth_%d.png" % n))
        save(tint(src, hx("#b8a58a"), 0.25, cols, 0.05), os.path.join(OUT_KIT, "face_flag_%d.png" % n))
        save(ramp_map(src, pale, 0.35, 0.92), os.path.join(OUT_KIT, "face_pale_%d.png" % n))

    # ---- the DROP room's own set: pale oak walkways on pale stone posts (no dark beams, no dark slabs)
    for nm in ["plank59_l", "plank59_m", "plank59_r"]:
        save(ramp_map(Image.open(os.path.join(KIT, "r59", nm + ".png")), oak), os.path.join(OUT_KIT, nm.replace("59", "_oak") + ".png"))
    for nm in ["post59_shaft", "gal_shaft", "gal_foot"]:
        p = os.path.join(KIT, "r59", nm + ".png")
        if os.path.exists(p):
            save(ramp_map(Image.open(p), pale, 0.1, 0.95), os.path.join(OUT_KIT, nm.replace("59", "") + "_pale.png"))
    # (the trapdoors keep R59's drawings: their lit / done states are the lesson's signal)
    return 0


if __name__ == "__main__":
    sys.exit(main())
