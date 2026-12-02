"""Run 49 R: a swing sheet for a second-drawing rig (rig_rear / rig_leap / rig_ball): python tools/r49r/second_sheet.py <rig_dir> <out.png> '<json list of [name, pose]>'"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bake  # noqa: E402


def main() -> None:
    rig = bake.Rig(bake.ROOT / sys.argv[1])
    cases = json.loads(sys.argv[3])
    W, H = rig.cell
    k = 2
    cols = 4
    rows = (len(cases) + cols - 1) // cols
    sh = Image.new("RGB", (cols * W * k // 1, rows * H * k // 1), (70, 80, 110))
    d = ImageDraw.Draw(sh)
    for i, (nm, pose) in enumerate(cases):
        t = Image.fromarray(rig.render(pose)).resize((W * k, H * k), Image.NEAREST)
        sh.paste(t, ((i % cols) * W * k, (i // cols) * H * k), t)
        d.text(((i % cols) * W * k + 4, (i // cols) * H * k + 4), nm, fill=(255, 255, 0))
    sh.save(sys.argv[2])


if __name__ == "__main__":
    main()
