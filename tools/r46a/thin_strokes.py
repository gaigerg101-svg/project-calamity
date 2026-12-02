"""Run 46 lane A: find / erase the model's thin pale strokes (whip lines, motion lines, slash arcs drawn 1-2 px wide) in a clip strip.
A stroke pixel = light (lum > 140) and removed by a 3x3 opening of the silhouette (so 1-2 px wide), in a connected run of >= 8 such pixels
(a crest spike's thin tip is shorter). Erasing re-draws the outline.
  python tools/r46a/thin_strokes.py report <clip> [<clip> ...]
  python tools/r46a/thin_strokes.py erase <clip> [...]          (rewrites assets/bosses/rimefang_r46/<clip>.png)
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import clean as C  # noqa: E402
from build_clips import _components_keep  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
DIR = ROOT / "assets/bosses/rimefang_r46"


def _erode(m):
    p = np.pad(m, 1)
    h, w = m.shape
    out = np.ones_like(m)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            out &= p[1 + dy:1 + dy + h, 1 + dx:1 + dx + w]
    return out


def _dilate(m):
    p = np.pad(m, 1)
    h, w = m.shape
    out = np.zeros_like(m)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            out |= p[1 + dy:1 + dy + h, 1 + dx:1 + dx + w]
    return out


def strokes(cell: np.ndarray, min_run: int = 14) -> np.ndarray:
    m = cell[..., 3] > 0
    thin = m & ~_dilate(_erode(m))
    lum = cell[..., 0] * 0.299 + cell[..., 1] * 0.587 + cell[..., 2] * 0.114
    dark = cell[..., 3] > 0
    # a stroke = thin pixels plus their 1 px outline: take thin & (light or outline-dark next to light)
    cand = thin  # any colour: the model's strokes are a dark outline round a pale core, 1-3 px wide
    # keep runs >= min_run (8-connected)
    h, w = cand.shape
    lab = np.zeros((h, w), np.int32)
    keep = np.zeros_like(cand)
    cur = 0
    for y0, x0 in zip(*np.where(cand)):
        if lab[y0, x0]:
            continue
        cur += 1
        st = [(y0, x0)]
        lab[y0, x0] = cur
        pts = []
        while st:
            y, x = st.pop()
            pts.append((y, x))
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    yy, xx = y + dy, x + dx
                    if 0 <= yy < h and 0 <= xx < w and cand[yy, xx] and not lab[yy, xx]:
                        lab[yy, xx] = cur
                        st.append((yy, xx))
        if len(pts) >= min_run:
            for y, x in pts:
                keep[y, x] = True
    return keep


def run(mode: str, clips: list[str]) -> None:
    for c in clips:
        d = json.loads((DIR / f"{c}.json").read_text())
        cw, ch = d["cell"]
        a = np.array(Image.open(DIR / f"{c}.png").convert("RGBA"))
        n = a.shape[1] // cw
        found = []
        for i in range(n):
            cell = a[:, i * cw:(i + 1) * cw]
            s = strokes(cell)
            if s.sum():
                found.append((i, int(s.sum())))
                if mode == "erase":
                    cell = cell.copy()
                    cell[s] = 0
                    cell = C.outline_pass(_components_keep(cell))
                    a[:, i * cw:(i + 1) * cw] = cell
        if mode == "erase" and found:
            Image.fromarray(a).save(DIR / f"{c}.png")
        print(c, found)


if __name__ == "__main__":
    run(sys.argv[1], sys.argv[2:])
