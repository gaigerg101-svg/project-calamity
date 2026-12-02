"""Run 49 R: a realistic-range swing sheet (3x) of the rig: every limb at the angles the clips use. proofs/r49/r/swing_real.png"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bake  # noqa: E402

CASES = [
    ("rest", {}),
    ("nf_up -55", {"nf_up": {"rot": -55}}), ("nf_up +55", {"nf_up": {"rot": 55}}),
    ("nf_up -60 lo -50", {"nf_up": {"rot": -60}, "nf_lo": {"rot": -50}}), ("nf_up 60 lo 40 paw 30", {"nf_up": {"rot": 60}, "nf_lo": {"rot": 40}, "nf_paw": {"rot": 30}}),
    ("head -25", {"head": {"rot": -25}}), ("head +25", {"head": {"rot": 25}}), ("jaw +30", {"jaw": {"rot": 30}}),
    ("crest -15", {"crest": {"rot": -15}}), ("chest -20", {"chest": {"rot": -20}}), ("chest +10", {"chest": {"rot": 10}}),
    ("nh_lo -40", {"nh_lo": {"rot": -40}}), ("nh_lo +35 paw 30", {"nh_lo": {"rot": 35}, "nh_paw": {"rot": 30}}),
    ("fh_lo 30", {"fh_lo": {"rot": 30}}), ("fh_lo -30", {"fh_lo": {"rot": -30}}), ("ff_lo -35", {"ff_lo": {"rot": -35}}),
    ("tail curl", {"t1": {"rot": 25}, "t2": {"rot": 20}, "t3": {"rot": 15}, "t4": {"rot": 10}, "t5": {"rot": 10}}),
    ("tail whip", {"t1": {"rot": -25}, "t2": {"rot": -20}, "t3": {"rot": -15}, "t4": {"rot": -10}, "t5": {"rot": -10}}),
]


def main() -> None:
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else bake.ROOT / "proofs/r49/r/swing_real.png"
    rig = bake.Rig()
    k, cols = 3, 3
    rows = (len(CASES) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * 256 * k, rows * 176 * k), (80, 96, 122))
    d = ImageDraw.Draw(sheet)
    for i, (nm, pose) in enumerate(CASES):
        t = Image.fromarray(rig.render(pose)).resize((256 * k, 176 * k), Image.NEAREST)
        x, y = (i % cols) * 256 * k, (i // cols) * 176 * k
        sheet.paste(t, (x, y), t)
        d.text((x + 4, y + 4), nm, fill=(255, 255, 0))
    sheet.save(out)


if __name__ == "__main__":
    main()
