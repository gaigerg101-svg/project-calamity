"""Run 47 lane M: Run 46's deterministic cleanup pointed at Desire's look C ramp (until A's clean_desire.py lands; then swap `clean` for it).
  alpha 0/255; specks and pinholes; colours snapped to look C's own ramp (the Fall drawings' colours); 1 px outline in the darkest colour."""
from __future__ import annotations
import sys
from pathlib import Path
import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "r46a"))
import atlas
import clean as r46

_RAMP: np.ndarray | None = None
GOLD = {(0xFF, 0xC9, 0x34), (0xFF, 0xF0, 0x8A)}
DROP = {(192, 122, 98)}  # 5 px in the whole Fall: a stray


def ramp(phase_prefix: str = "p3_") -> np.ndarray:
    global _RAMP
    if _RAMP is None:
        idxs: set[int] = set()
        for k, a in atlas.META["animations"].items():
            if k.startswith(phase_prefix):
                idxs |= set(a["tick_to_frame"])
        cols: set[tuple[int, int, int]] = set()
        for i in idxs:
            b = np.array(atlas.cell(i))
            cols |= {tuple(c) for c in b[b[..., 3] > 0][:, :3].tolist()}
        cols -= GOLD
        cols -= DROP
        _RAMP = np.array(sorted(cols), dtype=np.int32)
    return _RAMP


def clean(im: Image.Image, outline: bool = True) -> np.ndarray:
    return r46.clean(im, ramp(), outline)
