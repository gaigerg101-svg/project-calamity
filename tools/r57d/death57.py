"""Run 57 lane D: the death drawings laid into the exported sheets (run after rig57.py --export and overlays57.py):
  * X1 seed 403 (the bare hull cracking, steam, the core's glow through the splits; drawn IN CONTEXT on the bare kneel's hold drawing) over the
    bare sheet's kneel hold (drawings 4 and 5: the plea and the death's first poses show the broken machine);
  * X2 seed 411 (the burnt wreck: caved in, the core dark, a thin smoke; drawn on the wreck pose) over the wreck's last drawing in both sheets
    (the wreck that stays on the ground after a kill);
  * X3 seed 423 (four torn armour plates drawn in context beside the bare hull): cut apart, each pre-rotated to 8 angles (RotSprite), for the
    shed's flight (assets/bosses/wasteland/r57/plates.png, data "shed_plates").
The X canvases (tools/r57d/xcanvas57.py) hold the body with its origin at (128, 188); the cells hold it at (120, 172).
python tools/r57d/death57.py"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE))
import parts57 as P  # noqa: E402

SRC = ROOT / "tools/r57d/src"
A = ROOT / "assets/bosses/wasteland/r57"
DATA = ROOT / "data/bosses/r57_boss_rig.json"
DX, DY = -8, -16  # canvas -> cell
# where each plate sat on the armoured hull (origin coords: it leaves from there), in the order of the cut pieces (left to right)
PLATE_START = [(-52, -100), (-14, -104), (24, -100), (58, -92)]


def lay(sheet: Image.Image, cell: tuple[int, int], row: int, col: int, layer: np.ndarray, dy: int = 0) -> None:
    cw, ch = cell
    a = np.array(sheet)
    sub = a[row * ch:(row + 1) * ch, col * cw:(col + 1) * cw]
    ys, xs = np.nonzero(layer[..., 3] > 0)
    ty, tx = ys + DY + dy, xs + DX
    ok = (ty >= 0) & (ty < ch) & (tx >= 0) & (tx < cw)
    sub[ty[ok], tx[ok]] = layer[ys[ok], xs[ok]]
    a[row * ch:(row + 1) * ch, col * cw:(col + 1) * cw] = sub
    sheet.paste(Image.fromarray(a))


def main() -> None:
    d = json.loads(DATA.read_text(encoding="utf-8"))
    cell = tuple(d["cell"])
    x1 = np.array(Image.open(SRC / "X1_crack" / "cand_403.png").convert("RGBA"))
    x2 = np.array(Image.open(SRC / "X2_wreck" / "cand_411.png").convert("RGBA"))
    for arr in (x1, x2):
        arr[..., 3] = np.where(arr[..., 3] > 0, 255, 0)
    FULL = ROOT / "tools/r57d/src/sheets"
    bare = Image.open(FULL / "body_front_bare.png").convert("RGBA")
    arm = Image.open(FULL / "body_front.png").convert("RGBA")
    kr = d["poses"]["kneel"]["row"]
    # (X1 now lives as the cracked hull of the plea and the collapse: rig57.py load_cracked; the kneel stays the punish kneel)
    wr = d["poses"]["wreck"]["row"]
    wl = d["poses"]["wreck"]["frames"] - 1
    lay(bare, cell, wr, wl, x2)
    lay(arm, cell, wr, wl, x2)
    bare.save(FULL / "body_front_bare.png")
    arm.save(FULL / "body_front.png")
    # the plates
    x3 = np.array(Image.open(SRC / "X3_plates" / "cand_423.png").convert("RGBA"))
    lab, n = ndimage.label(x3[..., 3] > 0)
    pieces = []
    for k in range(1, n + 1):
        m = lab == k
        if m.sum() < 200:
            continue
        ys, xs = np.nonzero(m)
        pieces.append((xs.min(), m))
    pieces.sort(key=lambda p: p[0])
    PW, ANG = 48, 8
    sheet = np.zeros((PW * len(pieces), PW * ANG, 4), np.uint8)
    for r, (_, m) in enumerate(pieces):
        a = np.zeros_like(x3)
        a[m] = x3[m]
        ys, xs = np.nonzero(m)
        cx, cy = (xs.min() + xs.max() + 1) / 2.0, (ys.min() + ys.max() + 1) / 2.0
        for c in range(ANG):
            sheet[r * PW:(r + 1) * PW, c * PW:(c + 1) * PW] = P.rotsprite(a, (cx, cy), c * 360.0 / ANG, (PW, PW), (PW / 2, PW / 2))
    Image.fromarray(sheet).save(A / "plates.png")
    d["sheets"]["plates"] = "res://assets/bosses/wasteland/r57/plates.png"
    d["shed_plates"] = {"cell": [PW, PW], "pivot": [PW // 2, PW // 2], "count": len(pieces), "angles": ANG,
                        "start": [list(p) for p in PLATE_START[:len(pieces)]]}
    DATA.write_text(json.dumps(d, indent=1), encoding="utf-8", newline="\n")
    print("death laid: kneel row", kr, "wreck row", wr, "col", wl, "; plates", len(pieces))


if __name__ == "__main__":
    main()
