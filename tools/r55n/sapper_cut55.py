"""Run 55 lane N: the Wire Sapper's parts, cut from its ONE kept body (PixelLab N08 candidate 0, snapped onto the Wasteland trooper /
grenadier colours: tools/r55n/sapper_body_n08c0.png) + the input of the plate inpaint (GEN_PLAN_N N13) that paints the coat in where the pole lay.
python tools/r55n/sapper_cut55.py -> proofs/r55/n/work/sapper/{cut_*.png, in_n13_plate.png, mask_n13_plate.png, cuts_8x.png}
Parts: pole (the hooked trench pole, its whole length + the hook), head (helmet + gas mask), legs (the kicking boots), plate (coat + pack)."""
from __future__ import annotations

import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r52e"))
from bake52 import point_in_poly  # noqa: E402

SRC = ROOT / "tools/r55n/sapper_body_n08c0.png"
OUT = ROOT / "proofs/r55/n/work/sapper"
POLE_A, POLE_B, POLE_W = (6.5, 46.8), (49.0, 36.6), 1.9


def _strip(a: tuple[float, float], b: tuple[float, float], w: float) -> list[tuple[float, float]]:
    dx, dy = b[0] - a[0], b[1] - a[1]
    n = math.hypot(dx, dy)
    nx, ny = -dy / n * w, dx / n * w
    return [(a[0] + nx, a[1] + ny), (b[0] + nx, b[1] + ny), (b[0] - nx, b[1] - ny), (a[0] - nx, a[1] - ny)]


POLYS: dict[str, list[tuple[float, float]]] = {
    "hook": [(47, 33), (62, 33), (62, 43.5), (47, 43.5), (47, 38.5)],
    "pole": _strip(POLE_A, POLE_B, POLE_W),
    "head": [(30.5, 11), (48, 11), (48, 27.5), (37, 27.5), (30.5, 21)],
    "legs": [(-1, 35.5), (11.5, 35.5), (11.5, 46), (-1, 46)],
}
ORDER = ["hook", "pole", "head", "legs"]


def cut() -> dict[str, np.ndarray]:
    a = np.array(Image.open(SRC).convert("RGBA"))
    H, W = a.shape[:2]
    yy, xx = np.mgrid[0:H, 0:W]
    alpha = a[..., 3] > 0
    owner = np.full((H, W), "", dtype=object)
    for nm in ORDER:
        m = point_in_poly(xx + 0.5, yy + 0.5, POLYS[nm]) & alpha & (owner == "")
        owner[m] = nm
    owner[alpha & (owner == "")] = "plate"
    out = {}
    for nm in ORDER + ["plate"]:
        lay = np.zeros_like(a)
        lay[owner == nm] = a[owner == nm]
        out[nm] = lay
    pole = out["pole"].copy()
    m = out["hook"][..., 3] > 0
    pole[m] = out["hook"][m]
    out["pole"] = pole
    del out["hook"]
    return out


def dil(m: np.ndarray, n: int = 1) -> np.ndarray:
    b = m.copy()
    for _ in range(n):
        c = b.copy()
        c[1:] |= b[:-1]
        c[:-1] |= b[1:]
        c[:, 1:] |= b[:, :-1]
        c[:, :-1] |= b[:, 1:]
        b = c
    return b


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    L = cut()
    for nm, lay in L.items():
        Image.fromarray(lay).save(OUT / f"cut_{nm}.png")
    inp = L["plate"].copy()
    for nm in ("head", "legs"):
        m = L[nm][..., 3] > 0
        inp[m] = L[nm][m]
    yy, xx = np.mgrid[0:inp.shape[0], 0:inp.shape[1]]
    pole = L["pole"][..., 3] > 0
    # the strip of the pole that lay over the coat (x < 46): paint the coat in; the free pole and hook ahead of him stay empty
    mask = pole & (xx < 46) & (dil(inp[..., 3] > 0, 2))
    Image.fromarray(inp).save(OUT / "in_n13_plate.png")
    Image.fromarray((mask * 255).astype(np.uint8), "L").save(OUT / "mask_n13_plate.png")
    tint = {"pole": (255, 80, 80), "head": (90, 255, 140), "legs": (200, 90, 255), "plate": (200, 200, 200)}
    can = np.zeros(inp.shape, np.uint8)
    can[..., :3] = (36, 40, 52)
    can[..., 3] = 255
    for nm, c in tint.items():
        lay = L[nm]
        mm = lay[..., 3] > 0
        can[mm, :3] = (lay[mm, :3] * 0.45 + np.array(c) * 0.55).astype(np.uint8)
    Image.fromarray(can).resize((inp.shape[1] * 8, inp.shape[0] * 8), Image.NEAREST).save(OUT / "cuts_8x.png")
    print({k: int((v[..., 3] > 0).sum()) for k, v in L.items()}, "mask", int(mask.sum()))


if __name__ == "__main__":
    main()
