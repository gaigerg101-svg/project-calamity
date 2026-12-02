#!/usr/bin/env python3
"""r13_backpedal: the back-pedal drawings, Run 13 lane B. No new generations: a run cycle played backward IS a back-pedal (the planted boot travels forward under the body at ground speed).

    python -I tools/pixellab/r13_backpedal.py        (then: python tools/paperdoll/sockets_masks.py, and an import)

Why: measured on the Run 12 strips, magic_run_aim_back's planted boot moved BACKWARD in the cell (a forward run shown while going backward: a moonwalk), and
bow_run_aim_back's boots rocked about 10 px in place (a shuffle that no stride table can make cover 4 px a tick).
  magic_run_aim_back = its own drawings in reverse order (it keeps its leaned-back key and long stride)
  bow_run_aim_back   = the Run 12 chest and bow arms above the belt on the reversed magic legs and coat below (the bow's forward take streams its coat the wrong way); bow keys and the fist strip follow
Strides are re-measured from the boots with r12_clips.strides. Idempotent: a clip marked r13_reversed is left alone (the bow is always rebuilt).
"""
from __future__ import annotations

import io
import json
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import r12_clips as rc  # noqa: E402

CLIPS, STRIPS = rc.CLIPS, rc.STRIPS
REV = "4aa7d4b0"  ## the Run 12 bow back-pedal, source of the chest and arms
CUT = 50  ## the belt row in the bow's 80 px cell
PER_DRAWING = ("drawings", "holds", "feet_x", "front_foot_x", "tips", "bow")


def cells_of(strip: np.ndarray, w: int) -> list[np.ndarray]:
    return [strip[:, i * w:(i + 1) * w].copy() for i in range(strip.shape[1] // w)]


def reverse_keys(info: dict) -> None:
    for k in PER_DRAWING:
        if k in info:
            info[k] = list(reversed(info[k]))
    for i, b in enumerate(info.get("bow", [])):
        b["frame"] = i
    for i, d in enumerate(info["drawings"]):
        d["name"] = f"aim_{i}"
    for i, b in enumerate(info.get("bow", [])):
        b["name"] = f"aim_{i}"


def lean_of(y: int, waist: int) -> int:
    return 0 if y >= waist else (1 if y >= waist - 12 else 2)


def lean(c: np.ndarray, waist: int) -> np.ndarray:
    out = c.copy()
    for y in range(waist):
        n = lean_of(y, waist)
        if n:
            out[y] = 0
            out[y, :c.shape[1] - n] = c[y, n:]
    return out


def magic() -> None:
    clip = "magic_run_aim_back"
    jp = CLIPS / f"{clip}.json"
    info = json.loads(jp.read_text(encoding="utf-8"))
    if info.get("r13_reversed"):
        print(clip, "already reversed")
        return
    w = int(info["cell"][0])
    cells = list(reversed(cells_of(np.array(Image.open(STRIPS / f"{clip}.png").convert("RGBA")), w)))
    Image.fromarray(np.concatenate(cells, axis=1), "RGBA").save(STRIPS / f"{clip}.png")
    reverse_keys(info)
    info["stride"] = rc.strides(cells, back=True)
    info["r13_reversed"] = True
    jp.write_text(json.dumps(info, indent=1), encoding="utf-8")


def git_png(rev: str, path: str) -> np.ndarray:
    data = subprocess.run(["git", "show", f"{rev}:{path}"], cwd=rc.ROOT, capture_output=True, check=True).stdout
    return np.array(Image.open(io.BytesIO(data)).convert("RGBA"))


def row_centre(c: np.ndarray, y: int) -> float:
    return float(np.mean(np.nonzero(c[y, :, 3] == 255)[0]))


def bow() -> None:
    """The Run 12 chest and bow arms on the magic back-pedal's legs and coat: the bow's forward take has a coat streaming behind him, wrong when he moves that way."""
    clip = "bow_run_aim_back"
    old_info = json.loads(subprocess.run(["git", "show", f"{REV}:data/anim/hero_pl/{clip}.json"], cwd=rc.ROOT, capture_output=True, check=True).stdout)
    w, h = int(old_info["cell"][0]), int(old_info["cell"][1])
    old = cells_of(git_png(REV, f"assets/approved/hero_pl/{clip}.png"), w)
    old_fist = cells_of(git_png(REV, f"assets/approved/hero_pl/bow/fist_{clip}.png"), w)
    minfo = json.loads((CLIPS / "magic_run_aim_back.json").read_text(encoding="utf-8"))
    mw = int(minfo["cell"][0])
    mag = cells_of(np.array(Image.open(STRIPS / "magic_run_aim_back.png").convert("RGBA")), mw)
    ox, oy = int(old_info["anchor"][0]) - int(minfo["anchor"][0]), int(old_info["anchor"][1]) - int(minfo["anchor"][1])
    n = len(mag)
    legs = []
    for m in mag:
        c = np.zeros((h, w, 4), np.uint8)
        c[oy:oy + m.shape[0], ox:ox + mw] = m
        legs.append(c)
    picks = [old[0]] * n  # one chest under the aim: the take flickers between cap and bare hair
    fists = [old_fist[0]] * n
    dx = int(round(float(np.mean([row_centre(l, CUT) - row_centre(u, CUT - 1) for l, u in zip(legs, picks)]))))
    tops = [int(np.nonzero(l[..., 3] == 255)[0].min()) for l in legs]
    mean_top = float(np.mean(tops))
    cells, fist_out, keys = [], [], []
    bob = [max(-1, min(1, int(round((t - mean_top) / 2.0)))) for t in tops]  # the head rides the stride by 1 px: the magic clip's own 3 px would break the 48 +/- 2 body rule
    bottom = max(int(np.nonzero(l[..., 3] == 255)[0].max()) for l in legs)
    chest_top = int(np.nonzero(picks[0][..., 3] == 255)[0].min())
    drop = (bottom - chest_top + 1 + 1) - 49  # the tallest drawing (bob -1) comes out at 49 px
    for i in range(n):
        dy = bob[i] + drop
        up = np.roll(np.roll(picks[i], dx, axis=1), dy, axis=0)
        c = legs[i].copy()
        c[:CUT + dy] = 0
        top_rows = up[:CUT + dy]
        c[:CUT + dy] = top_rows
        cells.append(c)
        fist_out.append(np.roll(np.roll(fists[i], dx, axis=1), dy, axis=0))
        k = dict(old_info["bow"][0])
        k.update({"frame": i, "name": f"aim_{i}", "x": int(k["x"]) + dx, "y": int(k["y"]) + dy})
        if k.get("back"):
            k["back"] = [int(k["back"][0]) + dx, int(k["back"][1]) + dy]
        keys.append(k)
    Image.fromarray(np.concatenate(cells, axis=1), "RGBA").save(STRIPS / f"{clip}.png")
    Image.fromarray(np.concatenate(fist_out, axis=1), "RGBA").save(STRIPS / "bow" / f"fist_{clip}.png")
    info = {k: v for k, v in old_info.items()}
    info["drawings"] = [{"name": f"aim_{i}", "src": d["src"], "hold": 2} for i, d in enumerate(minfo["drawings"])]
    info["holds"] = [2] * n
    info["ticks"] = 2 * n
    info["feet_x"] = [round(float(v) + ox, 1) for v in minfo["feet_x"]]
    info["front_foot_x"] = [round(float(v) + ox, 1) for v in minfo["front_foot_x"]]
    info["bow"] = keys
    info["stride"] = rc.strides(cells, back=True)
    info["run_phase0"] = 0.0
    info["r13_reversed"] = True
    info["about"] = "Run 13 lane B: tools/pixellab/r13_backpedal.py (the Run 12 chest and bow arms above the belt, the reversed magic back-pedal's legs and coat below)"
    (CLIPS / f"{clip}.json").write_text(json.dumps(info, indent=1), encoding="utf-8")


if __name__ == "__main__":
    magic()
    bow()
