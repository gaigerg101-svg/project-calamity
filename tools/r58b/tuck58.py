"""Run 58 lane B (item 1b, the lead's 13:58 list item 1): the Iron Procession's DRAWN TUCK. PixelLab (inpaint pro flash, batch 05b seed 57, in context: the
bare machine's apex drawing with its legs redrawn folded: thigh down from the hip housing, the knee the lowest point, the shin folded back, the pad
tucked; tools/r57d/src/r58b/tuck_seed57.png + tuck_mask.png) replaces the rig's IK legs on the leap's three top drawings (the `air` row, drawings 3-5)
in the LEG sheets (body_back, body_back_bare: the legs are the back group), moved with each drawing's hull (dy -6 / -7 / -6). Run after
tools/r57d/rig57.py --export (which redraws the IK legs there) and before tools/r57d/pack57.py.  python tools/r58b/tuck58.py"""
import json
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "tools/r57d/src/r58b"
FULL = ROOT / "tools/r57d/src/sheets"
DATA = ROOT / "data/bosses/r57_boss_rig.json"
CW, CH = 240, 176
DY = {3: 1, 4: 0, 5: 1}  # the apex drawing (4) is the source (hull dy -7); 3 and 5 sit 1 px lower (dy -6)


def main() -> None:
    d = json.loads(DATA.read_text(encoding="utf-8"))
    row = int(d["poses"]["air"]["row"])
    gen = np.array(Image.open(SRC / "tuck_seed57.png").convert("RGBA"))
    mask = np.array(Image.open(SRC / "tuck_mask.png").convert("RGB"))[..., 0] > 0
    legs = np.zeros_like(gen)
    legs[mask] = gen[mask]
    for name in ("body_back.png", "body_back_bare.png"):
        p = FULL / name
        sheet = np.array(Image.open(p).convert("RGBA"))
        for col, dy in DY.items():
            cell = sheet[row * CH:(row + 1) * CH, col * CW:(col + 1) * CW].copy()
            m2 = np.zeros_like(mask)
            l2 = np.zeros_like(legs)
            if dy:
                m2[dy:] = mask[:-dy]
                l2[dy:] = legs[:-dy]
            else:
                m2, l2 = mask, legs
            top = int(np.where(m2.any(1))[0].min())
            cell[top:] = 0  # every IK leg pixel under the hull's belly line goes (the far pair, a beat behind, hung lower than the tuck's box)
            put = l2[..., 3] > 0
            cell[put] = l2[put]
            sheet[row * CH:(row + 1) * CH, col * CW:(col + 1) * CW] = cell
        Image.fromarray(sheet).save(p)
        print("tuck laid in", name, "row", row, "drawings", list(DY))


if __name__ == "__main__":
    main()
