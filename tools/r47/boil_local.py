"""Forge 47: the LOCAL boil number (written and run in the forge, 23 Nov).

Per clip: the median share of pixels inside both neighbouring drawings' silhouettes whose colour appears NOWHERE within 1 px in the
other drawing. A body part that moves keeps its colours near by, so it is not counted; a spot pattern redrawn in place is.
(tools/r46a/boil.py counts every changed pixel after one global shift, so a moving leg counts as boil: it overstates fast clips.)

  python tools/r47/boil_local.py rimefang [<clip> ...]          (assets/bosses/rimefang_r46/<clip>.png + .json)
  python tools/r47/boil_local.py desire [<animation> ...]       (assets/bosses/desire_r15 atlas, drawings in tick_to_frame order)
  python tools/r47/boil_local.py strip <png> <cell_w>           (any strip of equal cells)

Forge numbers (23 Nov): rimefang idle 0.11, roar 0.19, walk 0.22, slam 0.34, pounce 0.38;
desire idle 0.06, stalk 0.11, p1_transform 0.18, volley_windup 0.27, shards_strike 0.36, lunge_recover 0.39, tempest_strike 0.41, rain_strike 0.46.
The calibration against the hero's approved clips is the Run 47 lead's first job (they must read low).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]


def local_change(x: np.ndarray, y: np.ndarray) -> float:
    both = (x[..., 3] > 0) & (y[..., 3] > 0)
    if both.sum() == 0:
        return 0.0
    changed = both & np.any(x[..., :3] != y[..., :3], -1)
    near = np.zeros_like(changed)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            near |= np.all(np.roll(np.roll(y, dy, 0), dx, 1)[..., :3] == x[..., :3], -1)
    return float((changed & ~near).sum() / both.sum())


def clip_number(frames: list[np.ndarray]) -> float:
    if len(frames) < 2:
        return 0.0
    return float(np.median([local_change(a, b) for a, b in zip(frames, frames[1:])]))


def rimefang(names: list[str]) -> list[tuple[str, int, float]]:
    d_dir = ROOT / "assets/bosses/rimefang_r46"
    names = names or sorted(p.stem for p in d_dir.glob("*.json") if not p.stem.endswith(("_red", "_gold")))
    out = []
    for n in names:
        d = json.loads((d_dir / f"{n}.json").read_text(encoding="utf-8"))
        cw = d["cell"][0]
        a = np.array(Image.open(d_dir / f"{n}.png").convert("RGBA"))
        fr = [a[:, i * cw:(i + 1) * cw] for i in range(d["frames"])]
        out.append((n, len(fr), clip_number(fr)))
    return out


def desire(names: list[str]) -> list[tuple[str, int, float]]:
    base = ROOT / "assets/bosses/desire_r15"
    d = json.loads((base / "desire.json").read_text(encoding="utf-8"))
    atlas = np.array(Image.open(base / "desire.png").convert("RGBA"))
    anims = d["animations"]
    names = names or sorted(anims)
    out = []
    for k in names:
        t = anims[k].get("tick_to_frame") or []
        if not t:
            continue
        seq = [t[0]] + [t[i] for i in range(1, len(t)) if t[i] != t[i - 1]]
        fr = []
        for i in seq:
            f = d["frames"][i]["frame"]
            fr.append(atlas[f["y"]:f["y"] + f["h"], f["x"]:f["x"] + f["w"]])
        out.append((k, len(seq), clip_number(fr)))
    return out


def main() -> int:
    if len(sys.argv) < 2:
        print(__doc__)
        return 1
    kind = sys.argv[1]
    if kind == "rimefang":
        rows = rimefang(sys.argv[2:])
    elif kind == "desire":
        rows = desire(sys.argv[2:])
    elif kind == "strip":
        a = np.array(Image.open(sys.argv[2]).convert("RGBA"))
        cw = int(sys.argv[3])
        rows = [(Path(sys.argv[2]).stem, a.shape[1] // cw, clip_number([a[:, i * cw:(i + 1) * cw] for i in range(a.shape[1] // cw)]))]
    else:
        print(__doc__)
        return 1
    for n, k, v in sorted(rows, key=lambda r: r[2]):
        print(f"{n:24s} drawings {k:3d}  local boil {v:.2f}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
