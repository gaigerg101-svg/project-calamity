"""Run 54 lane E, part 2: the Votive Ram's charge gallop redone ON THE SAME RIG (tools/r52e/ram52.py: the same parts of the ONE approved drawing, RotSprite bakes, no redraw).
python tools/r54e/ram54.py [--write]
  charge_strike_r54  6 drawings at 2 ticks = a 12-tick stride, looped over the 56-tick charge (Run 52: 3 drawings at 4 ticks: stretched, gathered, mid): a rotary gallop:
                     suspension (stretched), the hind feet strike, gathered, the fore feet strike, mid push-off, reaching (the head bobs against the body)
The stride length (12 ticks) and the charge's ticks (tell 40 / active 56 / recover 70), rect and knock are the shipped contract (the hit is the body's hitbox: unchanged).
Writes assets/enemies_r52/snow/ram/ram_r54.png + ram_r54.json (loaded only with F2 WORLD > R54 ENEMY ATTACKS ON), proofs/r54/e/ram/charge_ticks_1x.png / _3x.png, ram_r54_3x.png.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "tools" / "r45m"))
sys.path.insert(0, str(ROOT / "tools" / "r52e"))
sys.path.insert(0, str(HERE))
import clipkit as ck  # noqa: E402
import bake52  # noqa: E402
import ram52  # noqa: E402
import cub54  # noqa: E402
from trim import trim_sheet  # noqa: E402

fr = ram52.fr
OUT = ROOT / "assets/enemies_r52/snow/ram"
WORK = ROOT / "proofs/r54/e/work/ram"
PROOF = ROOT / "proofs/r54/e/ram"

STRIKE54 = [
    fr(body=(-3, 3, -3), head=8, hn=(40, 0, 0), hf=(36, 0, 0), fn=(-42, 0, 0), ff=(-36, 0, 0)),    # 0 suspension: all four stretched (Run 52's drawing 0)
    fr(body=(-1, 2, -1), head=10, hn=(8, 0, 0), hf=(2, 0, 0), fn=(-30, 0, 0), ff=(-22, 0, 0)),     # 1 the hind feet strike the snow, the head starts down
    fr(body=(1, 1, 0), head=12, hn=(-28, 0, 0), hf=(-24, 0, 0), fn=(18, 0, 0), ff=(22, 0, 0)),     # 2 gathered under the body (Run 52's drawing 1)
    fr(body=(1, 1, -1), head=11, hn=(-8, 0, 0), hf=(-4, 0, 0), fn=(6, 0, 0), ff=(12, 0, 0)),       # 3 the fore feet strike, the hind push
    fr(body=(-1, 2, -2), head=10, hn=(20, 0, 0), hf=(16, 0, 0), fn=(-24, 0, 0), ff=(-18, 0, 0)),   # 4 mid push-off (Run 52's drawing 2)
    fr(body=(-2, 3, -3), head=9, hn=(32, 0, 0), hf=(28, 0, 0), fn=(-34, 0, 0), ff=(-28, 0, 0)),    # 5 reaching into the next suspension
]
STRIKE54_H = [2, 2, 2, 2, 2, 2]


def main() -> None:
    write = "--write" in sys.argv
    src = ck.source_png(ram52.SHIP / "ram.png", (96, 64), 0, 0, ram52.CELL, ram52.OFF, WORK / "src_idle_pad.png")
    ck.use_source_colours(src)
    srcim = Image.open(src).convert("RGBA")
    ground = int(np.where(np.array(srcim)[..., 3] > 0)[0].max())
    rel = str(src.relative_to(ROOT)).replace("\\", "/")
    baked = [Image.open(q).convert("RGBA") for q in bake52.bake(ram52.rig(rel, ground, STRIKE54), WORK / "bake")]
    out = {"charge_strike_r54": [ck.Frame(im).done() for im in baked]}
    holds = {"charge_strike_r54": STRIKE54_H}
    assert sum(STRIKE54_H) == 12, "the Run 52 stride: 12 ticks"
    ck.contact_sheet(out, PROOF / "ram_r54_3x.png", PROOF / "ram_r54_sil_3x.png", scale=3, holds=holds)
    frs = out["charge_strike_r54"]
    print("charge_strike_r54", len(frs), "drawings, min neighbour diff %", round(min(ck.diff_pct(frs[i], frs[(i + 1) % len(frs)]) for i in range(len(frs))), 1), "ticks/stride", sum(STRIKE54_H))
    xclips, xcell, xanchor = trim_sheet(out, ram52.ANCHOR)
    if write:
        entry = ck.write_extra_sheet(OUT / "ram_r54.png", xclips, xcell, xanchor,
                                     {"charge_strike_r54": {"holds": STRIKE54_H, "fps": 10, "loop": True, "raw": True, "loop_from": 0}})
        entry["_about"] = "Run 54 lane E: tools/r54e/ram54.py (the charge gallop redone on ram52's rig); loaded by EnemyArt only with F2 WORLD > R54 ENEMY ATTACKS ON (key |r54)"
        (OUT / "ram_r54.json").write_text(json.dumps(entry, indent=1) + "\n", encoding="utf-8", newline="\n")
        print("wrote", OUT / "ram_r54.png")
    os_, osh, osa = cub54.old_clip("charge_strike", OUT, "ram.json")
    n_loops = 56 // 12 + 1
    rows = [("R52", os_, (osh * n_loops)[:0] or osh, osa), ("R54", xclips["charge_strike_r54"], STRIKE54_H, tuple(xanchor))]
    # the 56-tick charge as played: the stride looped
    def looped(ims, hs, anc, label):
        seq_ims, seq_h = [], []
        t = 0
        while t < 56:
            for im, h in zip(ims, hs):
                if t >= 56:
                    break
                seq_ims.append(im)
                seq_h.append(min(h, 56 - t))
                t += h
        return (label, seq_ims, seq_h, anc)
    rows = [looped(os_, osh, osa, "R52"), looped(xclips["charge_strike_r54"], STRIKE54_H, tuple(xanchor), "R54")]
    cub54.per_tick(rows, PROOF / "charge_ticks_1x.png", 1, 28)
    cub54.per_tick(rows, PROOF / "charge_ticks_3x.png", 3, 14)


if __name__ == "__main__":
    main()
