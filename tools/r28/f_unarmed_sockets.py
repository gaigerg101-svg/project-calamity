"""Run 28 F (the final gate: r9_b2_wings, "no back socket on unarmed_*"): the empty-handed strips' sockets per drawing (cell px, facing
right), the rule of tools/paperdoll/sockets_masks.py without the region masks: back = the torso's rear edge at 30% of the body height
(searched from the centre of the 20-50% band), head = the top centre. Written as data/anim/hero_pl/sockets/unarmed_sockets_ext.json.
    python tools/r28/f_unarmed_sockets.py
"""
import json
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
CLIPS = ["unarmed_punch_1", "unarmed_punch_2", "unarmed_kick", "unarmed_air_kick"]


def sockets(a: np.ndarray) -> dict:
    ys, xs = np.where(a)
    if ys.size == 0:
        return {}
    y0, y1 = int(ys.min()), int(ys.max())
    bh = y1 - y0 + 1
    h, w = a.shape
    by = min(max(y0 + int(round(bh * 0.30)), y0), h - 1)
    band = [x for y in range(y0 + int(bh * 0.2), min(h, y0 + int(bh * 0.5) + 1)) for x in range(w) if a[y, x]]
    cx = int(round(sum(band) / len(band))) if band else (int(xs.min()) + int(xs.max())) // 2
    row = a[by]
    if not row[cx]:
        c = [x for x in range(w) if row[x]]
        cx = min(c, key=lambda x: abs(x - cx)) if c else cx
    bx = cx
    while bx - 1 >= 0 and row[bx - 1]:
        bx -= 1
    back = [bx + 1 if bx + 1 < w and row[bx + 1] else bx, by]
    top = [x for x in range(w) for y in range(y0, min(h, y0 + 3)) if a[y, x]]
    hx = int(round(sum(top) / len(top))) if top else cx
    col = [y for y in range(h) if a[y, hx]]
    head = [hx, min(col) + 1 if col else y0]
    return {"back": back, "head": head, "boots_px": 0, "feet_show": False}


def main() -> None:
    strips = {}
    for clip in CLIPS:
        meta = json.loads((ROOT / f"data/anim/hero_pl/{clip}.json").read_text(encoding="utf-8"))
        cw, ch = int(meta["cell"][0]), int(meta["cell"][1])
        img = np.array(Image.open(ROOT / f"assets/hero/unarmed/{clip}.png").convert("RGBA"))
        n = img.shape[1] // cw
        dr = []
        for i in range(n):
            s = sockets(img[0:ch, i * cw:(i + 1) * cw, 3] > 0)
            s["i"] = i
            dr.append(s)
        strips[f"hero/unarmed/{clip}"] = {"dir": "", "strip": f"res://assets/hero/unarmed/{clip}.png", "cell": [cw, ch], "drawings": dr}
    out = {"about": "Run 28 F: the empty-handed strips' sockets (tools/r28/f_unarmed_sockets.py); no mask (no dye regions on them yet)",
           "clip": "unarmed", "cell_size": [64, 64], "strips": strips}
    p = ROOT / "data/anim/hero_pl/sockets/unarmed_sockets_ext.json"
    p.write_text(json.dumps(out, indent=1), encoding="utf-8")
    print(p, {k: len(v["drawings"]) for k, v in strips.items()})


if __name__ == "__main__":
    main()
