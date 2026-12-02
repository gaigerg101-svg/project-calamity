#!/usr/bin/env python3
"""Run 21 lane A: the EYE socket of the bow's UP band drawings. The eye finder (tools/r16d/eye_sockets.py) starts from the head socket, which on
the up band is the TOPMOST point of the drawing: his raised bow fist. So since Run 16 his eye light (and its trail) sat on his fist under the
bow when he aimed straight up. Here the face is found directly: the topmost face-colour patch off the raised fist and forearm; the eye = its middle
column, its top row (one lower when that row is a single pixel), as on every other drawing (bow_draw [51,33] on the patch 50..52 x 33..35).

    python -I tools/r21/a_up_eyes.py [--dry]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[2]
CLIPS = ROOT / "data" / "anim" / "hero_pl"
STRIPS = ROOT / "assets" / "approved" / "hero_pl"
FACE = (0xB0, 0x8D, 0x57)  # his face / hands colour on the PixelLab body
UP = ["bow_draw_up", "bow_loose_up", "bow_loose_up_r20", "bow_draw_up_air", "bow_loose_up_air", "bow_run_aim_up", "bow_run_aim_back_up"]


def face_eye(cell: np.ndarray, fist: tuple[int, int]) -> list[int] | None:
    """The face: the topmost patch (3-14 px) of the face colour (#b08d57) not on the raised fist / forearm and not above the fist."""
    m = (cell[..., :3] == np.array(FACE, np.uint8)).all(axis=2) & (cell[..., 3] == 255)
    m[:max(0, fist[1] + 8), max(0, fist[0] - 3):fist[0] + 4] = False  # the raised fist and forearm
    m[:max(0, fist[1])] = False
    lbl, n = ndimage.label(m, structure=np.ones((3, 3)))
    best = None
    for k in range(1, n + 1):
        ys, xs = np.nonzero(lbl == k)
        if not (3 <= len(xs) <= 14):
            continue
        if best is None or ys.min() < best[2]:
            top = int(ys.min())
            one = int((ys == top).sum()) == 1
            best = (int(round(float(xs.mean()))), top + (1 if one else 0), top)
    return [best[0], best[1]] if best else None


def main() -> int:
    dry = "--dry" in sys.argv
    for c in UP:
        jp = CLIPS / f"{c}.json"
        sp = CLIPS / "sockets" / f"{c}_sockets.json"
        if not jp.exists() or not sp.exists():
            print(c, "missing")
            continue
        info = json.loads(jp.read_text(encoding="utf-8"))
        w, h = int(info["cell"][0]), int(info["cell"][1])
        strip = np.array(Image.open(STRIPS / f"{c}.png").convert("RGBA"))
        socks = json.loads(sp.read_text(encoding="utf-8"))
        dr = socks["strips"][c]["drawings"]
        out = []
        for i, d in enumerate(dr):
            k = info["bow"][i] if i < len(info.get("bow", [])) else {}
            e = face_eye(strip[:h, i * w:(i + 1) * w], (int(k.get("x", -99)), int(k.get("y", -99))))
            if e is not None:
                d["eye"] = e
            out.append(d.get("eye"))
        print(c, out)
        if not dry:
            socks["about_r21_eye"] = "Run 21 A: tools/r21/a_up_eyes.py (the eye on his face, not on the raised bow fist)"
            sp.write_text(json.dumps(socks, indent=1), encoding="utf-8", newline="\n")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
