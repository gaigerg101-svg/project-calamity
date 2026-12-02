"""Run 30 F item 4 (GG note 19: "the ground after the Forest is ugly: weird fences and a flat brown layer"): the climb out's road
(art/arenas/forest/join29_road.png) repainted from our own pixels: the fence taken out; the flat brown band replaced by the Forest's own ground
band (screens 0-1 of the graded play strips: loam, roots, the grass line) carried on across the road, its grass thinning and its colour
warming toward the dusk with distance (two flat steps of the dusk earth, no gradient); the two lamp posts put back on top, seated.
Writes art/arenas/forest/join29_road_r30.png (ForestChunk picks it with F2 WORLD > R30 FOREST CLEAN).
  python tools/r30/f_join_ground.py
"""
from __future__ import annotations

from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
A = ROOT / "art" / "arenas" / "forest"
FR = 680
LAMPS = [(382, 416), (902, 936)]  ## the posts and their lanterns only (the fence ran through them)
DUSK = np.array((58.0, 42.0, 40.0))


def main() -> None:
    road = np.array(Image.open(A / "join29_road.png").convert("RGBA"))
    W = road.shape[1]
    lamps = road.copy()
    keep = np.zeros(W, dtype=bool)
    for a, b in LAMPS:
        keep[a:b] = True
    lamps[:, ~keep, 3] = 0
    for a, b in LAMPS:  # below the lantern only the post itself (the fence's rails crossed the lantern's columns)
        lamps[650:, a + 16:b, 3] = 0
    lamps[FR:, :, 3] = 0  # the posts only (their old pads on the brown band go with it)
    x_start = 0  # the whole band (Run 29's own forest ground ended at x 236 with a seam)
    src = np.zeros((720, 1280, 4), dtype=np.uint8)
    for i, ox in ((0, 0), (1, 640)):
        src[:, ox:ox + 640] = np.array(Image.open(A / f"s{i}_play_r30.png").convert("RGBA"))
    out = road.copy()
    out[560:FR, x_start:, 3] = 0  # the fence (and anything else standing on the band)
    band = src[FR - 24:, x_start:W].astype(np.float32)
    seg = out[FR - 24:, x_start:].astype(np.float32)
    on = band[..., 3] > 0
    xs = np.arange(W - x_start, dtype=np.float32)[None, :]
    k = np.where(xs < (W - x_start) * 0.35, 0.22, 0.4)  # two flat steps toward the dusk earth
    rows = np.arange(band.shape[0])[:, None]
    grass = rows < 24
    thin = np.zeros_like(grass)  # (a thinned grass line read as a hatch pattern: the grass stays whole, only its colour warms)
    col = band[..., :3] * (1.0 - k[..., None]) + DUSK * k[..., None]
    seg[on & ~thin, :3] = col[on & ~thin]
    seg[on & ~thin, 3] = 255
    seg[grass & ~(on & ~thin), 3] = 0
    out[FR - 24:, x_start:] = np.clip(np.round(seg), 0, 255).astype(np.uint8)
    o = Image.fromarray(out, "RGBA")
    o.alpha_composite(Image.fromarray(lamps, "RGBA"))
    a = np.array(o)
    for a0, b0 in LAMPS:  # the posts' feet: a 2-row contact shadow on the new ground
        a[FR:FR + 2, a0 + 2:b0 - 6, :3] = (a[FR:FR + 2, a0 + 2:b0 - 6, :3].astype(np.float32) * 0.55).astype(np.uint8)
    Image.fromarray(a, "RGBA").save(A / "join29_road_r30.png")
    print("F JOIN GROUND ok")


if __name__ == "__main__":
    main()
