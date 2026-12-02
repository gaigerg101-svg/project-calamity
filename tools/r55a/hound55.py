"""Run 55 lane A: the Trials' Bloat Hound (ranking 7: its tell a 6-drawing loop, its charge the walk-run cycle, no recovery: recover 0 is the data's)
on method (ii): a rig on its ONE approved drawing (assets/enemies/bloat_hound idle 0: hind leg, fore leg, head, the amber sac, tail, body); its own parts.
  charge_tell_r55    6 = 30: the head comes up (the other way first), it crouches low, the hind legs bunch, a fore paw scrapes, a freeze 11
  charge_attack_r55  6 x 2 = a 12-tick gallop stride looped over the charge: the sac bounces, the tail streams back
+ trials55's drawn hurt (91 c03) with the alias "hurt" (its sheet has none). It bursts on death (its own blast): no death drawing.
python tools/r55a/hound55.py [--write]"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
for d in ("tools/r45m", "tools/r52e"):
    sys.path.insert(0, str(ROOT / d))
sys.path.insert(0, str(HERE))
import clipkit as ck  # noqa: E402
import bake55  # noqa: E402
import trooper55 as t  # noqa: E402
import trials55  # noqa: E402

SHIP = ROOT / "assets/enemies/bloat_hound"
PROOF = ROOT / "proofs/r55/a/trials"
PAD = (8, 8)
CELL_P = (62, 48)
SRC = HERE / "src" / "hound_idle_pad.png"
PARTS_C = [
    {"name": "hind", "keep_top": 2, "poly": [[7, 21.5], [17.5, 21.5], [17.5, 32], [7, 32]], "colours": "any", "pivot": [13, 22], "parent": "body", "z": 0},
    {"name": "fore", "keep_top": 2, "poly": [[25.5, 21.5], [35, 21.5], [35, 32], [25.5, 32]], "colours": "any", "pivot": [30, 22], "parent": "body", "z": 0},
    {"name": "head", "poly": [[29, 0], [45, 0], [45, 14.5], [29, 14.5]], "colours": "any", "pivot": [31, 13], "parent": "body", "z": 3},
    {"name": "sac", "poly": [[16, 3], [29, 3], [29, 14.5], [16, 14.5]], "colours": "any", "pivot": [22, 14], "parent": "body", "z": 2},
    {"name": "tail", "poly": [[4, 8], [11.5, 8], [11.5, 18], [4, 18]], "colours": "any", "pivot": [10, 16], "parent": "body", "z": 1},
    {"name": "body", "poly": None, "pivot": [22, 21], "parent": None, "z": 1},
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
        can = Image.new("RGBA", CELL_P, (0, 0, 0, 0))
        can.alpha_composite(Image.open(HERE / "src" / "hound_idle.png").convert("RGBA"), PAD)
        can.save(SRC)


def pose(body=0.0, bdy=0.0, head=0.0, hind=0.0, fore=0.0, sac=0.0, sdy=0.0, tail=0.0) -> dict:
    return {"body": {"rot": body, "dy": bdy}, "head": {"rot": head}, "hind": {"rot": hind}, "fore": {"rot": fore}, "sac": {"rot": sac, "dy": sdy}, "tail": {"rot": tail}}


TELL = [pose(-3, -1, -8, 0, 0, 0, 0, -6), pose(2, 1, 6, 10, -4, 2, 0, 8), pose(4, 2, 10, 16, -28, 3, 0, 12), pose(5, 2, 12, 20, 6, 3, 1, 14),
        pose(6, 3, 14, 22, -26, 4, 1, 16), pose(6, 3, 15, 22, -26, 4, 1, 17)]
TELL_H = [3, 4, 4, 4, 11, 4]  # 30 (the tail (4, 5) loops when a first tell runs longer)
RUN = [pose(-3, -2, -4, 34, -34, -3, -1, -20), pose(-1, -1, 0, 8, -16, -1, 0, -16), pose(2, 0, 4, -26, 22, 2, 1, -12),
       pose(1, 0, 2, -12, 8, 1, 1, -14), pose(-2, -1, -2, 18, -24, -2, 0, -18), pose(-3, -2, -4, 30, -32, -3, -1, -22)]
RUN_H = [2, 2, 2, 2, 2, 2]  # a 12-tick stride, looped


def bake(frames: list[dict], tag: str) -> list[Image.Image]:
    rig = {"source": str(SRC.relative_to(ROOT)).replace("\\", "/"), "keep_source_colours": True, "ground": 31 + PAD[1], "parts": PARTS, "frames": frames}
    return [im for im, _, _ in bake55.bake(rig, PROOF / "work" / tag)]


def padded(im: Image.Image) -> Image.Image:
    can = Image.new("RGBA", CELL_P, (0, 0, 0, 0))
    can.alpha_composite(im.convert("RGBA"), PAD)
    return can


def main() -> None:
    ensure_src()
    ck.use_source_colours(SRC)
    clips = {"charge_tell_r55": bake(TELL, "ht"), "charge_attack_r55": bake(RUN, "hr")}
    meta = {"charge_tell_r55": {"holds": TELL_H, "fps": 10, "loop": False, "raw": True, "loop_from": 4},
            "charge_attack_r55": {"holds": RUN_H, "fps": 30, "loop": True, "raw": True, "loop_from": 0}}
    hc, hm, info = trials55.build("bloat_hound")
    clips.update({k: [padded(im) for im in v] for k, v in hc.items()})
    meta.update(hm)
    ck.contact_sheet(clips, PROOF / "bloat_hound_r55_3x.png", None, scale=4, holds={k: v["holds"] for k, v in meta.items()})
    if "--write" in sys.argv:
        from trim import trim_sheet
        j = json.loads((SHIP / "bloat_hound.json").read_text(encoding="utf-8"))
        xclips, xcell, xanchor = trim_sheet(clips, (j["anchor"][0] + PAD[0], j["anchor"][1] + PAD[1]))
        entry = ck.write_extra_sheet(SHIP / "bloat_hound_r55.png", xclips, xcell, xanchor, meta)
        entry["aliases"] = info["aliases"]
        entry["_about"] = "Run 55 lane A: tools/r55a/hound55.py (the charge's tell + gallop on its own rig) + trials55.py (drawn hurt); loaded only while R55Scope.enemy_anim()"
        (SHIP / "bloat_hound_r55.json").write_text(json.dumps(entry, indent=1) + t.NL, encoding="utf-8", newline=t.NL)
        print("wrote", SHIP / "bloat_hound_r55.png", xcell, xanchor)


if __name__ == "__main__":
    main()
