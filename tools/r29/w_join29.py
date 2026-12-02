"""Run 29 W: the climb out's own art (rooms/forest/join_hall.json), from Run 28's painted threshold, with the B1 sequence critic's join
faults fixed (proofs/r29/lead/seq_b1/critic.json, join_s0 2.5 / join_s1 3):
  - the dusk band's (join_vb) dithered sawtooth left edge ("a torn white dither strip down a tree", "a row of black diamond dots"):
    the checker fringe removed (a pixel stays only with >= 5 opaque neighbours of 8) and the band's last 56 px fade, pixel-solid, into
    the Forest's dark (#0c1823), so its edge melts into the trunks instead of tearing;
  - the floor seam where the Forest's loam meets the road's earth: the Forest's last 96 px of floor (s3) run over the road's start,
    their right edge ragged per column (roots and tufts), never a square edge;
  - (in the layout, not here) no join_fg slabs over the hero; the camera kept below the empty top rows of the strips.
Writes art/arenas/forest/join29_vb.png (+ _emit) and art/arenas/forest/join29_road.png (+ _emit).
  python tools/r29/w_join29.py
"""
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
A = ROOT / "art" / "arenas" / "forest"
DARK = np.array((14, 26, 32), dtype=np.float32)  # take 3: the edge is the last trees' dark silhouette (take 2's fade to the fog teal read as "a see-through dotted trunk")
FADE_PX = 44
OVER_PX = 96
TUFT_PX = 300  ## take 3: loam tufts thin out over the road this far (the critic: "the dark floor stopping abruptly at the flat purple road")


def dedither(a: np.ndarray, cols: int) -> np.ndarray:
    al = a[..., 3] > 0
    n = np.zeros(al.shape, dtype=np.int32)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            if dx == 0 and dy == 0:
                continue
            n += np.roll(np.roll(al, dy, axis=0), dx, axis=1)
    kill = (n < 5) & al
    kill[:, cols:] = False
    a[kill, 3] = 0
    return a


def edge_fade(a: np.ndarray) -> np.ndarray:
    h, w = a.shape[:2]
    first = np.argmax(a[..., 3] > 0, axis=1)  # each row's first opaque column (the edge)
    xs = np.arange(w)[None, :]
    d = np.clip((xs - first[:, None]) / float(FADE_PX), 0.0, 1.0)  # 0 at the edge -> 1 FADE_PX in
    k = (1.0 - d) ** 1.5
    rgb = a[..., :3].astype(np.float32)
    rgb = rgb * (1.0 - k[..., None]) + DARK * k[..., None]
    a[..., :3] = np.clip(np.round(rgb), 0, 255).astype(np.uint8)
    return a


def band() -> None:
    for name in ("join_vb", "join_vb_emit"):
        src = A / f"{name}.png"
        a = np.array(Image.open(src).convert("RGBA"))
        a = dedither(a, 64)
        if name == "join_vb":
            a = edge_fade(a)
        else:
            first = np.argmax(np.array(Image.open(A / "join_vb.png").convert("RGBA"))[..., 3] > 0, axis=1)
            a[np.arange(a.shape[1])[None, :] < (first[:, None] + FADE_PX), 3] = 0  # no vein glow inside the faded edge
        im = Image.fromarray(a)
        if name == "join_vb":  # take 4 (the critic: "a hard sawtooth seam top to bottom where two paintings meet", "the same boulder
            # wedged into two trees"): one of l3's own trunks (its mossy bole, full height) stands over the band's left edge and its
            # wedged boulder, so the edge is a tree's own silhouette
            t = np.array(Image.open(A / "l3.png").convert("RGBA").crop((1536, 0, 1640, 720)))
            lum = 0.299 * t[..., 0] + 0.587 * t[..., 1] + 0.114 * t[..., 2]
            t[lum > 58, 3] = 0  # the trunk's own bark and moss only (the crop's fog would show its straight crop edges)
            rr = np.random.default_rng(7)
            for y in range(t.shape[0]):  # no straight side: each row eaten 0-5 px at both ends of its run
                xs = np.nonzero(t[y, :, 3])[0]
                if xs.size:
                    t[y, xs.min():xs.min() + int(rr.integers(0, 6)), 3] = 0
                    t[y, xs.max() - int(rr.integers(0, 6)) + 1:xs.max() + 1, 3] = 0
            im.alpha_composite(Image.fromarray(t), (-14, 0))
        im.save(A / (name.replace("join_vb", "join29_vb") + ".png"))


def road() -> None:
    v0 = np.array(Image.open(A / "v0_play.png").convert("RGBA"))
    s3 = np.array(Image.open(A / "s3_play.png").convert("RGBA"))
    rng = np.random.default_rng(29)
    top = 640  # art rows: the floor line is world y 320 = row 680; the loam's tufts start a little above it
    over = s3[top:, 640 - OVER_PX:640].copy()
    walk = np.clip(np.cumsum(rng.integers(-4, 5, size=over.shape[0])), -20, 20)
    reach = OVER_PX - 24 + walk  # a ragged right edge, row by row (roots and tufts), never a straight one
    for r in range(over.shape[0]):
        over[r, int(reach[r]):, 3] = 0
    # the loam over the road's first OVER_PX columns (its own alpha: the earth shows where the loam has none)
    seg = v0[top:, :OVER_PX]
    m = over[..., 3] > 0
    seg[m] = over[m]
    v0[top:, :OVER_PX] = seg
    # the road's earth below the walk line darkened toward the Forest's loam near the forest, its own colour by TUFT_PX
    fr = 680
    earth = v0[fr + 2:, :TUFT_PX, :3].astype(np.float32)
    k = (1.0 - np.arange(TUFT_PX, dtype=np.float32) / TUFT_PX) ** 1.2 * 0.6
    loam = np.array((10, 20, 26), dtype=np.float32)
    v0[fr + 2:, :TUFT_PX, :3] = np.clip(np.round(earth * (1 - k[None, :, None]) + loam * k[None, :, None]), 0, 255).astype(np.uint8)
    # loam tufts: short ragged runs of the Forest's floor top rows, fewer and shorter with distance
    src = s3[fr - 14:fr + 6, 0:640]
    x = OVER_PX - 24
    while x < TUFT_PX:
        gap = int(rng.integers(6, 10 + x // 12))
        x += gap
        run = int(rng.integers(6, max(8, 30 - x // 14)))
        sx = int(rng.integers(0, 640 - run))
        piece = src[:, sx:sx + run].copy()
        cut = rng.integers(0, 6, size=run)
        for c in range(run):
            piece[: int(cut[c]) + 6, c, 3] = 0  # ragged tops
        dst = v0[fr - 14:fr + 6, x:x + run]
        mm = piece[:, :dst.shape[1], 3] > 0
        dst[mm] = piece[:, :dst.shape[1]][mm]
        x += run
    Image.fromarray(v0).save(A / "join29_road.png")
    em = np.array(Image.open(A / "v0_play_emit.png").convert("RGBA"))
    em[top:, :OVER_PX][m] = 0
    Image.fromarray(em).save(A / "join29_road_emit.png")


if __name__ == "__main__":
    band()
    road()
    print("W JOIN29", A / "join29_vb.png", A / "join29_road.png")
