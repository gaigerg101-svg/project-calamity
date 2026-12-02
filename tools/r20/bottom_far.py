#!/usr/bin/env python3
"""Run 20 lead (lane D): the Bottom's far layer, no longer code-drawn sine hills (GG: "flat backdrops"; the brief: "layered shore,
ribs and haze"). Text-only PixelLab pieces (no mock-up read): `pl20_coast` (a far coastline of cliffs and sea stacks over a still lake,
its reflection under it) tiled across the 1184 px frame with every other copy mirrored (the seams meet exactly), and `pl20_ribs_3`
(a colossal half-sunk ribcage in mist) twice on the far water, hazed by distance. Graded per variant like Run 19's layers
(dawn / storm / sun) and snapped to art/palette.json. Same frame and anchors as before (rows 477-573, layers.json unchanged).

    python tools/r20/bottom_far.py          writes art/arenas/bottom/<dawn|storm|sun>/10_far.png + proofs/r20/lead/bottom_far_*.png
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r18"))
sys.path.insert(0, str(ROOT / "tools" / "r19"))
import kit  # noqa: E402
import ending_world as ew  # noqa: E402

W, H, G = ew.W, ew.H, ew.G
SRC = ROOT / "art" / "kit" / "src"
TOP = G + 12 - 96  # the old ranges' top row (477): the coast's 96 rows end where they did


def _haze(im: Image.Image, k: float, to: tuple[int, int, int]) -> Image.Image:
    a = np.asarray(im.convert("RGBA")).astype(np.float32)
    a[..., :3] = a[..., :3] * (1 - k) + np.array(to, np.float32) * k
    return Image.fromarray(a.clip(0, 255).astype(np.uint8), "RGBA")


def _coast_tile() -> Image.Image:
    """The coast piece cut to its opaque columns (7..247), its lake rows (from the first full-width row) filled edge to edge with each
    row's own commonest colour where the generator left them clear, and the last lake row carried on down to the frame's floor."""
    a = np.asarray(Image.open(SRC / "pl20_coast.png").convert("RGBA")).copy()[:, 7:248]
    op = a[..., 3] >= 128
    lake0 = int(np.argmax(op.sum(1) == a.shape[1]))
    for y in range(lake0, a.shape[0]):
        row = a[y][op[y]]
        if len(row) == 0:
            a[y] = a[y - 1]
            op[y] = True
            continue
        vals, counts = np.unique(row[:, :3], axis=0, return_counts=True)
        fill = vals[int(np.argmax(counts))]
        a[y][~op[y], :3] = fill
        a[y][~op[y], 3] = 255
        op[y] = True
    ext = np.repeat(a[-1:], H - (TOP + a.shape[0]), axis=0)
    return Image.fromarray(np.concatenate([a, ext], 0), "RGBA")


def far() -> Image.Image:
    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    coast = _coast_tile()
    flipped = coast.transpose(Image.FLIP_LEFT_RIGHT)
    x, i = -40, 0
    while x < W:
        out.alpha_composite(coast if i % 2 == 0 else flipped, (x, TOP))
        x += coast.width
        i += 1
    haze_col = (118, 108, 152)  # lavender: the dawn mist on the water
    ribs = Image.open(SRC / "pl20_ribs_3.png").convert("RGBA")
    for rx, k, fl in ((250, 0.45, False), (820, 0.30, True)):
        p = ribs.transpose(Image.FLIP_LEFT_RIGHT) if fl else ribs
        out.alpha_composite(_haze(p, k, haze_col), (rx, TOP + 96 - p.height + 6))
    # alpha 0/255 only
    a = np.asarray(out).copy()
    a[..., 3] = np.where(a[..., 3] >= 128, 255, 0)
    return Image.fromarray(a, "RGBA")


def main() -> None:
    base = kit.snap(far(), gain=0.8)  # 10:50: a value step back (the spare's 2x close put the pale stacks against Desire's pale body)
    out_dir = ROOT / "proofs" / "r20" / "lead"
    out_dir.mkdir(parents=True, exist_ok=True)
    for v in ("dawn", "storm", "sun"):
        cv = kit.Canvas(W, H)
        cv.im = base.copy()
        cv.px = cv.im.load()
        g = ew._grade(cv, v)
        p = ROOT / "art" / "arenas" / "bottom" / v / "10_far.png"
        g.im.save(p)
        kit.record(p, "tools/r20/bottom_far.py", ["pl20_coast", "pl20_ribs_3"])
        bb = g.im.getbbox()
        crop = g.im.crop(bb)
        crop.resize((crop.width * 2, crop.height * 2), Image.NEAREST).save(out_dir / f"bottom_far_{v}_2x.png")
        print(v, p.relative_to(ROOT), bb)
        # the sky ended 300 rows down: below it a black band showed between the peaks (the old ranges hid it). Carry its last row on down.
        sp = ROOT / "art" / "arenas" / "bottom" / v / "00_sky.png"
        sky = Image.open(sp).convert("RGBA")
        if sky.height == 300:
            a = np.asarray(sky)
            sky2 = Image.fromarray(np.concatenate([a, np.repeat(a[-1:], 90, axis=0)], 0), "RGBA")
            sky2.save(sp)
            kit.record(sp, "tools/r19/ending_world.py + tools/r20/bottom_far.py (last row carried 90 rows down)", ["code: the shared sky"])


if __name__ == "__main__":
    main()
