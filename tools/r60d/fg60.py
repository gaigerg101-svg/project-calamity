"""Run 60 lane D: the foreground band's two pieces (X5), cut from the in-context drawings (batch H6): the top = the near arch and its chandelier
(seed 6402: only its dark pixels joined to the top edge: the vault and windows it painted inside the arch are dropped); the bottom = the row of
pews / balustrade (seed 6412: only what touches the bottom edge). Placed along the fg band (scroll 1.25) every ~700 px, alternating flip.
python tools/r60d/fg60.py -> tools/r60d/src/hall/fg_*.png + .json"""
from __future__ import annotations

import json
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[2]
B = ROOT / "proofs/r60/d/batches"
SRC = Path(__file__).resolve().parent / "src/hall"
FG_W = 640 + int(1920 * 1.25) + 2


def keep_touching(a: np.ndarray, edge: str, vmax: int | None = None) -> np.ndarray:
    m = a[..., 3] > 0
    if vmax is not None:
        m &= a[..., :3].astype(int).mean(axis=2) < vmax
    lab, n = ndimage.label(m, structure=np.ones((3, 3)))
    row = lab[0] if edge == "top" else lab[-1]
    ids = set(int(v) for v in np.unique(row) if v)
    keep = np.isin(lab, list(ids))
    out = a.copy()
    out[~keep] = 0
    out[..., 3] = np.where(out[..., 3] > 0, 255, 0)
    return out


def main() -> None:
    top = keep_touching(np.array(Image.open(B / "H6_fg_top/cand_6402.png").convert("RGBA")), "top", 48)
    bot = keep_touching(np.array(Image.open(B / "H6_fg_bot/cand_6412.png").convert("RGBA")), "bottom")
    k = 0
    for x in range(120, FG_W - 256, 700):
        for nm, a, y in (("bot", bot, 360 - bot.shape[0]),):  # the top arch (6402) read as a faint smear at 1x: not placed
            img = a if (x // 700) % 2 == 0 else a[:, ::-1]
            p = SRC / f"fg_{k:02d}_{nm}.png"
            Image.fromarray(img).save(p)
            p.with_suffix(".json").write_text(json.dumps({"x": x + (0 if nm == "top" else 330), "y": y}))
            k += 1
    print("fg pieces", k)


if __name__ == "__main__":
    main()
