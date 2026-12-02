"""Run 45 lane B: Rimefang's tell variants. The Ichor in the coat is AMBER at rest, CRIMSON on a danger tell, GOLD only on the parry strike (locked looks): this makes <clip>_red.png and
<clip>_gold.png from <clip>.png by moving only the glowing crack pixels (hot orange) along a ramp; the fur, the ice and the outline are untouched. Snapped to art/palette.json.

python tools/r45b/recolour_clip.py <clip> [<clip> ...]   (in assets/bosses/rimefang_r45/)
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r20"))
sys.path.insert(0, str(ROOT / "tools" / "rig"))
from anim_compare import ship  # noqa: E402

DIR = ROOT / "assets/bosses/rimefang_r45"
RAMPS = {
    "red": [(0x6a, 0x12, 0x24), (0xb0, 0x20, 0x3a), (0xe0, 0x31, 0x4a), (0xff, 0x5a, 0x5a)],
    "gold": [(0x9a, 0x6a, 0x10), (0xff, 0xc9, 0x34), (0xff, 0xc9, 0x34), (0xff, 0xf0, 0x8a)],
}


def crack_mask(a: np.ndarray) -> np.ndarray:
    r, g, b, al = (a[..., i].astype(int) for i in range(4))
    return (al > 0) & (r > 170) & (r - b > 110) & (g > 60) & (g < 210)  # hot orange, never the fur's cool greys or the ice


def recolour(a: np.ndarray, ramp: list[tuple[int, int, int]]) -> np.ndarray:
    out = a.copy()
    m = crack_mask(a)
    lum = (a[..., 0].astype(float) * 0.3 + a[..., 1].astype(float) * 0.6 + a[..., 2].astype(float) * 0.1)
    lo, hi = float(lum[m].min()) if m.any() else 0.0, float(lum[m].max()) if m.any() else 1.0
    t = np.clip((lum - lo) / max(1.0, hi - lo), 0.0, 1.0)
    idx = np.minimum((t * len(ramp)).astype(int), len(ramp) - 1)
    for k, c in enumerate(ramp):
        sel = m & (idx == k)
        out[sel, 0], out[sel, 1], out[sel, 2] = c
    return out


def main(names: list[str]) -> None:
    for n in names:
        a = np.array(Image.open(DIR / f"{n}.png").convert("RGBA"))
        for tag, ramp in RAMPS.items():
            img = ship(Image.fromarray(recolour(a, ramp)))[0]
            Image.fromarray(img).save(DIR / f"{n}_{tag}.png")
        print(n, "-> _red, _gold;", int(crack_mask(a).sum()), "crack pixels")


if __name__ == "__main__":
    main(sys.argv[1:])
