"""Run 55 lane N: the Rime Cantor's parts, cut from its ONE kept body (PixelLab N03 candidate 1: tools/r55n/cantor_body_n03c1.png) + the input
of the plate inpaint (GEN_PLAN_N N10) that paints the robe in behind the front sleeve and the back arm.
python tools/r55n/cantor_cut55.py -> proofs/r55/n/work/cantor/{cut_*.png, in_n10_plate.png, mask_n10_plate.png, cuts_8x.png}
Parts: crook (the staff, its hook and the gripping hand), lantern (hangs from the hook), front_arm (the wide sleeve, shoulder -> wrist),
back_arm (the hanging sleeve + the pale open hand), head (the hood), plate (the robe)."""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r52e"))
from bake52 import point_in_poly  # noqa: E402

SRC = ROOT / "tools/r55n/cantor_body_n03c1.png"
OUT = ROOT / "proofs/r55/n/work/cantor"
POLYS: dict[str, list[tuple[float, float]]] = {
    "lantern": [(52.5, 14), (61.5, 14), (61.5, 24), (52.5, 24)],
    "crook": [(46.5, 0), (60, 0), (60, 14), (52.5, 14), (52.5, 64), (46.5, 64), (46.5, 32), (43.5, 32), (43.5, 26), (46.5, 26)],
    "front_arm": [(37.5, 24), (43.5, 24), (43.5, 32), (46.5, 32), (46.5, 40), (37.5, 40)],
    "back_arm": [(17.5, 26), (27.5, 26), (27.5, 45), (17.5, 45)],
    "head": [(25.5, 2), (42.5, 2), (42.5, 19.5), (25.5, 19.5)],
}
ORDER = ["lantern", "crook", "front_arm", "back_arm", "head"]
# the warm flame baked in the kept body's lantern -> COLD at rest (gold means parry only: the lantern kindles gold only in the gold tell)
COLD = {(0xE5, 0xC4, 0x8D): (0x4A, 0x6B, 0x86), (0xD7, 0xC6, 0xA0): (0x55, 0x73, 0x89), (0x80, 0x81, 0x74): (0x3C, 0x4F, 0x64),
        (0x6E, 0x74, 0x66): (0x3C, 0x4F, 0x64), (0x62, 0x5E, 0x55): (0x2A, 0x3F, 0x58), (0xAD, 0xB1, 0xAC): (0x6B, 0x8F, 0xA4)}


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
    lan = out["lantern"].copy()
    for y, x in zip(*np.where(lan[..., 3] > 0)):
        c = tuple(int(v) for v in lan[y, x, :3])
        if c in COLD:
            lan[y, x, :3] = COLD[c]
    out["lantern_cold"] = lan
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
    # N10 input: the plate + the head (the arms, the crook and the lantern removed); mask = the sleeves' pixels over the robe, dilated 1
    inp = L["plate"].copy()
    m = L["head"][..., 3] > 0
    inp[m] = L["head"][m]
    a = np.array(Image.open(SRC).convert("RGBA"))[..., 3] > 0
    yy, xx = np.mgrid[0:64, 0:64]
    arms = (L["front_arm"][..., 3] > 0) | (L["back_arm"][..., 3] > 0) | ((L["crook"][..., 3] > 0) & (xx < 47))
    mask = dil(arms, 1) & ~(inp[..., 3] > 0)
    mask |= arms
    Image.fromarray(inp).save(OUT / "in_n10_plate.png")
    Image.fromarray((mask * 255).astype(np.uint8), "L").save(OUT / "mask_n10_plate.png")
    tint = {"crook": (255, 80, 80), "lantern": (255, 200, 60), "front_arm": (80, 200, 255), "back_arm": (200, 90, 255), "head": (90, 255, 140), "plate": (200, 200, 200)}
    can = np.zeros((64, 64, 4), np.uint8)
    can[..., :3] = (36, 40, 52)
    can[..., 3] = 255
    for nm, c in tint.items():
        lay = L[nm]
        mm = lay[..., 3] > 0
        can[mm, :3] = (lay[mm, :3] * 0.45 + np.array(c) * 0.55).astype(np.uint8)
    Image.fromarray(can).resize((512, 512), Image.NEAREST).save(OUT / "cuts_8x.png")
    print({k: int((v[..., 3] > 0).sum()) for k, v in L.items()}, "mask", int(mask.sum()))


if __name__ == "__main__":
    main()
