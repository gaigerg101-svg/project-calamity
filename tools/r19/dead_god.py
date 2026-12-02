#!/usr/bin/env python3
"""Run 19 lane C: the dead god, redrawn (GG on Run 18's: "it looks awful, so ugly"). Called by tools/r18/sky.py for the shared far
sky (art/arenas/shared/s1..s3/far.png). No mock-up is read: the pieces are PixelLab TEXT-ONLY generations (docs/pixellab_log_r19.md):
  pl19_god_ribs_0   the ribcage with its spine along the top (the far depth, east of the skull)
  pl19_god_skull_3  the skull with its ram horns, bowed (the nearer depth, its jaw sunk in the cloud)
  (the arm, pl19_god_arm_*, was cut: a third shape made it busy and pulled it toward the fighters' size)
How it is made to read as majestic and sad, not a doodle (docs/goal19/ITER_C.md):
  * far through haze: every pixel is the sky BEHIND it (sampled from the canvas) moved toward a bone ramp by a small HAZE share, so
    the god is a step or two off the sky, never black, never a bright rim; the farthest depth gets the least share;
  * form, not outline: the piece's own light (lit from the left, the dawn's side) is kept as value inside the shape;
  * sunk: each piece is cut at a waterline and set so the sea of cloud (drawn after it) swallows the cut;
  * no glow: no eye light at all (the brief allows one very dim socket; none is cleaner);
  * smaller than Run 18's (about 120 px tall above the sea, was about 250), and lower in contrast than any fighter.
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "r18"))
import kit  # noqa: E402

# name, x offset from the god's x, waterline (piece rows kept), haze share per state (s1 night, s2 moon, s3 dawn), sunk px under the horizon
PIECES = [
    ("pl19_god_ribs_0", -230, 96, {1: 0.55, 2: 0.58, 3: 0.36}, 18),
    ("pl19_god_skull_3", -330, 96, {1: 0.70, 2: 0.72, 3: 0.40}, 22),
]
SHADOW = 0.62  # the bone ramp around the sky value behind: its darkest = sky x SHADOW ...
LIGHT = 1.38   # ... its lightest = sky x LIGHT (+ a little bone white)
BONE = (0.86, 0.82, 0.80)


def _lum(p: tuple) -> float:
    return (0.299 * p[0] + 0.587 * p[1] + 0.114 * p[2]) / 255.0


def paint(cv: "kit.Canvas", state: int, gx: int, horizon: int) -> list[str]:
    """Paints the god onto `cv` (already holding the sky and the far clouds) and returns the pieces used (for provenance)."""
    used = []
    # the sky behind, smoothed (a 13 px box): the god takes the sky's value, not its dither pattern (a per-pixel sample speckled it)
    import numpy as np
    import cv2
    arr = np.asarray(cv.im).astype(np.float32)
    smooth = cv2.blur(arr[..., :3], (13, 13))
    for name, dx, water, haze, sunk in PIECES:
        src = kit.load_piece(name).crop((0, 0, 128, water))
        bb = src.getbbox()
        if bb is None:
            continue
        lums = [_lum(p) for p in src.getdata() if p[3]]
        lo, hi = min(lums), max(lums)
        k = haze.get(state, 0.25)
        x0 = gx + dx - 64
        y0 = horizon + sunk - water
        out = Image.new("RGBA", src.size, (0, 0, 0, 0))
        sp = src.load()
        op = out.load()
        for y in range(src.height):
            for x in range(src.width):
                p = sp[x, y]
                if not p[3]:
                    continue
                bx, by = x0 + x, y0 + y
                if not (0 <= bx < cv.w and 0 <= by < cv.h):
                    continue
                bg = smooth[by, bx]
                t = (_lum(p) - lo) / max(1e-6, hi - lo)  # the piece's own light, 0 shadow .. 1 lit
                # Run 19 C (the B1 critic: "outline strokes printed inside the sun"): a SILHOUETTE with mass: the sky behind it a step darker
                # and cooler (a far thing against the dawn), its own light only a whisper inside the shape (+-6%), no outline
                f = 0.8 + 0.12 * min(1.0, max(0.0, t * 1.3))
                col = []
                for ch, cool in ((0, 0.94), (1, 0.97), (2, 1.06)):
                    sky = bg[ch] / 255.0
                    col.append(min(1.0, sky * f * cool))
                op[x, y] = (int(min(255, col[0] * 255)), int(min(255, col[1] * 255)), int(min(255, col[2] * 255)), 255)
        snapped = kit.snap(out, only=kit.CLOUD_FAMILIES)
        cv.paste(snapped, x0, y0)
        used.append(name)
    # scale: a loose flock of far birds over the ribs (3 px "v"s, a step darker than the sky behind them)
    for bx, by, wing in ((gx - 200, horizon - 92, 0), (gx - 188, horizon - 98, 1), (gx - 179, horizon - 89, 0), (gx - 167, horizon - 95, 1),
                         (gx - 210, horizon - 84, 1)):
        bg = smooth[by, bx]
        col = (int(bg[0] * 0.6), int(bg[1] * 0.6), int(bg[2] * 0.66), 255)
        pts = [(0, 0), (1, 1), (2, 0)] if wing == 0 else [(0, 1), (1, 0), (2, 1)]
        bird = Image.new("RGBA", (3, 2), (0, 0, 0, 0))
        for px_, py_ in pts:
            bird.putpixel((px_, py_), col)
        cv.paste(kit.snap(bird, only=kit.CLOUD_FAMILIES), bx, by)
    used.append("code: five far birds (scale)")
    return used
