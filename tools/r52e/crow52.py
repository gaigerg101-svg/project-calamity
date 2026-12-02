"""Run 52 lane E: the Rot Crow to Rimefang's standard: a rig (clipkit + bake52) cut from its OWN approved raised-wing drawing (R45 dive_tell drawing 3): wing (rotates down over the back), head, tail, body.
python tools/r52e/crow52.py [--write]      (run tools/r52e/cheap_pass.py forest rot_crow first: the base clips come from it)
  extra sheet (trimmed, the flier's anchor stays below the cell): idle_r45 8 x 4 (a slow hover beat), fly_r45 4 x 4 (the wing beat), dive_tell 7 = 38 (the wings rise from low to the top while the body rears back and the
  eye goes crimson, a 14-tick freeze), dive_strike 3 and dive_steep 3 (nose-down, wings swept back along the back, a flutter loop at 4-6 ticks), dive_recover 9 = 50 (a 12-tick pull-out end pose, then a slow wing-beat
  loop at 4), hurt_r45 4, death_r45 8 (it tumbles)
tell 38 / active 60 / recover 50, rect, knock unchanged (tests/r52_e_data_test.gd). Behind F2 WORLD > R52 FOREST ENEMIES (OFF).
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
sys.path.insert(0, str(HERE))
import clipkit as ck  # noqa: E402
import bake52  # noqa: E402
from trim import trim_sheet  # noqa: E402

SHEET = ROOT / "assets/enemies/forest/rot_crow/rot_crow_r45.png"
DST = ROOT / "assets/enemies_r52/forest/rot_crow"
WORK = ROOT / "proofs/r52/e/work/crow"
PROOF = ROOT / "proofs/r52/e/crow"
CELL = (160, 140)
ANCHOR = (72, 134)
RED = (0xff, 0x3b, 0x2f)


def rig(src_rel: str, frames: list[dict]) -> dict:
    return {
        "source": src_rel,
        "keep_source_colours": True,
        "parts": [
            {"name": "wing", "poly": [[40, 0], [96, 0], [96, 66], [84, 76], [70, 78], [50, 82], [40, 82]], "colours": "any", "pivot": [84, 70], "parent": "body", "z": 3},
            {"name": "head", "poly": [[90, 54], [122, 54], [122, 98], [100, 98], [90, 86]], "colours": "any", "pivot": [92, 76], "parent": "body", "z": 2},
            {"name": "tail", "poly": [[34, 92], [64, 92], [64, 122], [34, 122]], "colours": "any", "pivot": [62, 98], "parent": "body", "z": 0},
            {"name": "body", "poly": None, "pivot": [80, 90], "parent": None, "z": 1},
        ],
        "frames": frames,
    }


def fr(body=(0, 0, 0), wing=0, head=0, tail=0, eye=0.0) -> dict:
    return {"body": {"rot": body[0], "dx": body[1], "dy": body[2]}, "wing": {"rot": wing}, "head": {"rot": head}, "tail": {"rot": tail}, "_eye": eye}


IDLE = [fr(body=(0, 0, [0, 0, 1, 1, 1, 0, 0, 0][i]), wing=[4, -4, -14, -24, -14, -4, 4, 10][i], tail=[0, 2, 4, 6, 4, 2, 0, -2][i], head=[0, 0, 1, 2, 1, 0, 0, -1][i]) for i in range(8)]
IDLE_H = [4] * 8
FLY = [fr(body=(0, 0, dy), wing=w, tail=t) for dy, w, t in ((-2, 16, -3), (0, -8, 0), (2, -40, 4), (0, -16, 1))]
FLY_H = [4] * 4

TELL = [
    fr(body=(0, 0, 1), wing=-40, tail=4, eye=0.0),
    fr(body=(-2, 0, 1), wing=-26, tail=4, head=2, eye=0.1),
    fr(body=(-4, 0, 0), wing=-10, tail=3, head=3, eye=0.3),
    fr(body=(-6, 0, 0), wing=6, tail=2, head=4, eye=0.5),
    fr(body=(-8, 0, -1), wing=16, tail=1, head=5, eye=0.8),
    fr(body=(-9, 0, -1), wing=22, tail=0, head=6, eye=1.0),
    fr(body=(-10, 0, -2), wing=26, tail=-1, head=6, eye=1.0),
]
TELL_H = [4, 4, 4, 4, 4, 4, 14]
STRIKE = [  # the wing's world angle = body + wing: a dive keeps the wings swept back along the body, so the wing rotates back by the body's pitch and more
    fr(body=(32, 0, 0), wing=-84, tail=-8, head=-6, eye=1.0),
    fr(body=(34, 0, 0), wing=-90, tail=-10, head=-8, eye=1.0),
    fr(body=(33, 0, 0), wing=-86, tail=-9, head=-7, eye=1.0),
]
STRIKE_H = [4, 6, 6]
STEEP = [
    fr(body=(66, 0, 0), wing=-124, tail=-16, head=-12, eye=1.0),
    fr(body=(68, 0, 0), wing=-130, tail=-18, head=-14, eye=1.0),
    fr(body=(67, 0, 0), wing=-126, tail=-17, head=-13, eye=1.0),
]
RECOVER = [
    fr(body=(-8, 0, -2), wing=14, tail=2, head=3, eye=0.4),
    fr(body=(-6, 0, -1), wing=4, tail=1, head=2, eye=0.2),
    fr(body=(-4, 0, 0), wing=-6, tail=0, head=1, eye=0.1),
    fr(body=(-2, 0, 0), wing=-16, tail=-1),
    fr(body=(0, 0, 1), wing=-24, tail=-2),
    fr(body=(0, 0, 1), wing=-12, tail=0),
    fr(body=(0, 0, 0), wing=-2, tail=2),
    fr(body=(0, 0, 0), wing=8, tail=3),
    fr(body=(0, 0, 1), wing=-6, tail=1),
]
RECOVER_H = [12, 4, 4, 4, 4, 4, 4, 4, 4]  # 44 ticks, then the last 4 drawings loop to the 50
HURT = [
    fr(body=(-14, -3, -2), wing=24, tail=6, head=-10),
    fr(body=(-20, -4, -3), wing=30, tail=8, head=-14),
    fr(body=(-10, -2, -1), wing=14, tail=4, head=-6),
    fr(body=(-3, 0, 0), wing=4, tail=1, head=-2),
]
HURT_H = [4, 4, 4, 4]
HURT_B = [  # a blow from behind: the nose pitches down, the wings fling back, the tail streams ahead
    fr(body=(12, 3, -2), wing=-16, tail=-6, head=8),
    fr(body=(18, 4, -3), wing=-22, tail=-8, head=12),
    fr(body=(9, 2, -1), wing=-10, tail=-4, head=5),
    fr(body=(3, 0, 0), wing=-3, tail=-1, head=2),
]
DEATH = [
    fr(body=(-14, -3, -2), wing=24, tail=6, head=-10),
    fr(body=(6, -2, 0), wing=-6, tail=-4, head=-6),
    fr(body=(36, -1, 2), wing=-34, tail=-10, head=-10),
    fr(body=(70, 0, 5), wing=-46, tail=-12, head=-8),
    fr(body=(104, 1, 9), wing=-54, tail=-14, head=-6),
    fr(body=(134, 2, 13), wing=-58, tail=-16, head=-4),
    fr(body=(154, 2, 16), wing=-60, tail=-16, head=-2),
    fr(body=(162, 2, 18), wing=-62, tail=-16, head=0),
]
DEATH_H = [4] * 8


def main() -> None:
    write = "--write" in sys.argv
    src = ck.source_png(SHEET, CELL, 0, 3, CELL, (0, 0), WORK / "src.png")
    ck.use_source_colours(src)
    rel = str(src.relative_to(ROOT)).replace("\\", "/")
    groups = [("idle_r45", IDLE), ("fly_r45", FLY), ("dive_tell", TELL), ("dive_strike", STRIKE), ("dive_steep", STEEP), ("dive_recover", RECOVER), ("hurt_r45", HURT), ("hurt_back", HURT_B), ("death_r45", DEATH)]
    frames: list[dict] = []
    names: list[str] = []
    for nm, fl in groups:
        frames += fl
        names += [nm] * len(fl)
    baked = [Image.open(q).convert("RGBA") for q in bake52.bake(rig(rel, frames), WORK / "bake")]
    out: dict[str, list[Image.Image]] = {n: [] for n, _ in groups}
    for nm, im, p in zip(names, baked, frames):
        f = ck.Frame(im)
        if p["_eye"] > 0.05:  # the eye (a pink pixel pair) goes crimson as the dive builds
            f.recolour((0, 0, CELL[0], CELL[1]), lambda r, g, b: RED if (r > 200 and g < 190 and b < 200 and r > g + 40) else None)
        out[nm].append(f.done())
    hold_of = {"idle_r45": IDLE_H, "fly_r45": FLY_H, "dive_tell": TELL_H, "dive_strike": STRIKE_H, "dive_steep": STRIKE_H, "dive_recover": RECOVER_H, "hurt_r45": HURT_H, "hurt_back": HURT_H, "death_r45": DEATH_H}
    ck.contact_sheet(out, PROOF / "crow_r52_3x.png", PROOF / "crow_r52_sil_3x.png", scale=2, holds=hold_of)
    for nm, frs in out.items():
        print(nm, len(frs), "min neighbour diff %", round(min(ck.diff_pct(frs[i], frs[(i + 1) % len(frs)]) for i in range(len(frs) - (0 if nm in ("idle_r45", "fly_r45") else 1))), 1), "ticks", sum(hold_of[nm]))
    if write:
        j = json.loads((DST / "rot_crow.json").read_text(encoding="utf-8"))
        assert j.get("r52_bar") in ("cheap", "full"), "run tools/r52e/cheap_pass.py forest rot_crow first"
        xclips, xcell, xanchor = trim_sheet(out, ANCHOR, include_anchor=False)
        entry = ck.write_extra_sheet(DST / "rot_crow_r52.png", xclips, xcell, xanchor,
                                     {"idle_r45": {"holds": IDLE_H, "fps": 15, "loop": True, "raw": True, "loop_from": 0},
                                      "fly_r45": {"holds": FLY_H, "fps": 15, "loop": True, "raw": True, "loop_from": 0},
                                      "dive_tell": {"holds": TELL_H, "fps": 10, "loop": False, "raw": True},
                                      "dive_strike": {"holds": STRIKE_H, "fps": 10, "loop": True, "raw": True, "loop_from": 1},
                                      "dive_steep": {"holds": STRIKE_H, "fps": 10, "loop": True, "raw": True, "loop_from": 1},
                                      "dive_recover": {"holds": RECOVER_H, "fps": 10, "loop": False, "raw": True, "loop_from": 5},
                                      "hurt_r45": {"holds": HURT_H, "fps": 15, "loop": False},
                                      "hurt_back": {"holds": HURT_H, "fps": 15, "loop": False},
                                      "death_r45": {"holds": DEATH_H, "fps": 15, "loop": False}})
        j["extra"] = [entry]
        j["r52_bar"] = "full"
        j["air"] = True
        j["_about"] = "Run 52 lane E: tools/r52e/crow52.py: a flier (air); the redone clips are rig-baked on the crow's own raised-wing drawing, the base clips are the cheaper pass's."
        (DST / "rot_crow.json").write_text(json.dumps(j, indent=1) + "\n", encoding="utf-8", newline="\n")
        old = DST / "rot_crow_r45.png"
        for q in (old, DST / "rot_crow_r45.png.import"):
            if q.exists():
                q.unlink()
        print("wrote", DST)


if __name__ == "__main__":
    main()
