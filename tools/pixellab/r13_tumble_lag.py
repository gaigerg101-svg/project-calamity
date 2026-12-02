#!/usr/bin/env python3
"""r13_tumble_lag: the two tumbles (hero fall_tumble, Desire tumble) as one drawing turned by RotSprite, with the loose outer part (his coat, her hair and
robe tails) one step behind the turn, so they trail instead of turning rigidly with the body. Run 13 lane B (critic: "rigid rotated tumbles").

    python -I tools/pixellab/r13_tumble_lag.py        then r13_clips.py fall_tumble and r13_desire.py, sockets, import

Outer = the pixels farther than a share of the drawing's reach from its centre (him 0.62 a whole step; her 0.75 half a step, or her head would come off). Drawing k = the outer part of the drawing turned (k-1) steps, under the
inner part turned k steps: the body leads, the cloth follows a step behind. Writes the takes the clip scripts read.
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from sword_layer import rotsprite  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
OUTER_SHARE = 0.62


def hard(a: np.ndarray) -> np.ndarray:
    a = a.copy()
    a[a[..., 3] < 128] = 0
    a[a[..., 3] >= 128, 3] = 255
    return a


def lagged(src: np.ndarray, n: int, step: float, share: float = OUTER_SHARE, lag: float = 1.0) -> list[np.ndarray]:
    src = hard(src)
    ys, xs = np.nonzero(src[..., 3] == 255)
    cx, cy = int(round(float(xs.mean()))), int(round(float(ys.mean())))
    yy, xx = np.mgrid[0:src.shape[0], 0:src.shape[1]]
    dist = np.hypot(xx - cx, yy - cy)
    reach = float(dist[src[..., 3] == 255].max())
    outer = src.copy()
    outer[dist <= share * reach] = 0
    inner = src.copy()
    inner[dist > share * reach] = 0
    def turn(im: np.ndarray, deg: float) -> np.ndarray:
        deg = deg % 360.0
        return hard(im if deg == 0.0 else rotsprite(im, deg, (cx, cy)))
    out = []
    for k in range(n):
        frame = turn(outer, (k - lag) * step)  # the loose part a fraction of a step behind
        body = turn(inner, k * step)
        m = body[..., 3] == 255
        frame[m] = body[m]
        out.append(frame)
    return out


def main() -> int:
    hero_key = np.array(Image.open(ROOT / "assets/wip/hero_pixellab/r13/keys/fall_tumble_costume.png").convert("RGBA"))
    out = ROOT / "assets/wip/hero_pixellab/takes/r13_tumble_rot/warm"
    out.mkdir(parents=True, exist_ok=True)
    for k, f in enumerate(lagged(hero_key, 8, 45.0)):
        Image.fromarray(f, "RGBA").save(out / f"f{k:02d}.png")
    her = np.array(Image.open(ROOT / "assets/wip/desire_r13/takes/tumble_a/raw/f01.png").convert("RGBA"))
    pad = np.zeros((112, 112, 4), np.uint8)
    pad[8:104, 8:104] = her
    out = ROOT / "assets/wip/desire_r13/takes/tumble_rot/raw"
    out.mkdir(parents=True, exist_ok=True)
    for k, f in enumerate(lagged(pad, 6, 60.0, 0.75, 0.5)):  # she is tall: only her hair and robe tips trail, half a step (her head stays on)
        Image.fromarray(f[8:104, 8:104].copy(), "RGBA").save(out / f"f{k:02d}.png")
    print("tumbles: hero 8, Desire 6 drawings, outer part one step behind")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
