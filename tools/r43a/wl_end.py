"""Run 43 lane A: the Wasteland's ENDING looks (the Warden's Eye arena).
  eye_far.png        the arena's night sky: ONE drawn picture (PixelLab create_image_pro 792x336, style = the arena's own far band, palette = the wasteland night: ink/night/dusk + two dim ambers): storm clouds, a few stars,
                     the Fortress on its mesa with 93 dim amber window pixels (never brighter than #bf5700: danger crimson stays the brightest thing), a ruined skyline;
  eye_far_dead.png   the kill look: the Fortress's windows are dark (every amber pixel -> the sky's own dark);
  eye_far_spared.png the spare look: the horizon haze warms a step (the violet haze -> the dusk's grey-rose), the windows stay lit;
  play_0N_dead.png   the kill look on the trench: the pipe's amber seams go dark (#8a4410 / #bf5700 -> the pipe's iron shades).
  python tools/r43a/wl_end.py        (reads assets/wip/r43a/cand/wlsky2_0.png = the kept candidate, copied to art/wip/r43a/wl/eye_sky_a.png)"""
from __future__ import annotations

from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "art" / "arenas" / "wasteland" / "r43"
WIP = ROOT / "art" / "wip" / "r43a" / "wl"
AMBERS = [(0x8a, 0x44, 0x10), (0xbf, 0x57, 0x00)]
DARK_SKY = (0x23, 0x1c, 0x33)
DARK_IRON = (0x2a, 0x23, 0x38)


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    src = np.array(Image.open(WIP / "eye_sky_a.png").convert("RGB"))
    Image.fromarray(src).save(OUT / "eye_far.png", optimize=True)
    dead = src.copy()
    for c in AMBERS:
        m = (dead == np.array(c, np.uint8)).all(axis=2)
        dead[m] = DARK_SKY
    Image.fromarray(dead).save(OUT / "eye_far_dead.png", optimize=True)
    sp = src.copy()
    haze = (sp == np.array((0x4b, 0x3a, 0x52), np.uint8)).all(axis=2)
    ys = np.arange(sp.shape[0])[:, None] * np.ones((1, sp.shape[1]), int)
    band = haze & (ys > 110) & (ys < 230)
    sp[band] = (0x5f, 0x54, 0x65)
    haze2 = (sp == np.array((0x5f, 0x54, 0x65), np.uint8)).all(axis=2) & (ys > 150) & (ys < 215)
    sp[haze2] = (0x75, 0x64, 0x6f)
    Image.fromarray(sp).save(OUT / "eye_far_spared.png", optimize=True)
    n = 0
    for k in range(4):
        a = np.array(Image.open(ROOT / "art" / "arenas" / "wasteland" / "eye42" / ("play_0%d.png" % k)).convert("RGBA"))
        d = a.copy()
        for c in AMBERS:
            m = (d[..., :3] == np.array(c, np.uint8)).all(axis=2) & (d[..., 3] > 0)
            d[m, :3] = DARK_IRON
            n += int(m.sum())
        Image.fromarray(d).save(ROOT / "art" / "arenas" / "wasteland" / "eye42" / ("play_0%d_dead.png" % k), optimize=True)
    print("wl_end: sky lit / dead / spared written; %d seam pixels darkened in the 4 play pictures" % n)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
