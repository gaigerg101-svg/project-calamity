"""Run 55 lane A (from lancer55.py): the Trials' Warded Pilgrim (ranking 13: one 9-drawing shove for tell + strike + recovery): shove 20 / 8 / 30, unchanged:
  shove_tell_r55 4 = 20 (a small step in, then it draws back, the hands to its chest, a freeze 11), shove_attack_r55 3 = 8 (it drives both hands
  forward, leaning in), shove_recover_r55 6 = 30 (the end pose, then it straightens). Below: the lancer's notes.
Run 55 lane A: the Trials' Thrall Lancer (ranking 14: coil 5 / lunge 9, the recovery reused the strike) on method (ii): a rig on its ONE approved
drawing (assets/enemies/thrall_lancer idle 0): the blade + hand, the plumed head, the cape, the legs, the body. Its own parts (whole, usable).
The lunge (data/enemies/thrall_lancer.json: tell 36 / active 12 / recover 54, unchanged), as the Trooper's (the same verb, ThrallLancer):
  lunge_tell_r55    7 = 36: it rises a little and the blade lifts (the other way first), then sinks back, the cape flaring, the blade levelled from
                    upright to straight at him, a freeze 11, a 1 px tremble
  lunge_attack_r55  3 = 12: the launch (smear), the full extension (smear), the extension as it travels
  lunge_recover_r55 9 = 54: the end pose 15 (the bait), then it draws the blade back upright and rises every ~5 ticks
python tools/r55a/lancer55.py [--write]"""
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

SHIP = ROOT / "assets/enemies/warded_pilgrim"
SRC = HERE / "src" / "wpilgrim_idle_pad.png"
PROOF = ROOT / "proofs/r55/a/trials"
PAD = (10, 8)
CELL_P = (80, 66)
PARTS_C = [
    {"name": "feet", "keep_top": 1, "poly": [[17, 47.5], [36, 47.5], [36, 52], [17, 52]], "colours": "any", "pivot": [27, 48], "parent": None, "z": 0},
    {"name": "head", "poly": [[19, 2], [39, 2], [39, 13.5], [19, 13.5]], "colours": "any", "pivot": [28, 13], "parent": "body", "z": 3},
    {"name": "blade", "keep_cols": 1, "poly": [[31.5, 13.5], [42, 13.5], [42, 30.5], [31.5, 30.5]], "colours": "any", "pivot": [32, 17], "parent": "body", "z": 4},
    {"name": "cape", "poly": [[15, 44], [16, 44], [16, 45], [15, 45]], "colours": "any", "pivot": [16, 44], "parent": "body", "z": 1},
    {"name": "body", "poly": None, "pivot": [28, 46], "parent": None, "z": 2},
]


def _sh(p: dict) -> dict:
    q = dict(p)
    if q.get("poly"):
        q["poly"] = [[x + PAD[0], y + PAD[1]] for x, y in q["poly"]]
    q["pivot"] = [q["pivot"][0] + PAD[0], q["pivot"][1] + PAD[1]]
    return q


PARTS = [_sh(p) for p in PARTS_C]
STEEL = [(0xf4, 0xee, 0xe0), (0xb5, 0xb4, 0xd0)]


def ensure_src() -> None:
    if not SRC.exists():
        idle = Image.open(HERE / "src" / "wpilgrim_idle.png").convert("RGBA")
        can = Image.new("RGBA", CELL_P, (0, 0, 0, 0))
        can.alpha_composite(idle, PAD)
        can.save(SRC)


def pose(lean=0.0, bdx=0.0, bdy=0.0, head=0.0, blade=0.0, bldx=0.0, cape=0.0, legs=0.0, smear=0) -> dict:
    return {"body": {"rot": lean, "dx": bdx, "dy": bdy}, "head": {"rot": head}, "blade": {"rot": blade, "dx": bldx}, "cape": {"rot": cape},
            "feet": {"rot": 0, "dx": bdx * 0.3}, "_smear": smear}


GUARD = pose()
TELL = [pose(3, 1, 0, 2, 4, 1), pose(-5, -1, 0, -3, -10, -2), pose(-9, -2, 1, -4, -16, -3), pose(-11, -2, 1, -4, -20, -3)]
TELL_H = [3, 3, 3, 11]  # 20 (the Trials' short tell, the data's)
STRIKE = [pose(8, 2, 1, 3, -2, 2, 0, 0, 1), pose(16, 4, 2, 6, 6, 4, 0, 0, 2), pose(15, 4, 2, 5, 5, 4)]
STRIKE_H = [3, 3, 2]  # 8
RECOVER = [pose(15, 4, 2, 5, 5, 4), pose(14, 4, 3, 5, 4, 3), pose(9, 3, 2, 3, 2, 2), pose(4, 1, 1, 1, 0, 1), pose(-1, 0, 0, -1, -2), GUARD]
RECOVER_H = [8, 6, 4, 4, 4, 4]  # 30


def smear(im: Image.Image, level: int) -> Image.Image:
    if not level:
        return im
    f = ck.Frame(im)
    a = np.array(im)[..., 3] > 0
    ys, xs = np.where(a[12 + PAD[1]:32 + PAD[1], :])
    tx = int(xs.max())
    ty = int(ys[xs.argmax()]) + 12 + PAD[1]
    n = 8 if level == 2 else 5
    for k in range(n):
        f.put(tx - 5 - k, ty, STEEL[0] if k < n // 2 else STEEL[1], under=True)
        if k < n - 3:
            f.put(tx - 6 - k, ty + 1, STEEL[1], under=True)
    return f.done()


def bake(frames: list[dict], tag: str) -> list[Image.Image]:
    rig = {"source": str(SRC.relative_to(ROOT)).replace("\\", "/"), "keep_source_colours": True, "ground": 51 + PAD[1], "parts": PARTS, "frames": frames}
    return [smear(im, int(p.get("_smear", 0))) for (im, _, _), p in zip(bake55.bake(rig, PROOF / "work" / tag), frames)]


def main() -> None:
    ensure_src()
    ck.use_source_colours(SRC)
    assert sum(TELL_H) == 20 and sum(STRIKE_H) == 8 and sum(RECOVER_H) == 30
    clips = {"shove_tell_r55": bake(TELL, "lt"), "shove_attack_r55": bake(STRIKE, "la"), "shove_recover_r55": bake(RECOVER, "lr")}
    meta = {"shove_tell_r55": {"holds": TELL_H, "fps": 10, "loop": False, "raw": True, "loop_from": 3},
            "shove_attack_r55": {"holds": STRIKE_H, "fps": 10, "loop": False, "raw": True},
            "shove_recover_r55": {"holds": RECOVER_H, "fps": 10, "loop": False, "raw": True}}
    ck.contact_sheet(clips, PROOF / "warded_pilgrim_r55_3x.png", None, scale=3, holds={k: v["holds"] for k, v in meta.items()})
    if "--write" in sys.argv:
        from trim import trim_sheet
        j = json.loads((SHIP / "warded_pilgrim.json").read_text(encoding="utf-8"))
        xclips, xcell, xanchor = trim_sheet(clips, (j["anchor"][0] + PAD[0], j["anchor"][1] + PAD[1]))
        entry = ck.write_extra_sheet(SHIP / "warded_pilgrim_r55.png", xclips, xcell, xanchor, meta)
        entry["_about"] = "Run 55 lane A: tools/r55a/wpilgrim55.py (the shove on its own rig); loaded only while R55Scope.enemy_anim()"
        (SHIP / "warded_pilgrim_r55.json").write_text(json.dumps(entry, indent=1) + t.NL, encoding="utf-8", newline=t.NL)
        print("wrote", SHIP / "warded_pilgrim_r55.png", xcell, xanchor)


if __name__ == "__main__":
    main()
