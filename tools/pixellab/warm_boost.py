#!/usr/bin/env python3
"""warm_boost (Run 11 A6): PixelLab's transfer_outfit draws the boots and the satchel a low-chroma brown that pl_common.snap_hero (warm =
chroma >= 0.06) files under cloth, so the parry drawings lost their brown boots and satchel. Before assemble.py, every brownish pixel (OKLab
a and b both above 0.004, chroma 0.022-0.06) gets its chroma raised to 0.075 at the same lightness and hue; nothing else changes.

    python -I tools/pixellab/warm_boost.py SRC_DIR OUT_DIR
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import pl_common as pc  # noqa: E402


def oklab_to_srgb(lab: np.ndarray) -> np.ndarray:
    L, a, b = lab[..., 0], lab[..., 1], lab[..., 2]
    l_ = (L + 0.3963377774 * a + 0.2158037573 * b) ** 3
    m_ = (L - 0.1055613458 * a - 0.0638541728 * b) ** 3
    s_ = (L - 0.0894841775 * a - 1.2914855480 * b) ** 3
    r = 4.0767416621 * l_ - 3.3077115913 * m_ + 0.2309699292 * s_
    g = -1.2684380046 * l_ + 2.6097574011 * m_ - 0.3413193965 * s_
    bb = -0.0041960863 * l_ - 0.7034186147 * m_ + 1.7076147010 * s_
    lin = np.clip(np.stack([r, g, bb], axis=-1), 0.0, 1.0)
    srgb = np.where(lin <= 0.0031308, 12.92 * lin, 1.055 * np.power(lin, 1 / 2.4) - 0.055)
    return np.clip(np.round(srgb * 255.0), 0, 255).astype(np.uint8)


def main() -> int:
    src, out = Path(sys.argv[1]), Path(sys.argv[2])
    out.mkdir(parents=True, exist_ok=True)
    for p in sorted(src.glob("*.png")):
        f = np.array(Image.open(p).convert("RGBA"))
        lab = pc.srgb_to_oklab(f[..., :3])
        a, b = lab[..., 1], lab[..., 2]
        ch = np.hypot(a, b)
        m = (f[..., 3] > 127) & (a > 0.004) & (b > 0.004) & (ch >= 0.022) & (ch < 0.06)
        k = np.where(m, 0.075 / np.maximum(ch, 1e-6), 1.0)
        lab2 = lab.copy()
        lab2[..., 1] *= k
        lab2[..., 2] *= k
        rgb = oklab_to_srgb(lab2)
        g = f.copy()
        g[m, :3] = rgb[m]
        Image.fromarray(g).save(out / p.name)
        print(f"{p.name}: {int(m.sum())} px warmed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
