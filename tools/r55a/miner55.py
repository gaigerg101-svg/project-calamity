"""Run 55 lane A (from ox55.py): the Trials' Gullet Miner (ranking 11: one 9-drawing spit clip for tell + strike + recovery). Below: the ox's original notes.
Run 55 lane A: the Trials' Ox Carrier (ranking 8: one 12-drawing "rear" clip for tell + strike, the recovery = the idle) on method (ii): a rig on
its ONE approved drawing (assets/enemies/gullet_miner idle 0: hind legs planted, fore legs, head, tail, body). Its legs are whole and usable: its own parts
(the bake-off: new parts do not beat a body's own usable parts). The slam (data/enemies/gullet_miner.json: tell 30 / active 8 / recover 46, unchanged):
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

SHIP = ROOT / "assets/enemies/gullet_miner"
SRC = HERE / "src" / "miner_idle_pad.png"
PAD = (12, 12)  # the rear swings the rump out of the 88 x 87 cell: the rig works on a padded canvas
CELL_P = (72, 72)
PROOF = ROOT / "proofs/r55/a/trials"
PARTS_C = [
    {"name": "legs", "keep_top": 2, "poly": [[13, 37.5], [34, 37.5], [34, 48], [13, 48]], "colours": "any", "pivot": [23, 38], "parent": None, "z": 0},
    {"name": "head", "poly": [[17, 1], [41, 1], [41, 25], [17, 25]], "colours": "any", "pivot": [27, 25], "parent": "body", "z": 3},
    {"name": "body", "poly": None, "pivot": [24, 38], "parent": None, "z": 1},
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
        j = json.loads((SHIP / "gullet_miner.json").read_text(encoding="utf-8"))
        cw, ch = j["cell"]
        cd = j["clips"]["idle"]
        cell = Image.open(SHIP / "gullet_miner.png").convert("RGBA").crop((0, cd["row"] * ch, cw, (cd["row"] + 1) * ch))
        can = Image.new("RGBA", CELL_P, (0, 0, 0, 0))
        can.alpha_composite(cell, PAD)
        can.save(SRC)


def padded(im: Image.Image) -> Image.Image:
    can = Image.new("RGBA", CELL_P, (0, 0, 0, 0))
    can.alpha_composite(im.convert("RGBA"), PAD)
    return can


def pose(body=0.0, bdx=0.0, bdy=0.0, head=0.0, legs=0.0, dust=0) -> dict:
    return {"body": {"rot": body, "dx": bdx, "dy": bdy}, "head": {"rot": head}, "legs": {"rot": legs, "dx": bdx * 0.3}, "_dust": dust}


GUARD = pose()
TELL = [pose(3, 0, 0, 8), pose(-3, -1, 0, -8, 2), pose(-6, -1, 1, -15, 3), pose(-9, -2, 1, -20, 4), pose(-10, -2, 1, -23, 4)]
TELL_H = [3, 4, 4, 4, 7]  # 22 (the Trials' short tell: the data's, unchanged)
STRIKE = [pose(4, 1, 0, 10), pose(10, 2, 0, 24), pose(9, 2, 1, 20)]
STRIKE_H = [3, 3, 4]  # 10
RECOVER = [pose(9, 2, 1, 21), pose(6, 1, 1, 12), pose(3, 1, 0, 4), pose(-1, 0, 0, -3), GUARD]
RECOVER_H = [6, 5, 5, 5, 5]  # 26


def bake(frames: list[dict], tag: str) -> list[Image.Image]:
    rig = {"source": str(SRC.relative_to(ROOT)).replace("\\", "/"), "keep_source_colours": True, "ground": 46 + PAD[1], "parts": PARTS, "frames": frames}
    res = bake55.bake(rig, PROOF / "work" / tag)
    return [im for im, _, _ in res]


# SECOND TAKE (03:30, the lead's "second takes"): at 1x the rig's spit never opened the mouth, and the Miner's own spit drawings do (the red
# open mouth, the drawn blob and spray): its weakest kept clip. Today they ran at 12 fps over all three states, so the blob and the spray landed
# in the RECOVERY, after the hitbox. The take: its OWN drawings re-cut by state (tell: the head turns, the grimace, the rear back with the mouth
# wide, held 7; strike: the blob leaves (5), the open mouth, the spray (7); recover: the open mouth held, the grimace, back to the face).
RECUT = {"tell": [(0, 3), (1, 4), (2, 4), (3, 4), (4, 7)], "attack": [(5, 4), (6, 3), (7, 3)], "recover": [(8, 8), (2, 6), (1, 6), (0, 6)]}


def recut() -> dict[str, list[Image.Image]]:
    j = json.loads((SHIP / "gullet_miner.json").read_text(encoding="utf-8"))
    cw, chh = j["cell"]
    row = j["clips"]["spit"]["row"]
    sheet = Image.open(SHIP / "gullet_miner.png").convert("RGBA")
    return {f"spit_{st}_r55": [padded(sheet.crop((i * cw, row * chh, (i + 1) * cw, (row + 1) * chh))) for i, _ in seq] for st, seq in RECUT.items()}


def main() -> None:
    ensure_src()
    ck.use_source_colours(SRC)
    assert sum(TELL_H) == 22 and sum(STRIKE_H) == 10 and sum(RECOVER_H) == 26
    if "--rig" in sys.argv:  # the first take (the rig), kept for the record
        clips = {"spit_tell_r55": bake(TELL, "ot"), "spit_attack_r55": bake(STRIKE, "oa"), "spit_recover_r55": bake(RECOVER, "or")}
        holds = {"spit_tell_r55": TELL_H, "spit_attack_r55": STRIKE_H, "spit_recover_r55": RECOVER_H}
    else:
        clips = recut()
        holds = {f"spit_{st}_r55": [h for _, h in seq] for st, seq in RECUT.items()}
    meta = {"spit_tell_r55": {"holds": holds["spit_tell_r55"], "fps": 10, "loop": False, "raw": True, "loop_from": len(holds["spit_tell_r55"]) - 1},
            "spit_attack_r55": {"holds": holds["spit_attack_r55"], "fps": 10, "loop": False, "raw": True},
            "spit_recover_r55": {"holds": holds["spit_recover_r55"], "fps": 10, "loop": False, "raw": True}}
    assert [sum(v["holds"]) for v in meta.values()] == [22, 10, 26]
    hc, hm, info = trials55.build("gullet_miner")
    clips.update({k: [padded(im) for im in v] for k, v in hc.items()})
    meta.update(hm)
    ck.contact_sheet(clips, PROOF / "gullet_miner_r55_3x.png", None, scale=3, holds={k: v["holds"] for k, v in meta.items()})
    if "--write" in sys.argv:
        j = json.loads((SHIP / "gullet_miner.json").read_text(encoding="utf-8"))
        out = SHIP / "gullet_miner_r55.png"
        from trim import trim_sheet
        xclips, xcell, xanchor = trim_sheet(clips, (j["anchor"][0] + PAD[0], j["anchor"][1] + PAD[1]))
        entry = ck.write_extra_sheet(out, xclips, xcell, xanchor, meta)
        entry["aliases"] = info["aliases"]
        entry["_about"] = "Run 55 lane A: tools/r55a/miner55.py (the spit: its own drawings re-cut by state, the second take) + trials55.py (hurt / death); loaded only while R55Scope.enemy_anim()"
        out.with_suffix(".json").write_text(json.dumps(entry, indent=1) + t.NL, encoding="utf-8", newline=t.NL)
        print("wrote", out, {k: len(v) for k, v in clips.items()})


if __name__ == "__main__":
    main()
