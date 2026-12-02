"""Run 47 lane A (reserve): the leopard's slam strike without the model's painted floor splash, into assets/bosses/rimefang_r47/slam.{png,json} (rimefang_r46 untouched).

Run 46 kept the model's own white-lavender floor splash under the paws on the slam's strike drawing (frame 20: a flat #d0c8ff patch with a dark outline), covered by the slam's
shockwave pixelfx. This removes that patch (every #d0c8ff component of 20+ pixels in the bottom band) and the outline pixels that belonged only to it, re-draws the 1 px outline
(tools/r46a/clean.py outline_pass) and puts the paws on the ground line (they ended 6 px above it, the splash filled the gap; the drawing and its sockets move down 6 px); every other drawing, the holds, events and sockets are Run 46's, byte for byte.

  python tools/r47/build_slam.py
"""
from __future__ import annotations

import json
import shutil
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/r46a"))
sys.path.insert(0, str(ROOT / "tools/r47"))
import clean as C  # noqa: E402
from clean_desire import components  # noqa: E402

R46 = ROOT / "assets/bosses/rimefang_r46"
R47 = ROOT / "assets/bosses/rimefang_r47"
SPLASH = (208, 200, 255)
FRAME = 20
GROUND = 234
SHIFT = [0]  # how far strip_splash moved the drawing (rows), so its sockets move with it


def dil(m: np.ndarray) -> np.ndarray:
    p = np.pad(m, 1)
    h, w = m.shape
    out = np.zeros_like(m)
    for dy in range(3):
        for dx in range(3):
            out |= p[dy:dy + h, dx:dx + w]
    return out


def strip_splash(f: np.ndarray) -> tuple[np.ndarray, int]:
    op = f[..., 3] > 0
    fill = op & np.all(f[..., :3] == np.array(SPLASH), -1)
    band = np.zeros_like(fill)
    band[200:, :] = True
    lab, n = components(fill & band)
    kill = np.zeros_like(fill)
    for k in range(1, n + 1):
        if int((lab == k).sum()) >= 20:
            kill |= lab == k
    if not kill.any():
        return f, 0
    outline = op & np.all(f[..., :3] == np.array(C.outline_colour(C.body_palette())), -1)
    body = op & ~kill & ~outline
    # outline pixels that only belonged to the splash: next to it and not next to any body pixel
    drop = outline & dil(kill) & ~dil(body)
    g = f.copy()
    g[kill | drop] = 0
    # the model's brown chip under the rear paw (the cracks' dark orange / wine, a few pixels hanging below the foot): x 74-86, y 226-234
    crumb = np.zeros_like(fill)
    crumb[228:236, 76:86] = True  # the chip and its own outline (the paw's pads end at row 227)
    g[crumb & (g[..., 3] > 0)] = 0
    g = C.outline_pass(g)
    # thin outline runs left on the floor line (the splash's lower edge): an outline-coloured pixel in rows 230+ with nothing opaque above it
    oc = np.array(C.outline_colour(C.body_palette()))
    for _ in range(2):
        op2 = g[..., 3] > 0
        isol = op2 & np.all(g[..., :3] == oc, -1)
        above = np.zeros_like(op2)
        above[1:, :] = op2[:-1, :]
        above[1:, 1:] |= op2[:-1, :-1]
        above[1:, :-1] |= op2[:-1, 1:]
        rows = np.zeros_like(op2)
        rows[230:, :] = True
        g[isol & ~above & rows] = 0
    # specks the removal left floating in the bottom band: detached pieces under 40 px
    lab, n2 = components(g[..., 3] > 0)
    sizes = np.bincount(lab.ravel(), minlength=n2 + 1)
    sizes[0] = 0
    big = int(sizes.argmax())
    for k in range(1, n2 + 1):
        if k != big and sizes[k] < 40:
            ys0 = np.where(lab == k)[0]
            if ys0.min() >= 200:
                g[lab == k] = 0
    # the PAWS ended at row 228; the splash patch under them reached the ground row (234). With it gone the paws would hover 6 px: the whole drawing goes down by the
    # gap so the paws stand on the ground line like frames 19 and 21 (main() moves this frame's sockets by the same amount)
    ys = np.where(g[..., 3] > 0)[0]
    s = GROUND - int(ys.max())
    if s:
        g = np.roll(g, s, axis=0)
        if s > 0:
            g[:s] = 0
        else:
            g[s:] = 0
    SHIFT[0] = s
    return g, int(kill.sum() + drop.sum())


def main() -> int:
    m = json.loads((R46 / "slam.json").read_text(encoding="utf-8"))
    a = np.array(Image.open(R46 / "slam.png").convert("RGBA"))
    cw = m["cell"][0]
    f = a[:, FRAME * cw:(FRAME + 1) * cw]
    g, n = strip_splash(f)
    out = a.copy()
    out[:, FRAME * cw:(FRAME + 1) * cw] = g
    R47.mkdir(parents=True, exist_ok=True)
    Image.fromarray(out).save(R47 / "slam.png")
    meta = json.loads((R46 / "slam.json").read_text(encoding="utf-8"))
    for k, p in meta["sockets"][FRAME].items():
        meta["sockets"][FRAME][k] = [p[0], p[1] + SHIFT[0]]
    (R47 / "slam.json").write_text(json.dumps(meta, separators=(",", ":")), encoding="utf-8")
    print("slam: removed", n, "pixels of the splash from drawing", FRAME)
    return 0


if __name__ == "__main__":
    sys.exit(main())
