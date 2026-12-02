"""Lane D measures for a sprite: pixel-step (r1, median run) and the gold reserve.

pixel-step: horizontal + vertical same-colour runs over opaque pixels (alpha > 0); r1 = share of runs 1 px long;
native pixel art here sits at r1 0.55-0.80, median 1 (HONEST_REVIEW 1.3). Pass: r1 >= 0.45 and median run == 1.
gold reserve: #ffc934 / #fff08a must not appear (exact), and no pixel may be 'bright gold' (hue 40-56 deg, sat > 0.55,
value > 0.85) either: Desire's brass is #9c6a42 / #b08d57, its veins #8a4410 / #e08a14.

usage: python tools/r29/d_measure.py <png> [<png> ...] [--cell=WxH]   (a strip is cut into cells first)
"""
from __future__ import annotations

import colorsys
import statistics
import sys

from PIL import Image

RESERVED = {(0xFF, 0xC9, 0x34), (0xFF, 0xF0, 0x8A)}


def runs(im: Image.Image) -> list[int]:
    px = im.load()
    w, h = im.size
    out: list[int] = []
    for y in range(h):
        n = 0
        last = None
        for x in range(w):
            p = px[x, y]
            key = p[:3] if p[3] > 0 else None
            if key is not None and key == last:
                n += 1
            else:
                if last is not None:
                    out.append(n)
                n = 1 if key is not None else 0
            last = key
        if last is not None:
            out.append(n)
    for x in range(w):
        n = 0
        last = None
        for y in range(h):
            p = px[x, y]
            key = p[:3] if p[3] > 0 else None
            if key is not None and key == last:
                n += 1
            else:
                if last is not None:
                    out.append(n)
                n = 1 if key is not None else 0
            last = key
        if last is not None:
            out.append(n)
    return out


def gold(im: Image.Image) -> tuple[int, int]:
    exact = 0
    bright = 0
    for p in im.get_flattened_data():
        if p[3] == 0:
            continue
        rgb = p[:3]
        if rgb in RESERVED:
            exact += 1
        hh, ss, vv = colorsys.rgb_to_hsv(rgb[0] / 255.0, rgb[1] / 255.0, rgb[2] / 255.0)
        if 40.0 <= hh * 360.0 <= 56.0 and ss > 0.55 and vv > 0.85:
            bright += 1
    return exact, bright


def measure(im: Image.Image) -> dict:
    im = im.convert("RGBA")
    r = runs(im)
    bbox = im.getbbox()
    alpha_ok = all(a in (0, 255) for a in im.getchannel("A").get_flattened_data())
    exact, bright = gold(im)
    r1 = sum(1 for v in r if v == 1) / max(1, len(r))
    med = statistics.median(r) if r else 0
    cols = len({p[:3] for p in im.get_flattened_data() if p[3] > 0})
    return {
        "bbox": bbox,
        "h": (bbox[3] - bbox[1]) if bbox else 0,
        "w": (bbox[2] - bbox[0]) if bbox else 0,
        "r1": round(r1, 3),
        "median": med,
        "colors": cols,
        "alpha01": alpha_ok,
        "gold_exact": exact,
        "gold_bright": bright,
        "pass": r1 >= 0.45 and med == 1 and exact == 0 and bright == 0 and alpha_ok,
    }


def main() -> int:
    cell = None
    paths = []
    for a in sys.argv[1:]:
        if a.startswith("--cell="):
            w, h = a.split("=", 1)[1].split("x")
            cell = (int(w), int(h))
        else:
            paths.append(a)
    bad = 0
    for p in paths:
        im = Image.open(p).convert("RGBA")
        parts = [im]
        if cell:
            parts = [im.crop((x, y, x + cell[0], y + cell[1]))
                     for y in range(0, im.size[1], cell[1]) for x in range(0, im.size[0], cell[0])]
        for i, part in enumerate(parts):
            if part.getbbox() is None:
                continue
            m = measure(part)
            tag = "PASS" if m["pass"] else "FAIL"
            bad += 0 if m["pass"] else 1
            print(f"{tag} {p}#{i} size {m['w']}x{m['h']} r1 {m['r1']} median {m['median']} colors {m['colors']} "
                  f"alpha01 {m['alpha01']} gold_exact {m['gold_exact']} gold_bright {m['gold_bright']}")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
