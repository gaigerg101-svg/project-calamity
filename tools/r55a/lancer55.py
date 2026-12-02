"""Run 55 lane A: the Trials' Thrall Lancer (ranking 14: coil 5 / lunge 9, the recovery reused the strike) on method (ii): a rig on its ONE approved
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

SHIP = ROOT / "assets/enemies/thrall_lancer"
SRC = HERE / "src" / "lancer_idle_pad.png"
PROOF = ROOT / "proofs/r55/a/trials"
PAD = (10, 8)
CELL_P = (80, 64)
PARTS_C = [
    {"name": "legs", "keep_top": 2, "poly": [[23.5, 41.5], [35, 41.5], [35, 50], [23.5, 50]], "colours": "any", "pivot": [28, 42], "parent": None, "z": 0},
    {"name": "cape", "poly": [[8, 16.5], [23.5, 16.5], [23.5, 45], [8, 45]], "colours": "any", "pivot": [22, 18], "parent": "body", "z": 1},
    {"name": "head", "poly": [[21, 1], [36, 1], [36, 12.5], [21, 12.5]], "colours": "any", "pivot": [28, 12], "parent": "body", "z": 4},
    {"name": "blade", "keep_cols": 1, "poly": [[33.5, 11], [43, 11], [43, 23.5], [33.5, 23.5]], "colours": "any", "pivot": [35, 22], "parent": "body", "z": 5},
    {"name": "body", "poly": None, "pivot": [28, 42], "parent": None, "z": 2},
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
        idle = Image.open(HERE / "src" / "thrall_lancer_idle.png").convert("RGBA")
        can = Image.new("RGBA", CELL_P, (0, 0, 0, 0))
        can.alpha_composite(idle, PAD)
        can.save(SRC)


def pose(lean=0.0, bdx=0.0, bdy=0.0, head=0.0, blade=0.0, bldx=0.0, cape=0.0, legs=0.0, smear=0) -> dict:
    return {"body": {"rot": lean, "dx": bdx, "dy": bdy}, "head": {"rot": head}, "blade": {"rot": blade, "dx": bldx}, "cape": {"rot": cape},
            "legs": {"rot": legs, "dx": bdx * 0.4}, "_smear": smear}


GUARD = pose()
TELL = [pose(-2, 0, -1, -2, -10), pose(-5, -1, 0, -3, 15, -1, -4), pose(-8, -2, 1, -4, 35, -2, -8, 2), pose(-11, -3, 2, -4, 55, -3, -12, 3),
        pose(-13, -4, 3, -3, 72, -4, -15, 4), pose(-14, -4, 3, -2, 79, -4, -16, 4), pose(-14, -4, 4, -2, 79, -5, -16, 4)]  # the blade's world angle = lean + blade + ~25 (the drawing holds it tipped forward): level at him = 65 - lean
TELL_H = [3, 4, 4, 5, 5, 11, 4]  # 36
STRIKE = [pose(8, 4, 1, 4, 57, 2, -6, -4, 1), pose(16, 7, 2, 8, 49, 2, 8, -8, 2), pose(15, 7, 2, 7, 50, 2, 10, -8)]
STRIKE_H = [3, 3, 6]  # 12
RECOVER = [pose(15, 7, 2, 7, 50, 2, 10, -8), pose(14, 7, 3, 6, 51, 2, 11, -8), pose(11, 5, 2, 5, 45, 2, 8, -6), pose(7, 4, 2, 3, 35, 1, 5, -4),
           pose(4, 2, 1, 1, 22, 0, 2, -2), pose(1, 1, 1, 0, 10, 0, 0, -1), pose(-2, 0, 0, -1, 3), pose(-1, 0, 0, 0, 1), GUARD]
RECOVER_H = [8, 7, 5, 5, 5, 5, 5, 5, 9]  # 54


def smear(im: Image.Image, level: int) -> Image.Image:
    if not level:
        return im
    f = ck.Frame(im)
    a = np.array(im)[..., 3] > 0
    ys, xs = np.where(a[10 + PAD[1]:36 + PAD[1], :])
    tx = int(xs.max())
    ty = int(ys[xs.argmax()]) + 10 + PAD[1]
    n = 8 if level == 2 else 5
    for k in range(n):
        f.put(tx - 5 - k, ty, STEEL[0] if k < n // 2 else STEEL[1], under=True)
        if k < n - 3:
            f.put(tx - 6 - k, ty + 1, STEEL[1], under=True)
    return f.done()


def bake(frames: list[dict], tag: str) -> list[Image.Image]:
    rig = {"source": str(SRC.relative_to(ROOT)).replace("\\", "/"), "keep_source_colours": True, "ground": 49 + PAD[1], "parts": PARTS, "frames": frames}
    return [smear(im, int(p.get("_smear", 0))) for (im, _, _), p in zip(bake55.bake(rig, PROOF / "work" / tag), frames)]


def main() -> None:
    ensure_src()
    ck.use_source_colours(SRC)
    assert sum(TELL_H) == 36 and sum(STRIKE_H) == 12 and sum(RECOVER_H) == 54
    clips = {"lunge_tell_r55": bake(TELL, "lt"), "lunge_attack_r55": bake(STRIKE, "la"), "lunge_recover_r55": bake(RECOVER, "lr")}
    meta = {"lunge_tell_r55": {"holds": TELL_H, "fps": 10, "loop": False, "raw": True, "loop_from": 5},
            "lunge_attack_r55": {"holds": STRIKE_H, "fps": 10, "loop": False, "raw": True},
            "lunge_recover_r55": {"holds": RECOVER_H, "fps": 10, "loop": False, "raw": True}}
    ck.contact_sheet(clips, PROOF / "thrall_lancer_r55_3x.png", None, scale=3, holds={k: v["holds"] for k, v in meta.items()})
    if "--write" in sys.argv:
        from trim import trim_sheet
        j = json.loads((SHIP / "thrall_lancer.json").read_text(encoding="utf-8"))
        xclips, xcell, xanchor = trim_sheet(clips, (j["anchor"][0] + PAD[0], j["anchor"][1] + PAD[1]))
        entry = ck.write_extra_sheet(SHIP / "thrall_lancer_r55.png", xclips, xcell, xanchor, meta)
        entry["_about"] = "Run 55 lane A: tools/r55a/lancer55.py (the lunge on its own rig); loaded only while R55Scope.enemy_anim()"
        (SHIP / "thrall_lancer_r55.json").write_text(json.dumps(entry, indent=1) + t.NL, encoding="utf-8", newline=t.NL)
        print("wrote", SHIP / "thrall_lancer_r55.png", xcell, xanchor)


if __name__ == "__main__":
    main()
