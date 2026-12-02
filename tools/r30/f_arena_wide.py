"""Run 30 F item 3 (GG note 24: "no single-screen arenas"): the Sapheart's arena widened to 2 x 1.5 screens, cut from the Forest's own
(graded, Run 30) painting the way Run 29 cut its one-screen arena (tools/r29/w_arena29.py): no generation (PixelLab spent on nothing yet).
World: x -320..960, y -180..360 (the one-screen arena's 0..640 x 0..360 is the middle, so the Sapheart's own numbers keep their meaning).
  back  p0 (mirrored to fill the width) + gwf + l3 at their scroll for a camera centred at R29's place: the Greatwood behind the middle
  mid   l5 (the near trunks)
  play  the floor band (the Forest's s5/s6 loam and roots) across 1280, the root ledges (Run 29's PixelLab root ledges, style = the Forest)
        at PLATFORMS, each grown from a trunk drawn under it (a snapped trunk cut from the painted mid trunk, as the Forest's snags)
  fg    the canopy edge (Run 28's arena_fg top rows) across the top
All world-fixed (the camera moves over them; whole pixels). Writes art/arenas/forest/sapheart_wide/arena_{back,mid,play,fg}.png.
  python tools/r30/f_arena_wide.py
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r28"))
sys.path.insert(0, str(ROOT / "tools" / "r30"))
import w_forest as F  # noqa: E402
import f_grade as G  # noqa: E402

SRC = ROOT / "art" / "arenas" / "forest"
OUT = SRC / "sapheart_wide"
X0, Y0 = -320, -180
W, H = 1280, 540
LEFT = 3440.0  ## Run 29's camera place (its arena = the Forest's view at this left)
FLOOR = 320
LEDGE_TOP = 22
## (x, top y, width): one-way root ledges (the room reads these too: rooms/boss/forest_boss.gd WIDE_PLATFORMS)
PLATFORMS = [(-250, 264, 84), (152, 264, 80), (408, 264, 80), (806, 264, 84), (-150, 196, 90), (700, 196, 90), (-272, 128, 84), (828, 128, 84)]


def r30(name: str) -> Image.Image:
    p = SRC / f"{name}_r30.png"
    return Image.open(p if p.exists() else SRC / f"{name}.png").convert("RGBA")


def crop_band(name: str, scroll: float) -> Image.Image:
    im = r30(name)
    x = int(round(LEFT * scroll)) + X0
    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    sx0, sx1 = max(0, x), min(im.width, x + W)
    if sx1 > sx0:
        out.alpha_composite(im.crop((sx0, 360 + Y0, sx1, 360 + Y0 + H)), (sx0 - x, 0))
    return out


def back() -> Image.Image:
    b = Image.new("RGBA", (W, H), (0x12, 0x24, 0x2F, 255))
    p0 = r30("p0").crop((0, 360 + Y0, 640, 360 + Y0 + H))
    b.alpha_composite(p0.transpose(Image.FLIP_LEFT_RIGHT).crop((320, 0, 640, H)), (0, 0))  # the sky sliver mirrored out to the sides
    b.alpha_composite(p0, (320, 0))
    b.alpha_composite(p0.transpose(Image.FLIP_LEFT_RIGHT).crop((0, 0, 320, H)), (960, 0))
    g = r30("gwf")
    gx = int(round(LEFT * 0.12))
    b.alpha_composite(g.crop((max(0, gx - 320), 360 + Y0, min(g.width, gx + 960), 360 + Y0 + H)), (max(0, 320 - gx), 0))
    b.alpha_composite(crop_band("l3", 0.5))
    return up(b)


def up(im: Image.Image, top: int = -Y0, carry: int = 26, darken: float = 0.992) -> Image.Image:
    """The rows above the painting's top (world y ~0, plus `carry` px of its thin canopy edge): each column's colour at world y `carry`
    carried upward, a touch darker every row (tools/r28/w_forest.py extend_up: bark grain and canopy shadow run vertically, as the climb
    screen's sky does); its alpha kept. Then hanging moss from the gloom (w_forest.moss_strands' look)."""
    a = np.array(im).astype(np.float32)
    row = a[top + carry].copy()
    for r in range(top + carry - 1, -1, -1):
        row[:, :3] = row[:, :3] * darken + np.array((7.0, 14.0, 21.0)) * (1.0 - darken)
        a[r] = row
    r_ = F.rng(9301)
    x = 4
    while x < a.shape[1]:
        ln = int(r_.integers(18, 90))
        y0 = int(r_.integers(0, top))
        for k in range(ln):
            xx = x + int(round(1.5 * np.sin(k / 7.0 + x)))
            yy = y0 + k
            if 0 <= xx < a.shape[1] and yy < top + carry and a[yy, xx, 3] > 0:
                a[yy, xx, :3] = F.rgb("193340") if k % 9 < 6 else F.rgb("12242f")
        x += int(r_.integers(14, 52))
    return Image.fromarray(np.clip(np.round(a), 0, 255).astype(np.uint8))


def snag(height: int, col0: int, seed: int) -> np.ndarray:
    pa = np.asarray(Image.open(F.GEN / "forest_paint_mid.png").convert("RGBA")).astype(np.float32).copy()
    pa[..., 3] = np.where(pa[..., 3] >= 128, 255, 0)
    f_ = pa[..., :3]
    lm = 0.2126 * f_[..., 0] + 0.7152 * f_[..., 1] + 0.0722 * f_[..., 2]
    pa[(lm > 40) & (np.abs(f_[..., 0] - f_[..., 1]) < 34) & (f_[..., 2] >= f_[..., 1] - 16) & (np.arange(pa.shape[0])[:, None] > 200), 3] = 0
    s = pa[338 - min(height, 338):338, col0:col0 + 40].copy()
    r = F.rng(seed)
    for y in range(s.shape[0]):
        s[y, :int(r.integers(0, 5)), 3] = 0
        s[y, s.shape[1] - int(r.integers(0, 5)):, 3] = 0
    return s


def play() -> Image.Image:
    pl = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    floor_src = [Image.open(SRC / f"s{i}_play_r30.png").convert("RGBA") for i in (0, 1)]  # screens 0-1: no vein tree (its warm wash read as a rust slab)
    band = Image.new("RGBA", (1600, 720), (0, 0, 0, 0))
    band.alpha_composite(floor_src[0], (0, 0))
    band.alpha_composite(floor_src[1], (640, 0))
    rows = band.crop((0, 360 + FLOOR - 24, 1600, 720))  # the walk line's grass and the loam under it
    a = np.array(rows)
    a[:24][a[:24, :, 3] > 0] = a[:24][a[:24, :, 3] > 0]
    floor = Image.fromarray(a)
    pl.alpha_composite(floor.crop((0, 0, W, floor.height)), (0, FLOOR - 24 - Y0))
    ledges = [Image.open(ROOT / "art" / "wip" / "r29w" / "gen" / f"ledge_{i}.png").convert("RGBA") for i in range(4)]
    cols = [60, 150, 250, 330, 420, 520, 90, 300]
    for k, (x, y, w) in enumerate(PLATFORMS):
        hgt = FLOOR + 6 - (y + 6)
        sn = snag(hgt, cols[k % len(cols)], 700 + k)
        sn_im = Image.fromarray(np.clip(np.round(sn), 0, 255).astype(np.uint8))
        pl.alpha_composite(sn_im, (x + w // 2 - 20 - X0, y + 6 - Y0))  # the trunk the ledge grows from, standing on the walk line
        led = ledges[k % 4]
        if k % 2:
            led = led.transpose(Image.FLIP_LEFT_RIGHT)
        pl.alpha_composite(led, (x + w // 2 - 63 - X0, y - LEDGE_TOP - Y0))
    return pl


def fg() -> Image.Image:
    f = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    src = Image.open(SRC / "arena_fg.png").convert("RGBA")  # Run 28's canopy edge (640 x 360, top rows)
    f.alpha_composite(src, (0, 0))
    f.alpha_composite(src.transpose(Image.FLIP_LEFT_RIGHT), (640, 0))
    return f


def grade_pic(im: Image.Image) -> Image.Image:
    a = np.array(im)
    a[..., :3] = G.grade(a[..., :3], G.row_weight(H, Y0))
    return Image.fromarray(a)


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    back().save(OUT / "arena_back.png")  # its strips are graded already
    crop_band("l5", 0.85).save(OUT / "arena_mid.png")
    grade_pic(play()).save(OUT / "arena_play.png")
    grade_pic(fg()).save(OUT / "arena_fg.png")
    (OUT / "arena.json").write_text(json.dumps({"made_by": "tools/r30/f_arena_wide.py", "x0": X0, "y0": Y0, "w": W, "h": H,
                                                "platforms": PLATFORMS}, indent=1), encoding="utf-8")
    o = Image.new("RGBA", (W, H), (0, 0, 0, 255))
    for n in ("back", "mid", "play", "fg"):
        o.alpha_composite(Image.open(OUT / f"arena_{n}.png"))
    o.save(sys.argv[1] if len(sys.argv) > 1 else OUT / "_preview.png")
    print("F ARENA WIDE ok")


if __name__ == "__main__":
    main()
