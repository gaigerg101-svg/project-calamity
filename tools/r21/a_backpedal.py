#!/usr/bin/env python3
"""Run 21 lane A (P2 polish): back-pedalling while aiming up, up-forward or down-forward. The audit (a_bow_audit --ctx=back) showed the
STANDING drawing of those bands sliding backward along the floor (only the forward band had a back-pedal). No new generations, the Run 13
method (tools/pixellab/r13_backpedal.py): the band's own chest and bow arms (its standing full-draw drawing, above the belt) on the
back-pedal's legs and coat (bow_run_aim_back, 16 drawings) below; the bow arm below the belt (down-forward) is kept from the band's
drawing in a box round its fist. Bow keys and the fist strip follow the chest; strides are the back-pedal's own.

    python -I tools/r21/a_backpedal.py        then: python tools/r21/a_bow_sockets.py bow_run_aim_back_up bow_run_aim_back_upfwd bow_run_aim_back_downfwd; an import
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "pixellab"))
import r12_clips as rc  # noqa: E402

CLIPS, STRIPS = rc.CLIPS, rc.STRIPS
BANDS = {"up": "bow_draw_up", "upfwd": "bow_draw_upfwd", "downfwd": "bow_draw_downfwd"}


def cells_of(strip: np.ndarray, w: int) -> list[np.ndarray]:
    return [strip[:, i * w:(i + 1) * w].copy() for i in range(strip.shape[1] // w)]


def row_centre(c: np.ndarray, y: int) -> float:
    xs = np.nonzero(c[y, :, 3] == 255)[0]
    return float(np.mean(xs)) if len(xs) else c.shape[1] / 2.0


def build(band: str, src: str) -> None:
    back_info = json.loads((CLIPS / "bow_run_aim_back.json").read_text(encoding="utf-8"))
    w, h = int(back_info["cell"][0]), int(back_info["cell"][1])
    legs = cells_of(np.array(Image.open(STRIPS / "bow_run_aim_back.png").convert("RGBA")), w)
    si = json.loads((CLIPS / f"{src}.json").read_text(encoding="utf-8"))
    sw = int(si["cell"][0])
    full_i = [i for i, k in enumerate(si["bow"]) if k.get("name") == "full"][0]
    up_cell = cells_of(np.array(Image.open(STRIPS / f"{src}.png").convert("RGBA")), sw)[full_i]
    fist_cell = cells_of(np.array(Image.open(STRIPS / "bow" / f"fist_{src}.png").convert("RGBA")), sw)[full_i]
    ox = int(back_info["anchor"][0]) - int(si["anchor"][0])  # the 96 px standing cell into the 80 px run cell, feet on feet
    oy = int(back_info["anchor"][1]) - int(si["anchor"][1])

    def place(c: np.ndarray) -> np.ndarray:
        out = np.zeros((h, w, 4), np.uint8)
        for y in range(c.shape[0]):
            Y = y + oy
            if 0 <= Y < h:
                for x0 in range(c.shape[1]):
                    X = x0 + ox
                    if 0 <= X < w:
                        out[Y, X] = c[y, x0]
        return out
    up = place(up_cell)
    fist = place(fist_cell)
    ys = np.nonzero(up[..., 3] == 255)[0]
    # the belt: the leather_dark belt row of the drawing, else 0.55 of its height from the top
    cut = int(ys.min() + 0.55 * (ys.max() - ys.min()))
    key = dict(si["bow"][full_i])
    fx, fy = int(key["x"]) + ox, int(key["y"]) + oy
    cells, fists, keys = [], [], []
    tops = [int(np.nonzero(l[..., 3] == 255)[0].min()) for l in legs]
    mean_top = float(np.mean(tops))
    # the chest over the hips of each drawing, smoothed round the loop (the raw hip centre jumps 4 px between two drawings: a chest pop)
    raw = [row_centre(l, cut + 2) - row_centre(up, cut + 2) for l in legs]
    nl = len(raw)
    dxs = [int(round((raw[(i - 1) % nl] + 2.0 * raw[i] + raw[(i + 1) % nl]) / 4.0)) for i in range(nl)]
    for i, l in enumerate(legs):
        bob = max(-1, min(1, int(round((tops[i] - mean_top) / 2.0))))
        dx = dxs[i]
        u = np.roll(np.roll(up, dx, axis=1), bob, axis=0)
        f = np.roll(np.roll(fist, dx, axis=1), bob, axis=0)
        c = l.copy()
        c[:cut + bob] = u[:cut + bob]
        # the bow arm below the belt (down-forward): the drawing's pixels in a box from the belt to the fist, forward of the hips
        if fy + bob >= cut + bob:
            hx = row_centre(l, cut + 2) + 4
            for y in range(cut + bob, min(h, fy + bob + 4)):
                for x in range(int(hx), w):
                    if u[y, x, 3] == 255 and abs(x - (fx + dx)) <= 14:
                        c[y, x] = u[y, x]
        cells.append(c)
        fists.append(f)
        k = dict(key)
        k.update({"frame": i, "name": f"aim_{i}", "x": fx + dx, "y": fy + bob})
        if k.get("back"):
            k["back"] = [int(k["back"][0]) + ox + dx, int(k["back"][1]) + oy + bob]
        keys.append(k)
    clip = f"bow_run_aim_back_{band}"
    Image.fromarray(np.concatenate(cells, axis=1), "RGBA").save(STRIPS / f"{clip}.png")
    Image.fromarray(np.concatenate(fists, axis=1), "RGBA").save(STRIPS / "bow" / f"fist_{clip}.png")
    info = dict(back_info)
    info["clip"] = clip
    info["bow"] = keys
    info["stride"] = rc.strides(cells, back=True)
    info["about"] = (f"Run 21 A: tools/r21/a_backpedal.py ({src}'s full-draw chest and bow arms above the belt row {cut}, "
                     "bow_run_aim_back's legs and coat below)")
    (CLIPS / f"{clip}.json").write_text(json.dumps(info, indent=1), encoding="utf-8")
    print(clip, "cut", cut, "fist", (fx, fy), "stride", info["stride"][:4])


def main() -> int:
    for band, src in BANDS.items():
        build(band, src)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
