"""Run 57 lane D: the MOONSHOT wreck pieces (batch X11, drawn in context lying on our play floor, tools/r57d/wcanvas57.py): the kept seed's pixels
inside its mask, cropped to their box (the bottom row on the walk line), to assets/bosses/wasteland/r57/wreck_<turret|pod>.png + data "wreck".
R57ArenaArt.wreck_piece shows them bottom-centre on the line (flip_h for facing left).
python tools/r57d/wreck57.py"""
import json
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
S = ROOT / "tools/r57d/src"
A = ROOT / "assets/bosses/wasteland/r57"
DATA = ROOT / "data/bosses/r57_boss_rig.json"
FLOOR = 150
KEPT = {"turret": ("t", 1101), "pod": ("p", 1111)}  # the sizes nearest today's colliders (54 x 31, 40 x 33): 63 x 31 and 46 x 31
MAIN_ONLY = {"pod"}  # the pod's loose rolled tube (a separate 9 x 9 piece) left out: the piece is one solid


def main() -> None:
    d = json.loads(DATA.read_text(encoding="utf-8"))
    out = {}
    for key, (k, seed) in KEPT.items():
        full = np.array(Image.open(S / "X11_wreck" / f"full_{seed}.png").convert("RGBA"))
        m = np.array(Image.open(S / "work" / f"x11{k}_mask.png").convert("L")) > 0
        keep = m & (full[..., 3] > 0)
        if key in MAIN_ONLY:
            from scipy import ndimage
            lab, n = ndimage.label(keep, structure=np.ones((3, 3)))
            sizes = ndimage.sum(keep, lab, range(1, n + 1))
            keep = lab == (1 + int(np.argmax(sizes)))
        cut = np.zeros_like(full)
        cut[keep] = full[keep]
        cut[..., 3] = np.where(keep, 255, 0)
        ys, xs = np.nonzero(keep)
        assert ys.max() == FLOOR - 1, (key, ys.max())
        piece = cut[ys.min():FLOOR, xs.min():xs.max() + 1]
        Image.fromarray(piece).save(A / f"wreck_{key}.png")
        out[key] = f"res://assets/bosses/wasteland/r57/wreck_{key}.png"
        print(key, "seed", seed, "size", piece.shape[1], "x", piece.shape[0])
    d["wreck"] = out
    DATA.write_text(json.dumps(d, indent=1), encoding="utf-8", newline="\n")


if __name__ == "__main__":
    main()
