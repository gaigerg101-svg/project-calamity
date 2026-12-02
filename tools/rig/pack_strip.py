"""Run 20 C: pack skeleton-drawn frames into a game strip (one row of 192x160 cells), snapped to the palette, alpha 0/255, feet on
the anchor line (y 150): `--ground lift0,lift1,...` puts each frame's lowest pixel at 150 - lift (a bound: contact frames on the line,
flight frames above it); `--body lift0,...` undoes the curves' lift and keeps the body where frame 0 puts it (a ballistic leap whose arc
is moved in code).

python tools/rig/pack_strip.py out.png --ground 0,0,0,3,8,10,7,2 in0.png in1.png ...
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "r20"))
from anim_compare import ship  # noqa: E402

LINE = 150


def main(a: list[str]) -> None:
    out = Path(a[0])
    mode, lifts = a[1], [float(v) for v in a[2].split(",")]
    files = a[3:]
    frames = [ship(Image.open(f).convert("RGBA"))[0] for f in files]
    bottoms = [int(np.where(f[..., 3] > 0)[0].max()) for f in frames]
    strip = Image.new("RGBA", (192 * len(frames), 160), (0, 0, 0, 0))
    c0 = LINE - bottoms[0]
    for i, f in enumerate(frames):
        if mode == "--ground":
            sh = int(round(LINE - lifts[i] - bottoms[i]))
        else:
            sh = int(round(c0 + lifts[i] - lifts[0]))
        g = np.roll(f, sh, axis=0)
        if sh > 0:
            g[:sh] = 0
        elif sh < 0:
            g[sh:] = 0
        strip.alpha_composite(Image.fromarray(g), (192 * i, 0))
        print(Path(files[i]).name, "bottom", bottoms[i], "shift", sh)
    out.parent.mkdir(parents=True, exist_ok=True)
    strip.save(out)


if __name__ == "__main__":
    main(sys.argv[1:])
