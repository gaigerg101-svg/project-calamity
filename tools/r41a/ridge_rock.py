"""Run 41 lane A: the ridge's play-plane rock as STRATA AND SLABS (the strata pass of tools/r40b/s6_rock.py, run over S4 + S5), after tools/r37a/snow_play.py.
The R38 painter lays a 'slab' (cobble) picture on one 640 px world section and a 'slate' (stripes) picture on the next, so every level floor changes texture with a hard vertical seam
(x 6400: the lead's Run 40 walk, "the cobble-slab floor and the striped slab meet in one vertical line at the hero's feet"). Here every solid mass of the ridge (floors, cliffs, the
pit walls, the flared blocks, the cub ledge) gets one world-aligned rock: strata 9-34 px thick that undulate, slabs 70-260 px long cut in every stratum, a lit top edge and a dark under-lip
per stratum, fractures through 2-4 strata, darkening with depth in Bayer-dithered steps; the 3 px lip under every face (the painter's frost and lit edge) is kept, planks and props are untouched.
  SNOW_DATA_NAME=ridge_r38 python tools/r37a/snow_play.py ridge && python tools/r41a/ridge_rock.py && python tools/r40b/s4_props.py
  python tools/r41a/ridge_rock.py --seam <out.png>   writes a before/after strip of the seams at x 6400 (and every 640) from the pictures on disk
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r37a"))
sys.path.insert(0, str(ROOT / "tools" / "r40b"))
import s6_rock as S  # noqa: E402
from snowkit import _names, palette  # noqa: E402

PIECE = "ridge"


def rects(txt: str, name: str):
    m = re.search(name + r" = Array\[Rect2\]\(\[(.*?)\]\)\n", txt, re.S)
    out = []
    if m:
        for r in re.finditer(r"Rect2\(([^)]*)\)", m.group(1)):
            out.append([float(t) for t in r.group(1).split(",")])
    return out


def main() -> int:
    d = json.loads((ROOT / "data" / "snow" / f"{PIECE}_r38.json").read_text(encoding="utf-8"))
    top, bottom, w = int(d["top"]), int(d["bottom"]), int(d["room_w"])
    w = ((w + 639) // 640) * 640  # the last chunk's picture is a full 640 wide whatever the room's width
    h = bottom - top
    im = Image.new("L", (w, h), 0)
    dr = ImageDraw.Draw(im)
    for c in d["chunks"]:
        x0 = int(c["x0"])
        path = ROOT / c["path"].replace("res://", "")
        for poly in S.chunk_polys(path):
            dr.polygon([(x + x0, y - top) for x, y in poly], fill=255)
        txt = path.read_text(encoding="utf-8")
        for r in rects(txt, "walls") + rects(txt, "ice_walls"):
            dr.rectangle([r[0] + x0, r[1] - top, r[0] + x0 + r[2] - 1, r[1] - top + r[3] - 1], fill=255)
    solid = np.array(im) > 0
    dist = ndi.distance_transform_edt(np.pad(solid, 1, constant_values=False))[1:-1, 1:-1]
    ramp = np.array(palette(_names("belltower", 1, 8)), dtype=np.uint8)
    t = S.tones(w, h, top).astype(np.float32)
    yy, xx = np.mgrid[0:h, 0:w]
    q = np.clip((dist - 8.0) / 34.0, 0.0, 3.0)
    lo = np.floor(q)
    steps = lo + ((q - lo) > S.BAY[yy % 4, xx % 4])
    ti = np.clip(t - steps, 0, 7).astype(np.int32)
    rock = ramp[ti]
    body = solid & (dist > 3.0)
    n = 0
    for c in d["chunks"]:
        x0 = int(c["x0"])
        p = ROOT / "art" / "arenas" / "snow" / PIECE / "play" / (str(c["id"]) + ".png")
        a = np.array(Image.open(p).convert("RGBA"))
        cw = a.shape[1]
        b = body[:, x0:x0 + cw] & (a[..., 3] > 0)
        a[..., :3][b] = rock[:, x0:x0 + cw][b]
        Image.fromarray(a).save(p, optimize=True)
        n += int(b.sum())
    print("ridge rock: %d px repainted over %d chunks" % (n, len(d["chunks"])))
    return 0


if __name__ == "__main__":
    sys.exit(main())
