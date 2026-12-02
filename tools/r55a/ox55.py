"""Run 55 lane A: the Trials' Ox Carrier (ranking 8: one 12-drawing "rear" clip for tell + strike, the recovery = the idle) on method (ii): a rig on
its ONE approved drawing (assets/enemies/ox_carrier idle 0: hind legs planted, fore legs, head, tail, body). Its legs are whole and usable: its own parts
(the bake-off: new parts do not beat a body's own usable parts). The slam (data/enemies/ox_carrier.json: tell 30 / active 8 / recover 46, unchanged):
  slam_tell_r55    7 drawings = 30: the head dips (the other way first), the weight goes back, the front rears ~34 deg about the hind hip, freeze
  slam_attack_r55  3 = 8: the crash, the impact (dust clods), the stomp crouch
  slam_recover_r55 8 = 46: the end pose 14 (head low: the punish cue), an even rise, a head shake
python tools/r55a/ox55.py [--write]   (the sheet also carries trials55's hurt_r55 / collapse_r55: run that first)"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
for d in ("tools/r45m", "tools/r52e"):
    sys.path.insert(0, str(ROOT / d))
sys.path.insert(0, str(HERE))
import clipkit as ck  # noqa: E402
import bake55  # noqa: E402
import trooper55 as t  # noqa: E402
import mule55  # noqa: E402  (dress: the dust)
import trials55  # noqa: E402

SHIP = ROOT / "assets/enemies/ox_carrier"
SRC = HERE / "src" / "ox_idle_pad.png"
PAD = (16, 44)  # the rear swings the rump out of the 88 x 87 cell: the rig works on a padded canvas
CELL_P = (124, 134)
PROOF = ROOT / "proofs/r55/a/trials"
PARTS_C = [
    {"name": "hind", "keep_top": 3, "poly": [[8, 56], [28, 56], [28, 72], [8, 72]], "colours": "any", "pivot": [18, 57], "parent": None, "z": 1},
    {"name": "fore", "keep_top": 3, "poly": [[38, 56], [60, 56], [60, 72], [38, 72]], "colours": "any", "pivot": [48, 57], "parent": "body", "z": 1},
    {"name": "head", "keep_cols": 3, "poly": [[60, 14], [82, 14], [82, 50], [60, 50]], "colours": "any", "pivot": [61, 38], "parent": "body", "z": 3},
    {"name": "tail", "poly": [[2, 46], [10, 46], [10, 64], [2, 64]], "colours": "any", "pivot": [8, 47], "parent": "body", "z": 0},
    {"name": "body", "poly": None, "pivot": [20, 55], "parent": None, "z": 2},
]


def _sh(p: dict) -> dict:
    q = dict(p)
    if q.get("poly"):
        q["poly"] = [[x + PAD[0], y + PAD[1]] for x, y in q["poly"]]
    q["pivot"] = [q["pivot"][0] + PAD[0], q["pivot"][1] + PAD[1]]
    return q


PARTS = [_sh(p) for p in PARTS_C]


def ensure_src() -> None:
    if not SRC.exists():
        j = json.loads((SHIP / "ox_carrier.json").read_text(encoding="utf-8"))
        cw, ch = j["cell"]
        cd = j["clips"]["idle"]
        cell = Image.open(SHIP / "ox_carrier.png").convert("RGBA").crop((0, cd["row"] * ch, cw, (cd["row"] + 1) * ch))
        can = Image.new("RGBA", CELL_P, (0, 0, 0, 0))
        can.alpha_composite(cell, PAD)
        can.save(SRC)


def padded(im: Image.Image) -> Image.Image:
    can = Image.new("RGBA", CELL_P, (0, 0, 0, 0))
    can.alpha_composite(im.convert("RGBA"), PAD)
    return can


def pose(body=0.0, bdx=0.0, bdy=0.0, head=0.0, fore=0.0, hind=0.0, tail=0.0, dust=0) -> dict:
    return {"body": {"rot": body, "dx": bdx, "dy": bdy}, "head": {"rot": head}, "fore": {"rot": fore}, "hind": {"rot": hind, "dx": bdx * 0.3},
            "tail": {"rot": tail}, "_dust": dust}


GUARD = pose()
TELL = [pose(3, 0, 0, 8, -3), pose(1, -1, 0, 3, -2, 4, -6), pose(-14, -2, 0, -8, 30, 8, -12), pose(-28, -3, 0, -14, 52, 10, -16),
        pose(-42, -4, 0, -20, 70, 12, -20), pose(-52, -4, 0, -24, 80, 14, -24), pose(-54, -4, -1, -25, 82, 14, -26)]  # up on its hind legs (today's drawn rear stands ~60-70 deg)
TELL_H = [3, 4, 4, 4, 4, 8, 3]  # 30 (the tail (5, 6) loops when a first tell runs longer)
STRIKE = [pose(-20, -2, 0, -8, 30, 9, -12, dust=1), pose(6, 2, 2, 20, -8, -2, 10, dust=2), pose(5, 2, 3, 18, -10, -1, 8, dust=1)]
STRIKE_H = [3, 3, 2]  # 8
RECOVER = [pose(5, 2, 3, 20, -10, 0, 6), pose(5, 2, 3, 22, -10, 0, 4), pose(4, 1, 2, 14, -7), pose(3, 1, 1, 8, -4),
           pose(2, 0, 1, -6, -2), pose(1, 0, 0, 6, -1), pose(0, 0, 0, -3), GUARD]
RECOVER_H = [8, 6, 6, 6, 6, 5, 5, 4]  # 46


def bake(frames: list[dict], tag: str) -> list[Image.Image]:
    rig = {"source": str(SRC.relative_to(ROOT)).replace("\\", "/"), "keep_source_colours": True, "ground": 70 + PAD[1], "parts": PARTS, "frames": frames}
    res = bake55.bake(rig, PROOF / "work" / tag)
    return [mule55.dress(im, int(p.get("_dust", 0))) for (im, _, _), p in zip(res, frames)]


def main() -> None:
    ensure_src()
    ck.use_source_colours(SRC)
    assert sum(TELL_H) == 30 and sum(STRIKE_H) == 8 and sum(RECOVER_H) == 46
    clips = {"slam_tell_r55": bake(TELL, "ot"), "slam_attack_r55": bake(STRIKE, "oa"), "slam_recover_r55": bake(RECOVER, "or")}
    meta = {"slam_tell_r55": {"holds": TELL_H, "fps": 10, "loop": False, "raw": True, "loop_from": 5},
            "slam_attack_r55": {"holds": STRIKE_H, "fps": 10, "loop": False, "raw": True},
            "slam_recover_r55": {"holds": RECOVER_H, "fps": 10, "loop": False, "raw": True}}
    hc, hm, info = trials55.build("ox_carrier")
    clips.update({k: [padded(im) for im in v] for k, v in hc.items()})
    meta.update(hm)
    ck.contact_sheet(clips, PROOF / "ox_carrier_r55_3x.png", None, scale=3, holds={k: v["holds"] for k, v in meta.items()})
    if "--write" in sys.argv:
        j = json.loads((SHIP / "ox_carrier.json").read_text(encoding="utf-8"))
        out = SHIP / "ox_carrier_r55.png"
        from trim import trim_sheet
        xclips, xcell, xanchor = trim_sheet(clips, (j["anchor"][0] + PAD[0], j["anchor"][1] + PAD[1]))
        entry = ck.write_extra_sheet(out, xclips, xcell, xanchor, meta)
        entry["aliases"] = info["aliases"]
        entry["_about"] = "Run 55 lane A: tools/r55a/ox55.py (the slam on its own rig) + trials55.py (hurt / collapse); loaded only while R55Scope.enemy_anim()"
        out.with_suffix(".json").write_text(json.dumps(entry, indent=1) + t.NL, encoding="utf-8", newline=t.NL)
        print("wrote", out, {k: len(v) for k, v in clips.items()})


if __name__ == "__main__":
    main()
