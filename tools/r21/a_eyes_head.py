#!/usr/bin/env python3
"""Run 21 lane A: the eye on the magic UP casts (magic_cast_l_up, magic_cast_r_up), where a_eyes_raised.py missed the face: the face is the
topmost face-colour (#b08d57) patch of 2-14 px whose centre lies within 5 px across of the hair's centre (his dark cloth / hair pixels in the
8 rows under the drawing's head top, the raised hand's columns left out). Eye = its middle column, its top row.

    python -I tools/r21/a_eyes_head.py [--dry] [--sheet=<png>] clip [clip ...]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[2]
SOCK = ROOT / "data" / "anim" / "hero_pl" / "sockets"
STRIPS = ROOT / "assets" / "approved" / "hero_pl"
FACE = np.array((0xB0, 0x8D, 0x57), np.uint8)
HAIR = [np.array(c, np.uint8) for c in ((0x4A, 0x4E, 0x5C), (0x2E, 0x27, 0x42))]


def eye_of(cell: np.ndarray, old: list[int]) -> list[int] | None:
    solid = cell[..., 3] == 255
    face = (cell[..., :3] == FACE).all(axis=2) & solid
    hair = np.zeros_like(solid)
    for c in HAIR:
        hair |= (cell[..., :3] == c).all(axis=2) & solid
    lbl, n = ndimage.label(face, structure=np.ones((3, 3)))
    pats = []
    for k in range(1, n + 1):
        ys, xs = np.nonzero(lbl == k)
        if 2 <= len(xs) <= 14:
            pats.append((float(xs.mean()), int(ys.min()), int(ys.max())))
    if not pats:
        return None
    hand = min(pats, key=lambda p: p[1])  # the raised hand: the topmost face-colour patch
    hy, hx = np.nonzero(hair)
    keep = np.abs(hx - hand[0]) > 4  # the raised arm's columns out
    hy, hx = hy[keep], hx[keep]
    if len(hy) == 0:
        return None
    top = int(hy.min())
    band = hy <= top + 8
    cx = float(hx[band].mean())
    cands = [p for p in pats if abs(p[0] - cx) <= 5 and p[1] >= top]
    if not cands:
        return None
    p = min(cands, key=lambda p: p[1])
    return [int(round(p[0])), p[1]]


def main() -> int:
    dry = "--dry" in sys.argv
    sheet = next((a.split("=", 1)[1] for a in sys.argv[1:] if a.startswith("--sheet=")), "")
    shots = []
    for c in [a for a in sys.argv[1:] if not a.startswith("--")]:
        sp = SOCK / f"{c}_sockets.json"
        d = json.loads(sp.read_text(encoding="utf-8"))
        cw, ch = d["cell_size"]
        for name, st in d["strips"].items():
            im = np.array(Image.open(STRIPS / (st.get("dir") or "") / f"{name}.png").convert("RGBA"))
            for dr in st["drawings"]:
                cell = im[:ch, dr["i"] * cw:(dr["i"] + 1) * cw]
                ne = eye_of(cell, dr.get("eye", [0, 0]))
                shots.append((c, cell.copy(), dr.get("eye", [0, 0]), ne or dr.get("eye", [0, 0])))
                if ne is not None:
                    dr["eye"] = ne
        print(c, [dr.get("eye") for st in d["strips"].values() for dr in st["drawings"]])
        if not dry:
            d["about_r21_eye"] = "Run 21 A: tools/r21/a_eyes_head.py (the eye on his face, not on the raised hand)"
            sp.write_text(json.dumps(d, indent=1), encoding="utf-8", newline="\n")
    if sheet:
        S, per = 4, 7
        cw = max(s[1].shape[1] for s in shots)
        ch = max(s[1].shape[0] for s in shots)
        img = Image.new("RGB", (per * cw * S, ((len(shots) + per - 1) // per) * ch * S), (40, 40, 52))
        dd = ImageDraw.Draw(img)
        for k, (c, cell, e, ne) in enumerate(shots):
            x0, y0 = (k % per) * cw * S, (k // per) * ch * S
            bg = Image.new("RGBA", (cell.shape[1], cell.shape[0]), (60, 60, 72, 255))
            bg.alpha_composite(Image.fromarray(cell, "RGBA"))
            img.paste(bg.convert("RGB").resize((cell.shape[1] * S, cell.shape[0] * S), Image.NEAREST), (x0, y0))
            for (x, y), col in ((e, (255, 60, 60)), (ne, (60, 255, 60))):
                dd.rectangle((x0 + x * S, y0 + y * S, x0 + x * S + S, y0 + y * S + S), outline=col, width=2)
        img.save(sheet)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
