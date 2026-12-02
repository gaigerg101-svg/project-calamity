#!/usr/bin/env python3
"""Run 21 lane A: the EYE socket on drawings with a hand raised above the head (the magic up casts and beams, sword_up, the charge,
the rope hang...). tools/r16d/eye_sockets.py starts from the head socket = the TOPMOST point of the drawing: on these drawings that is a
raised hand, so his eye light sat on the hand. Here: the face-colour (#b08d57) patches of 3-14 px; when the eye sits on the topmost patch
and another patch lies 4-20 px lower within 14 px across (the face under the raised hand), the eye moves to that patch: its middle column,
its top row (+1 when that row is a single pixel), the rule of every other drawing (bow_draw [51,33] on 50..52 x 33..35).

    python -I tools/r21/a_eyes_raised.py [--dry] [--sheet=<png>] clip [clip ...]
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
FACE = (0xB0, 0x8D, 0x57)


def patches(cell: np.ndarray) -> list[tuple[int, int, int, int]]:
    m = (cell[..., :3] == np.array(FACE, np.uint8)).all(axis=2) & (cell[..., 3] == 255)
    lbl, n = ndimage.label(m, structure=np.ones((3, 3)))
    out = []
    for k in range(1, n + 1):
        ys, xs = np.nonzero(lbl == k)
        if 3 <= len(xs) <= 14:
            top = int(ys.min())
            one = int((ys == top).sum()) == 1
            out.append((int(round(float(xs.mean()))), top + (1 if one else 0), top, int(ys.max())))
    return sorted(out, key=lambda p: p[2])


def fix(cell: np.ndarray, eye: list[int]) -> list[int] | None:
    ps = patches(cell)
    if len(ps) < 2:
        return None
    hand = ps[0]
    if not (abs(eye[0] - hand[0]) <= 3 and hand[2] - 2 <= eye[1] <= hand[3] + 2):
        return None  # the eye is not on the topmost patch: leave it
    for p in ps[1:]:
        if 4 <= p[2] - hand[2] <= 20 and abs(p[0] - hand[0]) <= 14:
            return [p[0], p[1]]
    return None


def main() -> int:
    dry = "--dry" in sys.argv
    sheet = next((a.split("=", 1)[1] for a in sys.argv[1:] if a.startswith("--sheet=")), "")
    clips = [a for a in sys.argv[1:] if not a.startswith("--")]
    shots = []
    for c in clips:
        sp = SOCK / f"{c}_sockets.json"
        d = json.loads(sp.read_text(encoding="utf-8"))
        cw, ch = d["cell_size"]
        changed = 0
        for name, st in d["strips"].items():
            png = STRIPS / (st.get("dir") or "") / f"{name}.png"
            im = np.array(Image.open(png).convert("RGBA"))
            for dr in st["drawings"]:
                e = dr.get("eye")
                if not e:
                    continue
                cell = im[:ch, dr["i"] * cw:(dr["i"] + 1) * cw]
                ne = fix(cell, e)
                if ne is not None and ne != e:
                    if len(shots) < 48:
                        shots.append((c, cell.copy(), e, ne))
                    dr["eye"] = ne
                    changed += 1
        print(c, "moved", changed)
        if changed and not dry:
            d["about_r21_eye"] = "Run 21 A: tools/r21/a_eyes_raised.py (the eye on his face, not on the raised hand)"
            sp.write_text(json.dumps(d, indent=1), encoding="utf-8", newline="\n")
    if sheet and shots:
        S = 4
        cw = max(s[1].shape[1] for s in shots)
        ch = max(s[1].shape[0] for s in shots)
        per = 6
        img = Image.new("RGB", (per * cw * S, ((len(shots) + per - 1) // per) * (ch * S + 14)), (40, 40, 52))
        dd = ImageDraw.Draw(img)
        for k, (c, cell, e, ne) in enumerate(shots):
            x0, y0 = (k % per) * cw * S, (k // per) * (ch * S + 14)
            bg = Image.new("RGBA", (cell.shape[1], cell.shape[0]), (60, 60, 72, 255))
            bg.alpha_composite(Image.fromarray(cell, "RGBA"))
            img.paste(bg.convert("RGB").resize((cell.shape[1] * S, cell.shape[0] * S), Image.NEAREST), (x0, y0 + 14))
            for (x, y), col in ((e, (255, 60, 60)), (ne, (60, 255, 60))):
                dd.rectangle((x0 + x * S, y0 + 14 + y * S, x0 + x * S + S, y0 + 14 + y * S + S), outline=col, width=2)
            dd.text((x0 + 2, y0), c[:28], fill=(230, 230, 230))
        img.save(sheet)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
