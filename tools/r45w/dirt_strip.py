#!/usr/bin/env python3
"""Run 45 W: the arena lock's DIRT effect, from the pixelfx skill's own `explosions/dirt-explosion` (node tools/pixelfx/tools/render.mjs explosions/dirt-explosion --sheet).
The pixelfx sheet has soft translucent smoke (zero-mixel forbids alpha between 0 and 255), so: frames FROM..TO are cropped to the effect's footprint, every pixel's alpha goes through a 4x4 Bayer
ordered dither (alpha 0 / 255 only), and every colour is mapped by brightness onto the soil ramp (brown dirt, never gold, never crimson). Output: art/fx/r45w/dirt_lock.png (one row of frames)
and art/fx/r45w/dirt_lock.json {cell: [w, h], frames, fps, pivot: [x, y] (the ground line under the middle of the burst, in cell px)}.
  python tools/r45w/dirt_strip.py [--from=4] [--to=40] [--step=1]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "tools" / "pixelfx" / "records" / "explosions" / "dirt-explosion"
OUT = ROOT / "art" / "fx" / "r45w"
SOIL = np.array([[int(h[i:i + 2], 16) for i in (1, 3, 5)] for h in ("#2e1c17", "#4a2e22", "#6b4230", "#8f6a46", "#b8905f", "#d9bb8a")], dtype=np.uint8)
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], dtype=np.float32) / 16.0 + 1.0 / 32.0


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    f0, f1, step = int(args.get("from", 4)), int(args.get("to", 40)), int(args.get("step", 1))
    fade_n, ceil_px = int(args.get("fade", 1)), int(args.get("ceil", 0))
    meta = json.loads((SRC / "dirt-explosion.json").read_text(encoding="utf-8"))
    sheet = np.array(Image.open(SRC / "dirt-explosion.png").convert("RGBA"))
    fw, fh = meta["meta"]["pixelfx"]["frameSize"]
    cols = meta["meta"]["pixelfx"]["columns"]
    px, py = meta["meta"]["pixelfx"]["pivot"]
    idx = list(range(f0, f1 + 1, step))
    frames = []
    for i in idx:
        cx, cy = (i % cols) * fw, (i // cols) * fh
        frames.append(sheet[cy:cy + fh, cx:cx + fw])
    # the footprint over every kept frame (alpha above a visible threshold), plus 2 px
    union = np.zeros((fh, fw), dtype=bool)
    for f in frames:
        union |= f[..., 3] > 24
    ys, xs = np.where(union)
    x0, x1, y0, y1 = int(max(0, xs.min() - 2)), int(min(fw, xs.max() + 3)), int(max(0, ys.min() - 2)), int(min(fh, ys.max() + 3))
    w, h = x1 - x0, y1 - y0
    out = np.zeros((h, w * len(frames), 4), dtype=np.uint8)
    yy, xx = np.mgrid[0:h, 0:w]
    thr = BAYER[yy % 4, xx % 4]
    for n, f in enumerate(frames):
        c = f[y0:y1, x0:x1]
        a = c[..., 3].astype(np.float32) / 255.0
        a = a * np.clip((float(len(frames) - n) / max(1.0, float(fade_n))), 0.0, 1.0)  # the last `fade_n` frames fade out in the dither (the code-made low dust takes over)
        if ceil_px > 0:  # nothing climbs past `ceil_px` above the ground line: it billows LOW (a fade band of 14 px over the ceiling)
            above = (py - y0) - np.arange(h, dtype=np.float32)[:, None] - float(ceil_px)
            a = a * np.clip(1.0 - above / 14.0, 0.0, 1.0)
        on = a > thr
        lum = (0.299 * c[..., 0] + 0.587 * c[..., 1] + 0.114 * c[..., 2]) / 255.0
        k = np.clip((lum * len(SOIL)).astype(np.int32), 0, len(SOIL) - 1)
        rgb = SOIL[k]
        # the pixelfx shockwave ring on the ground is a thin dotted ellipse: after the dither it is a row of lone bright dots (the walk's dotted-line check, and GG, dislike dotted lines): drop lone light pixels near the ground line
        nb = sum(np.roll(np.roll(on, dy, 0), dx, 1).astype(np.int32) for dy in (-1, 0, 1) for dx in (-1, 0, 1) if (dy, dx) != (0, 0))
        band = np.abs(np.arange(h)[:, None] - (py - y0)) <= 24
        on = on & ~(band & (((k >= 3) & (nb <= 2)) | ((k >= 4) & (nb <= 4))))
        wide = np.abs(np.arange(w)[None, :] - (px - x0)) > 28  # and every light pixel low and far from the middle is ring, not dirt (the lumps at the sides are darker)
        low = np.arange(h)[:, None] > (py - y0) - 6
        on = on & ~(band & wide & low & ((k >= 3) | (nb <= 3)))
        lights = on & band & (k >= 4)  # the ring is ONE wide chain of light pixels: a connected piece (dilated 2) wider than 70 px is the ring, never dirt
        lab, nlab = ndimage.label(ndimage.binary_dilation(lights, iterations=2))
        for lbl, sl in enumerate(ndimage.find_objects(lab), start=1):
            if sl is not None and (sl[1].stop - sl[1].start) > 70:
                on = on & ~(lights & (lab == lbl))
        cell = np.zeros((h, w, 4), dtype=np.uint8)
        cell[..., :3] = rgb
        cell[..., 3] = np.where(on, 255, 0)
        cell[..., :3] = np.where(on[..., None], cell[..., :3], 0)
        out[:, n * w:(n + 1) * w] = cell
    OUT.mkdir(parents=True, exist_ok=True)
    Image.fromarray(out, "RGBA").save(OUT / "dirt_lock.png")
    info = {"_about": "Run 45 W: dirt_strip.py from pixelfx explosions/dirt-explosion frames %d-%d, ordered-dither alpha, soil ramp" % (f0, f1), "cell": [w, h], "frames": len(frames), "fps": 30 // step, "pivot": [px - x0, py - y0]}
    (OUT / "dirt_lock.json").write_text(json.dumps(info, indent=1) + "\n", encoding="utf-8")
    # a 3x contact sheet (every 4th frame) to look at
    sel = list(range(0, len(frames), 4))
    cs = Image.new("RGBA", (len(sel) * w * 3, h * 3), (24, 38, 52, 255))
    strip = Image.fromarray(out, "RGBA")
    for j, n in enumerate(sel):
        cs.alpha_composite(strip.crop((n * w, 0, (n + 1) * w, h)).resize((w * 3, h * 3), Image.NEAREST), (j * w * 3, 0))
    (ROOT / "proofs" / "r45" / "w").mkdir(parents=True, exist_ok=True)
    cs.save(ROOT / "proofs" / "r45" / "w" / "dirt_lock_contact.png")
    print(json.dumps(info))
    return 0


if __name__ == "__main__":
    sys.exit(main())
