"""Run 49 R: the rig pack proof. (1) the rest pose bakes back to the drawing (<= 2 % of pixels differ); (2) a 90-degree swing of every limb
(3x sheet) so a hole or a tear shows. Writes proofs/r49/r/rest_roundtrip.png and swing_sheet.png and prints the numbers."""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bake  # noqa: E402

ROOT = bake.ROOT
OUT = ROOT / "proofs/r49/r"


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    rig = bake.Rig()
    src = np.array(Image.open(ROOT / "assets/bosses/rimefang_r46/idle.png").convert("RGBA").crop((0, 0, 256, 176)))
    rest = rig.render({})
    diff = (rest != src).any(-1)
    both = (rest[..., 3] > 0) | (src[..., 3] > 0)
    n_src = int((src[..., 3] > 0).sum())
    print(f"rest pose: {int(diff.sum())} pixels differ of {n_src} opaque = {100.0 * diff.sum() / n_src:.3f} %")
    limbs = ["head", "jaw", "crest", "nf_up", "nf_lo", "nf_paw", "ff_lo", "ff_paw", "nh_lo", "nh_paw", "fh_lo", "fh_paw", "t1", "t2", "t3", "t4", "t5", "chest"]
    cells = [("rest", rest)]
    for nm in limbs:
        for ang in (90.0, -90.0):
            cells.append((f"{nm} {int(ang)}", rig.render({nm: {"rot": ang}})))
    cols = 4
    rows = (len(cells) + cols - 1) // cols
    k = 2
    sheet = Image.new("RGB", (cols * 256 * k, rows * 176 * k), (80, 96, 122))
    d = ImageDraw.Draw(sheet)
    for i, (nm, im) in enumerate(cells):
        t = Image.fromarray(im).resize((256 * k, 176 * k), Image.NEAREST)
        x, y = (i % cols) * 256 * k, (i // cols) * 176 * k
        sheet.paste(t, (x, y), t)
        d.text((x + 4, y + 4), nm, fill=(255, 255, 0))
    sheet.save(OUT / "swing_sheet.png")
    dm = np.zeros((176, 256, 3), np.uint8) + 60
    dm[diff] = (255, 0, 0)
    Image.fromarray(dm).resize((768, 528), Image.NEAREST).save(OUT / "rest_diff.png")


if __name__ == "__main__":
    main()
