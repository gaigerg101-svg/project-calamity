"""Run 55 lane N: the Rime Fencer's parts, cut from its ONE kept body (tools/r54e/fencer_body_r54.png, PixelLab candidate 6 of Run 54) and the
inputs of the PixelLab inpaint batches that complete them (docs/goal55/GEN_PLAN_N.md rows N01-N03).
python tools/r55n/fencer_cut55.py  -> proofs/r55/n/work/fencer/{cut_*.png, in_*.png, mask_*.png, cuts_8x.png}
Parts (source coordinates of the 64x64 body; the knee at the boot cuff, the elbow where the sleeve turns):
  upper_arm (pauldron + sleeve, shoulder -> elbow), forearm (elbow -> wrist), blade (hand + guard + rapier),
  front_thigh, front_shin (the boot), back_thigh, back_shin (the boot), hem (the cloak's lower panel between the legs), plate (the rest).
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r52e"))
from bake52 import point_in_poly  # noqa: E402

SRC = ROOT / "tools/r54e/fencer_body_r54.png"
OUT = ROOT / "proofs/r55/n/work/fencer"

# polygons in pixel-edge coordinates (a pixel x,y is inside when its centre x+0.5,y+0.5 is)
POLYS: dict[str, list[tuple[float, float]]] = {
    "blade": [(48, 16), (64, 16), (64, 44), (43, 44), (43, 39.5), (49.5, 39.5), (49.5, 34.5), (48.5, 34.5), (47.5, 32.5)],
    "forearm": [(38, 33.5), (49.5, 33.5), (49.5, 39.5), (38, 39.5)],
    "upper_arm": [(39.5, 21), (46, 21), (46, 33.5), (38, 33.5), (38, 29), (39.5, 28)],
    "front_shin": [(36, 49.5), (50, 49.5), (50, 62), (36, 62)],
    "front_thigh": [(33, 39.5), (49, 39.5), (49, 49.5), (37, 49.5), (34, 46)],
    "back_shin": [(4, 47), (14, 47), (19, 51), (21, 53), (21, 62), (4, 62)],
    "back_thigh": [(14, 39.5), (33, 39.5), (33, 44), (27, 45), (22, 52), (20, 53), (14, 47)],
    "hem": [(19, 44), (37, 44), (39, 50), (38, 58), (19, 58)],
}
ORDER = ["blade", "forearm", "upper_arm", "front_shin", "front_thigh", "back_shin", "back_thigh", "hem"]
# teal trouser / boot colours belong to the legs, the cloak's indigo to the hem (the hem polygon overlaps the thighs)
CLOAK = {(0x1F, 0x1D, 0x32), (0x0C, 0x11, 0x26)}


def cut() -> dict[str, np.ndarray]:
    a = np.array(Image.open(SRC).convert("RGBA"))
    H, W = a.shape[:2]
    yy, xx = np.mgrid[0:H, 0:W]
    owner = np.full((H, W), "", dtype=object)
    alpha = a[..., 3] > 0
    rgb = [tuple(int(v) for v in a[y, x, :3]) for y, x in zip(*np.where(alpha))]
    is_cloak = np.zeros((H, W), bool)
    for (y, x), c in zip(zip(*np.where(alpha)), rgb):
        is_cloak[y, x] = c in CLOAK
    is_back = np.zeros((H, W), bool)
    for (y, x), c in zip(zip(*np.where(alpha)), rgb):
        is_back[y, x] = c in CLOAK or c in {(0x34, 0x3A, 0x52), (0x2E, 0x31, 0x48)}
    # the hem first takes the cloak colours inside its polygon; then each limb its polygon
    m = point_in_poly(xx + 0.5, yy + 0.5, POLYS["hem"]) & alpha & is_cloak
    owner[m] = "hem"
    for nm in ORDER:
        if nm == "hem":
            continue
        m = point_in_poly(xx + 0.5, yy + 0.5, POLYS[nm]) & alpha & (owner == "")
        if nm == "back_thigh":  # the cloak's back column (indigo / slate) hangs beside the back thigh: it stays with the plate
            m &= ~is_back
        owner[m] = nm
    # the hem's own ink (outline, shadow) inside its polygon that no limb took
    m = point_in_poly(xx + 0.5, yy + 0.5, POLYS["hem"]) & alpha & (owner == "")
    owner[m] = "hem"
    owner[alpha & (owner == "")] = "plate"
    layers = {}
    for nm in ORDER + ["plate"]:
        lay = np.zeros_like(a)
        lay[owner == nm] = a[owner == nm]
        layers[nm] = lay
    return layers


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    L = cut()
    for nm, lay in L.items():
        Image.fromarray(lay).save(OUT / f"cut_{nm}.png")
    # a coloured map of the cut at 8x (each part its own tint) for the look
    tint = {"blade": (255, 80, 80), "forearm": (255, 160, 60), "upper_arm": (255, 230, 60), "front_shin": (80, 220, 120), "front_thigh": (60, 160, 255),
            "back_shin": (180, 90, 255), "back_thigh": (255, 90, 200), "hem": (120, 255, 255), "plate": (200, 200, 200)}
    can = np.zeros((64, 64, 4), np.uint8)
    can[..., :3] = (36, 40, 52)
    can[..., 3] = 255
    for nm, lay in L.items():
        m = lay[..., 3] > 0
        c = np.array(tint[nm])
        can[m, :3] = (lay[m, :3] * 0.45 + c * 0.55).astype(np.uint8)
    Image.fromarray(can).resize((512, 512), Image.NEAREST).save(OUT / "cuts_8x.png")
    print({k: int((v[..., 3] > 0).sum()) for k, v in L.items()})


if __name__ == "__main__":
    main()
