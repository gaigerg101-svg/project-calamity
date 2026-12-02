#!/usr/bin/env python3
"""Run 56 lane B: the Mill Yard's style frame at 1x (640x360): sky + far, mid, near, a strip of ground, two stand-in rigs, the fg band,
and the hero's idle drawing for scale. The frame is the target lanes P and A draw to (docs/goal56/MILLYARD_STYLE.md).

    python tools/r56b/millyard_frame.py [--far=b22_farB_0] [--out=proofs/r56/b/millyard]
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
RAW = ROOT / "proofs/r56/b/raw"
MY = ROOT / "proofs/r56/b/millyard"


def bb(im: Image.Image) -> Image.Image:
    return im.crop(im.split()[3].getbbox())


def main() -> int:
    opts = {k.lstrip("-"): v for k, _, v in (a.partition("=") for a in sys.argv[1:] if a.startswith("--"))}
    far_name = opts.get("far", "b22_farB_0")
    out = ROOT / opts.get("out", "proofs/r56/b/millyard")
    out.mkdir(parents=True, exist_ok=True)
    f = Image.new("RGBA", (640, 360), (0, 0, 0, 255))
    far = Image.open(RAW / f"{far_name}.png").convert("RGBA")
    f.alpha_composite(far.crop((24, 0, 664, 360)))
    mid = Image.open(MY / "mid_toned.png").convert("RGBA")
    f.alpha_composite(mid, (0, int(opts.get("mid_y", 104))))
    mill = bb(Image.open(MY / "sil/millA.png").convert("RGBA"))
    f.alpha_composite(mill, (-20, 324 - mill.size[1]))
    wil = bb(Image.open(MY / "sil/willow_1.png").convert("RGBA"))
    f.alpha_composite(wil, (488, 326 - wil.size[1]))
    g = bb(Image.open(RAW / "b27_ground_0.png").convert("RGBA"))
    x = 0
    while x < 640:
        f.alpha_composite(g, (x, 318)) if x + g.size[0] <= 640 else f.alpha_composite(g.crop((0, 0, 640 - x, g.size[1])), (x, 318))
        x += g.size[0]
    for name, rx in (("b28_rig_2", 318), ("b28_rig_0", 420)):
        r = bb(Image.open(RAW / f"{name}.png").convert("RGBA"))
        f.alpha_composite(r, (rx, 324 - r.size[1]))
    hero = Image.open(ROOT / "assets/approved/hero_pl/idle.png").convert("RGBA").crop((0, 0, 64, 64))
    f.alpha_composite(hero, (200 - 32, 320 - 64))
    for name, fx in (("b17_fg_4", -6), ("b17_fg_11", 250), ("b17_fg_2", 560)):
        t = bb(Image.open(RAW / f"{name}.png").convert("RGBA"))
        t = t.crop((0, max(0, t.size[1] - 34), t.size[0], t.size[1]))
        f.alpha_composite(t, (fx, 360 - t.size[1]))
    p = out / "style_frame_1x.png"
    f.convert("RGB").save(p)
    f.convert("L").save(out / "style_frame_grey_1x.png")
    f.convert("RGB").resize((1280, 720), Image.NEAREST).save(out / "style_frame_2x.png")
    print(p)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
