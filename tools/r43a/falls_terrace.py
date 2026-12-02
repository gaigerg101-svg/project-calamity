"""Run 43 lane A, N3: the Falls' shelves as SLUMPED ICE TERRACES. Run 42's shelves were ruler-flat slabs (a 22 px body, triangular fringe, straight ends) at every stage of the climb.
Each shelf (the chunk's one-way `platforms`) now gets, from the PixelLab ice-terrace pictures kept in art/wip/r43a/ice/ (create_image_pro 128 px, style = the Falls' own shelf, palette = the Snow ramp + the hollow ice):
  - a thicker, uneven BODY: the underside droops 14-34 px in rounded lobes (value noise + a lobe term), tapering over 10 px at both ends so an end is a slump, not a cut;
  - the body and droop are textured from the terrace pictures (a different window per shelf), a dark underline on every lobe, a pale lit rim along the lobes' lower edge;
  - 1-3 px snow lumps on the top (the collision line stays the walk line: they are art only, <= 3 px);
  - the original curtains (teal) and icicles stay: only empty pixels and the old slab's navy pixels are repainted.
  python tools/r43a/falls_terrace.py [--seed=43]      (originals in art/wip/r43a/orig_falls/; writes art/arenas/snow/falls/play/falls_r38_N.png)
"""
from __future__ import annotations

import json
import re
import shutil
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r37a"))
sys.path.insert(0, str(ROOT / "tools" / "r40b"))
import s6_rock as S  # noqa: E402

ICE = ROOT / "art" / "wip" / "r43a" / "ice"
ORIG = ROOT / "art" / "wip" / "r43a" / "orig_falls"
NAVY = np.array([[int(h[i:i + 2], 16) for i in (1, 3, 5)] for h in ("#0d1024", "#131833", "#1a2142", "#222b54", "#2c3764", "#394572", "#4a577f", "#5e6a90", "#767f9e", "#8f8aa0")], dtype=np.uint8)


def plats(path: Path) -> list[list[float]]:
    txt = path.read_text(encoding="utf-8")
    m = re.search(r"platforms = Array\[Rect2\]\(\[(.*?)\]\)\n", txt, re.S)
    out = []
    if m:
        for r in re.finditer(r"Rect2\(([^)]*)\)", m.group(1)):
            out.append([float(t) for t in r.group(1).split(",")])
    return out


def nearest_navy(rgb: np.ndarray) -> np.ndarray:
    """index of the nearest Snow-ramp step per pixel (the picture's teal ice maps to the blue next to it in value)."""
    d = ((rgb[..., None, :].astype(np.int32) - NAVY[None, None].astype(np.int32)) ** 2).sum(axis=3)
    return d.argmin(axis=2)


def main() -> int:
    seed = 43
    for a in sys.argv[1:]:
        if a.startswith("--seed="):
            seed = int(a[7:])
    d = json.loads((ROOT / "data" / "snow" / "falls_r38.json").read_text(encoding="utf-8"))
    top = int(d["top"])
    cfg = json.loads((ICE / "bank.json").read_text(encoding="utf-8"))
    shift = 2
    for a_ in sys.argv[1:]:
        if a_.startswith("--shift="):
            shift = int(a_[8:])
    bank = []
    for n in cfg["terraces"]:  # the Snow's blue ramp only (the pictures' pale + teal are dusk blue here), darkened `shift` steps: a terrace is a dusk-blue mass with lit rims, never white
        im = np.array(Image.open(ICE / (n + ".png")).convert("RGB"))
        idx = np.clip(nearest_navy(im) - shift, 0, 9)
        bank.append(NAVY[idx])
    ORIG.mkdir(parents=True, exist_ok=True)
    (ORIG / ".gdignore").write_text("", encoding="utf-8")
    rs = np.random.RandomState(seed)
    n_plat = 0
    for c in d["chunks"]:
        live = ROOT / "art" / "arenas" / "snow" / "falls" / "play" / (str(c["id"]) + ".png")
        keep = ORIG / (str(c["id"]) + ".png")
        if not keep.exists():
            shutil.copyfile(live, keep)
        a = np.array(Image.open(keep).convert("RGBA"))
        h, w = a.shape[:2]
        x0c = int(c["x0"])
        for px, py, pw, ph in plats(ROOT / c["path"].replace("res://", "")):
            if pw < 160:  # the long ice shelves only (the short boards keep their own look)
                continue
            lx0, lx1 = int(px), int(px + pw)  # a chunk's platforms are chunk-local x (snow_play paints them with x0 = 0)
            ty = int(py - top)
            sw = bank[int(rs.randint(len(bank)))]
            ox, oy = int(rs.randint(0, 128)), int(rs.randint(0, 60))
            flip = bool(rs.rand() < 0.5)
            xs = np.arange(lx0 - 8, lx1 + 8)
            g = np.random.RandomState(seed * 1000 + int(px) + int(py) * 7)
            ph_ = g.rand(8) * 6.28
            f1 = np.sin(xs / 31.0 + ph_[0]) * 0.5 + np.sin(xs / 13.0 + ph_[1]) * 0.35 + np.sin(xs / 57.0 + ph_[2]) * 0.6
            # Run 44 A (NEXT 3: the lobes repeated at an even ~40 px): the lobe phase is frequency-modulated by two slow sines (local spacing ~20-75 px) and each lobe's
            # depth swells and shrinks with a third, so no two neighbours match
            per = 9.0 + 5.0 * g.rand()
            phi = xs / per + 1.1 * np.sin(xs / 23.0 + ph_[6]) + 0.6 * np.sin(xs / 61.0 + ph_[7])
            lobe = np.abs(np.sin(phi + ph_[3])) * (0.75 + 0.45 * np.sin(xs / 47.0 + ph_[2] * 1.3))
            depth = 20.0 + 7.0 * f1 + 6.0 * lobe
            edge = np.minimum(xs - (lx0 - 8), (lx1 + 8) - 1 - xs).astype(np.float32)
            taper = np.clip(edge / 12.0, 0.0, 1.0) ** 0.7
            depth = np.clip(depth * taper, 0, 34).astype(np.int32)
            for k, X in enumerate(xs):
                if not (0 <= X < w):
                    continue
                dep = int(depth[k])
                # snow lumps on top (art only, <= 3 px, never at the very ends)
                lump = int(np.clip(2.6 * (np.sin(X / 17.0 + ph_[4]) * 0.6 + np.sin(X / 41.0 + ph_[5]) * 0.7) + 1.6, 0.0, 5.0)) if lx0 + 8 < X < lx1 - 8 else 0
                if lump > 0:  # a drift humped over the lip: the old straight lip rows are overpainted so the hump is one mass (art only, the walk line stays y = ty)
                    for t in range(lump + 3):  # the art's lit lip starts 3 rows above the platform's collision top (ty)
                        Y = ty - 3 - lump + t
                        if 0 <= Y < h and (a[Y, X, 3] == 0 or t >= lump):
                            a[Y, X, :3] = NAVY[9] if t == 0 else (NAVY[8] if t < 2 else NAVY[7])
                            a[Y, X, 3] = 255
                for Y in range(ty + 3, min(h, ty + 3 + dep)):
                    sx = (X + ox) % 128
                    if flip:
                        sx = 127 - sx
                    sy = (Y - ty + oy) % 128
                    col = sw[sy, sx]
                    cur = a[Y, X]
                    teal = cur[3] > 0 and (int(cur[1]) - int(cur[0])) > 14  # the green-teal curtains stay
                    if teal:
                        continue
                    if cur[3] == 0 or Y < ty + 3 + 22:
                        a[Y, X, :3] = col
                        a[Y, X, 3] = 255
                # the lobe's underline: the last painted pixel is the darkest, the one above a lit rim
                Yb = ty + 3 + dep - 1
                if dep > 3 and 0 <= Yb < h and a[Yb, X, 3] > 0 and not ((int(a[Yb, X, 1]) - int(a[Yb, X, 0])) > 14):
                    a[Yb, X, :3] = NAVY[1]
                    if Yb - 1 >= ty + 4 and dep > 8:
                        a[Yb - 1, X, :3] = NAVY[2]
            n_plat += 1
        Image.fromarray(a).save(live, optimize=True)
    print("falls terraces: %d shelves" % n_plat)
    return 0


if __name__ == "__main__":
    sys.exit(main())
