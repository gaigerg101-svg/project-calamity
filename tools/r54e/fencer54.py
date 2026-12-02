"""Run 54 lane E, part 3: the Rime Fencer (docs/goal54/ENEMY_ATTACKS.md "Part 3 design"; data/enemies/r54/fencer_r54.json) on a rig, the Run 52 way:
ONE PixelLab body in our kept Snow style (create_image_pro_from_style, style = the pilgrim / warden / bell idle drawings; candidate 6 of 16, proofs/r54/e/fencer/),
cut into parts on pivots (head, back arm, forearm, rapier, front leg, back leg, body) and every clip baked by tools/r52e/bake52.py (RotSprite, no redraw, no boil).
python tools/r54e/fencer54.py [--write]
  base sheet  assets/enemies/fencer_r54/fencer_r54.png: idle 8 x 4 ticks, walk 8 x 4, hurt 4, death 6
  extra sheet fencer_atk_r54.png (holds, raw): thrust_tell 6 = 30, thrust_strike 3 = 6, thrust_recover 4 = 14, finisher_tell 7 = 30, finisher_strike 3 = 8,
              finisher_recover 8 = 40, sweep_tell 7 = 36, sweep_strike 3 = 10, sweep_recover 7 = 36 (the data's ticks; the game plays a last hold +1, so freezes are 11)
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
import clipkit as ck  # noqa: E402
import bake52  # noqa: E402
from trim import trim_sheet  # noqa: E402

SRC = ROOT / "tools/r54e/fencer_body_r54.png"   # the kept PixelLab body (candidate 6), cleaned: the neighbour's blade at the left edge erased, a tip on the rapier
OUT = ROOT / "assets/enemies/fencer_r54"
WORK = ROOT / "proofs/r54/e/work/fencer"
PROOF = ROOT / "proofs/r54/e/fencer"
CELL = (112, 84)
OFF = (24, 14)


def P(x: float, y: float) -> list[float]:
    return [x + OFF[0], y + OFF[1]]


def box(x0: float, y0: float, x1: float, y1: float) -> list[list[float]]:
    return [P(x0, y0), P(x1, y0), P(x1, y1), P(x0, y1)]


def rig(src_rel: str, ground: int, frames: list[dict]) -> dict:
    return {
        "source": src_rel,
        "keep_source_colours": True,
        "ground": ground,
        "parts": [
            {"name": "blade", "poly": box(48.5, 18, 66, 36.5), "colours": "any", "pivot": P(47, 35), "parent": "forearm", "z": 6, "islands": False},
            {"name": "forearm", "poly": [P(38, 27), P(48.5, 27), P(48.5, 39), P(38, 39)], "colours": "any", "pivot": P(42, 27), "parent": "body", "z": 5, "keep_top": 2},
            {"name": "back_arm", "poly": box(11, 1, 23, 20), "colours": "any", "pivot": P(22, 19), "parent": "body", "z": 0},
            {"name": "head", "poly": [P(27, 5), P(48, 5), P(48, 20), P(40, 20), P(40, 26), P(27, 26)], "colours": "any", "pivot": P(35, 26), "parent": "body", "z": 4},
            {"name": "front_leg", "keep_top": 3, "poly": box(34, 41, 51, 63), "colours": "any", "pivot": P(39, 42), "parent": None, "z": 2},
            {"name": "back_leg", "keep_top": 3, "poly": [P(1, 47), P(20, 41), P(33, 41), P(33, 63), P(1, 63)], "colours": "any", "pivot": P(28, 42), "parent": None, "z": 1},
            {"name": "body", "poly": None, "pivot": P(32, 40), "parent": None, "z": 3},
        ],
        "frames": frames,
    }


def fr(body=(0, 0, 0), head=0, back=0, arm=0, blade=0, fl=(0, 0, 0), bl=(0, 0, 0)) -> dict:
    """body = (rot, dx, dy) about the hips; arm = the forearm about the shoulder (+ = clockwise: the hand goes back / down), blade about the hand;
    fl / bl = the front / back leg (rot, dx, dy) about the hip; head / back = rot."""
    def t(v):
        return {"rot": v[0], "dx": v[1], "dy": v[2]}
    return {"body": t(body), "head": {"rot": head}, "back_arm": {"rot": back}, "forearm": {"rot": arm}, "blade": {"rot": blade}, "front_leg": t(fl), "back_leg": t(bl)}


IDLE = [fr(body=(0, 0, [0, 0, 1, 1, 1, 1, 0, 0][i]), head=[0, 0, 1, 1, 1, 0, 0, -1][i], back=[0, 2, 4, 5, 4, 2, 0, -2][i], blade=[0, 1, 2, 2, 1, 0, -1, -1][i]) for i in range(8)]
IDLE_H = [4] * 8
# the walk: a fencer's advance (front foot steps, back foot follows): the legs sweep a few degrees, the body bobs, the blade stays level
WALK = [fr(body=(0, [0, 1, 2, 1, 0, 1, 2, 1][i], [0, 1, 1, 0, 0, 1, 1, 0][i]), fl=([-6, -3, 0, 3, 6, 3, 0, -3][i], 0, [0, -1, -2, -1, 0, 0, 0, 0][i]),
           bl=([6, 3, 0, -3, -6, -3, 0, 3][i], 0, [0, 0, 0, 0, 0, -1, -2, -1][i]), back=[0, 1, 2, 1, 0, -1, -2, -1][i]) for i in range(8)]
WALK_H = [4] * 8

# the thrust: the blade is drawn BACK first (the body leans away, the hand goes back by the hip: the anticipation), then the lunge, the arm and blade level
THRUST_TELL = [
    fr(body=(-1, -1, 0), arm=6, blade=4, back=4, head=-1),
    fr(body=(-2, -2, 1), arm=14, blade=10, back=8, head=-2, fl=(-2, 0, 0)),
    fr(body=(-3, -3, 1), arm=22, blade=14, back=12, head=-3, fl=(-4, 0, 0), bl=(2, 0, 0)),
    fr(body=(-4, -4, 2), arm=28, blade=13, back=14, head=-3, fl=(-6, 0, 0), bl=(3, 0, 0)),
    fr(body=(-4, -4, 2), arm=30, blade=11, back=15, head=-4, fl=(-7, 0, 0), bl=(4, 0, 0)),
    fr(body=(-5, -5, 2), arm=32, blade=9, back=16, head=-4, fl=(-8, 0, 0), bl=(4, 0, 0)),      # the freeze: coiled, the hand back by the hip, the blade level at him
]
THRUST_TELL_H = [4, 4, 4, 4, 3, 11]
THRUST_STRIKE = [
    fr(body=(4, 6, 1), arm=-30, blade=71, back=-10, head=2, fl=(-14, 2, 0), bl=(10, 0, 0)),      # the lunge: the arm drives forward, the blade level
    fr(body=(6, 9, 1), arm=-42, blade=83, back=-16, head=3, fl=(-18, 3, 0), bl=(14, 0, 0)),      # full extension
    fr(body=(5, 8, 1), arm=-40, blade=81, back=-14, head=2, fl=(-17, 3, 0), bl=(13, 0, 0)),      # held at the reach
]
THRUST_STRIKE_H = [2, 2, 2]
THRUST_RECOVER = [
    fr(body=(3, 6, 1), arm=-26, blade=63, back=-8, head=1, fl=(-12, 2, 0), bl=(9, 0, 0)),
    fr(body=(2, 4, 0), arm=-14, blade=40, back=-4, head=1, fl=(-7, 1, 0), bl=(5, 0, 0)),
    fr(body=(1, 2, 0), arm=-6, blade=20, back=-1, fl=(-3, 0, 0), bl=(2, 0, 0)),
    fr(body=(0, 0, 0), arm=-1, blade=5),
]
THRUST_RECOVER_H = [4, 4, 3, 3]

# the finisher (GOLD): the blade is drawn far back over the back shoulder, the whole body winds the other way, then a long straight lunge
FIN_TELL = [
    fr(body=(-2, -2, 0), arm=10, blade=-4, back=6, head=-2),
    fr(body=(-4, -4, 1), arm=22, blade=-6, back=12, head=-3, fl=(-3, 0, 0), bl=(2, 0, 0)),
    fr(body=(-6, -6, 2), arm=36, blade=-8, back=16, head=-4, fl=(-6, 0, 0), bl=(4, 0, 0)),
    fr(body=(-8, -7, 3), arm=48, blade=-10, back=18, head=-5, fl=(-8, 0, 0), bl=(5, 0, 0)),
    fr(body=(-9, -8, 3), arm=56, blade=-14, back=20, head=-6, fl=(-9, 0, 0), bl=(6, 0, 0)),
    fr(body=(-10, -8, 3), arm=60, blade=-18, back=20, head=-6, fl=(-10, 0, 0), bl=(6, 0, 0)),
    fr(body=(-10, -9, 3), arm=62, blade=-21, back=21, head=-6, fl=(-10, 0, 0), bl=(7, 0, 0)),   # the freeze: wound back (a 62-degree forearm turn: more drags torso pixels), the blade level at him
]
FIN_TELL_H = [3, 3, 4, 4, 4, 1, 11]
FIN_STRIKE = [
    fr(body=(6, 8, 1), arm=-20, blade=61, back=-14, head=3, fl=(-16, 3, 0), bl=(14, 0, 0)),
    fr(body=(9, 12, 1), arm=-44, blade=85, back=-20, head=4, fl=(-22, 4, 0), bl=(18, 0, 0)),
    fr(body=(8, 12, 1), arm=-44, blade=85, back=-20, head=4, fl=(-22, 4, 0), bl=(18, 0, 0)),
]
FIN_STRIKE_H = [2, 3, 3]
FIN_RECOVER = [
    fr(body=(8, 11, 2), arm=-40, blade=84, back=-18, head=6, fl=(-20, 4, 0), bl=(16, 0, 0)),     # over-extended, the head drops: the punish window
    fr(body=(7, 10, 2), arm=-34, blade=76, back=-15, head=7, fl=(-18, 3, 0), bl=(14, 0, 0)),
    fr(body=(6, 8, 2), arm=-28, blade=64, back=-12, head=6, fl=(-15, 3, 0), bl=(12, 0, 0)),
    fr(body=(5, 6, 1), arm=-22, blade=52, back=-9, head=5, fl=(-12, 2, 0), bl=(9, 0, 0)),
    fr(body=(3, 4, 1), arm=-14, blade=36, back=-6, head=3, fl=(-8, 1, 0), bl=(6, 0, 0)),
    fr(body=(2, 2, 0), arm=-8, blade=20, back=-3, head=2, fl=(-4, 0, 0), bl=(3, 0, 0)),
    fr(body=(1, 1, 0), arm=-3, blade=8, back=-1, head=1, fl=(-2, 0, 0), bl=(1, 0, 0)),
    fr(body=(0, 0, 0)),
]
FIN_RECOVER_H = [11, 5, 4, 4, 4, 4, 4, 4]

# the sweep (red, LOW): it drops to one knee, the blade swings down and back, then a flat cut at the ankles
SWEEP_TELL = [
    fr(body=(2, 0, 1), arm=4, blade=8, head=2, fl=(-3, 0, 0), bl=(4, 0, 0)),
    fr(body=(3, -1, 2), arm=10, blade=18, head=3, fl=(-6, 0, 0), bl=(8, 0, 0)),
    fr(body=(4, -2, 3), arm=18, blade=30, head=4, fl=(-9, 0, 0), bl=(11, 0, 0)),
    fr(body=(5, -3, 4), arm=26, blade=40, head=5, fl=(-12, 0, 0), bl=(13, 0, 0)),
    fr(body=(5, -3, 5), arm=32, blade=46, head=5, fl=(-13, 0, 0), bl=(14, 0, 0)),
    fr(body=(6, -4, 6), arm=36, blade=50, head=6, fl=(-14, 0, 0), bl=(15, 0, 0)),
    fr(body=(6, -4, 6), arm=38, blade=52, head=6, fl=(-14, 0, 0), bl=(16, 0, 0)),             # the freeze: crouched low, the blade down behind the front knee
]
SWEEP_TELL_H = [4, 4, 4, 4, 5, 4, 11]
SWEEP_STRIKE = [
    fr(body=(6, 2, 6), arm=-10, blade=80, head=4, fl=(-16, 0, 0), bl=(16, 0, 0)),
    fr(body=(6, 6, 6), arm=-36, blade=106, head=3, fl=(-18, 1, 0), bl=(16, 0, 0)),
    fr(body=(6, 7, 6), arm=-44, blade=114, head=3, fl=(-18, 1, 0), bl=(16, 0, 0)),
]
SWEEP_STRIKE_H = [3, 4, 3]
SWEEP_RECOVER = [
    fr(body=(6, 6, 6), arm=-40, blade=108, head=4, fl=(-17, 1, 0), bl=(16, 0, 0)),
    fr(body=(5, 5, 5), arm=-32, blade=88, head=4, fl=(-14, 1, 0), bl=(13, 0, 0)),
    fr(body=(4, 4, 4), arm=-24, blade=66, head=3, fl=(-11, 0, 0), bl=(10, 0, 0)),
    fr(body=(3, 3, 3), arm=-16, blade=44, head=2, fl=(-8, 0, 0), bl=(7, 0, 0)),
    fr(body=(2, 2, 2), arm=-8, blade=24, head=1, fl=(-5, 0, 0), bl=(4, 0, 0)),
    fr(body=(1, 1, 1), arm=-3, blade=10, fl=(-2, 0, 0), bl=(2, 0, 0)),
    fr(body=(0, 0, 0)),
]
SWEEP_RECOVER_H = [11, 5, 4, 4, 4, 4, 4]

HURT = [
    fr(body=(-6, -3, 0), head=-8, back=10, arm=10, blade=6, fl=(4, 0, 0), bl=(-2, 0, 0)),
    fr(body=(-8, -4, 0), head=-11, back=14, arm=14, blade=8, fl=(5, 0, 0), bl=(-3, 0, 0)),
    fr(body=(-4, -2, 0), head=-5, back=6, arm=6, blade=4, fl=(2, 0, 0)),
    fr(body=(-1, 0, 0), head=-2, back=2, arm=2, blade=1),
]
HURT_H = [4, 4, 4, 4]
DEATH = [
    fr(body=(-8, -4, 0), head=-12, back=16, arm=16, blade=10, fl=(5, 0, 0)),
    fr(body=(-12, -6, 3), head=-14, back=24, arm=30, blade=24, fl=(4, 0, 0), bl=(4, 0, 0)),
    fr(body=(-14, -8, 6), head=-12, back=30, arm=46, blade=40, fl=(0, 0, 0), bl=(8, 0, 0)),
    fr(body=(-12, -9, 8), head=-6, back=34, arm=58, blade=56, fl=(-6, 0, 0), bl=(12, 0, 0)),
    fr(body=(-10, -9, 9), head=-2, back=36, arm=64, blade=66, fl=(-8, 0, 0), bl=(14, 0, 0)),
    fr(body=(-10, -9, 9), head=0, back=36, arm=66, blade=70, fl=(-8, 0, 0), bl=(14, 0, 0)),
]
DEATH_H = [4] * 6

THRUST2_TELL = THRUST_TELL[2:]   # the second thrust re-coils fast (tell 14): the last four drawings of the first one's pull-back
THRUST2_TELL_H = [3, 3, 4, 4]
ATTACK_CLIPS = [("thrust_tell", THRUST_TELL, THRUST_TELL_H), ("thrust2_tell", THRUST2_TELL, THRUST2_TELL_H), ("thrust_strike", THRUST_STRIKE, THRUST_STRIKE_H), ("thrust_recover", THRUST_RECOVER, THRUST_RECOVER_H),
                ("finisher_tell", FIN_TELL, FIN_TELL_H), ("finisher_strike", FIN_STRIKE, FIN_STRIKE_H), ("finisher_recover", FIN_RECOVER, FIN_RECOVER_H),
                ("sweep_tell", SWEEP_TELL, SWEEP_TELL_H), ("sweep_strike", SWEEP_STRIKE, SWEEP_STRIKE_H), ("sweep_recover", SWEEP_RECOVER, SWEEP_RECOVER_H),
                ("hurt", HURT, HURT_H), ("death", DEATH, DEATH_H)]
BASE_CLIPS = [("idle", IDLE, IDLE_H), ("walk", WALK, WALK_H)]
TICKS = {"thrust_tell": 30, "thrust2_tell": 14, "thrust_strike": 6, "thrust_recover": 14, "finisher_tell": 30, "finisher_strike": 8, "finisher_recover": 40,
         "sweep_tell": 36, "sweep_strike": 10, "sweep_recover": 36}


def source() -> Path:
    """The cleaned body on the work canvas (CELL, OFF): returns its repo-relative path."""
    im = Image.open(SRC).convert("RGBA")
    can = Image.new("RGBA", CELL, (0, 0, 0, 0))
    can.paste(im, OFF, im)
    p = WORK / "src_pad.png"
    p.parent.mkdir(parents=True, exist_ok=True)
    can.save(p)
    return p


def main() -> None:
    write = "--write" in sys.argv
    for nm, fl, h in ATTACK_CLIPS:
        assert len(fl) == len(h), nm
        if nm in TICKS:
            assert sum(h) == TICKS[nm], (nm, sum(h), TICKS[nm])
        assert max(h) <= 12, nm
    src = source()
    ck.use_source_colours(src)
    ground = int(np.where(np.array(Image.open(src))[..., 3] > 0)[0].max())
    groups = BASE_CLIPS + ATTACK_CLIPS
    frames: list[dict] = []
    names: list[str] = []
    for nm, fl, _h in groups:
        frames += fl
        names += [nm] * len(fl)
    rel = str(src.relative_to(ROOT)).replace("\\", "/")
    baked = [Image.open(q).convert("RGBA") for q in bake52.bake(rig(rel, ground, frames), WORK / "bake")]
    out: dict[str, list[Image.Image]] = {n: [] for n, _f, _h in groups}
    for nm, im in zip(names, baked):
        out[nm].append(ck.Frame(im).done())
    holds = {n: h for n, _f, h in groups}
    ck.contact_sheet(out, PROOF / "fencer_r54_3x.png", PROOF / "fencer_r54_sil_3x.png", scale=3, holds=holds)
    for nm, frs in out.items():
        print(f"{nm:18s} {len(frs)} drawings, ticks {sum(holds[nm])}, longest hold {max(holds[nm])}")
    if write:
        OUT.mkdir(parents=True, exist_ok=True)
        bclips, bcell, banchor = trim_sheet({k: out[k] for k, _f, _h in BASE_CLIPS}, (OFF[0] + 32, OFF[1] + 61))
        base = ck.write_extra_sheet(OUT / "fencer_r54.png", bclips, bcell, banchor, {"idle": {"holds": IDLE_H, "fps": 15, "loop": True, "raw": True},
                                                                                     "walk": {"holds": WALK_H, "fps": 15, "loop": True, "raw": True}})
        xclips, xcell, xanchor = trim_sheet({k: out[k] for k, _f, _h in ATTACK_CLIPS}, (OFF[0] + 32, OFF[1] + 61))
        extra = ck.write_extra_sheet(OUT / "fencer_atk_r54.png", xclips, xcell, xanchor,
                                     {k: {"holds": h, "fps": 10, "loop": False, "raw": True} for k, _f, h in ATTACK_CLIPS})
        js = {"cell": base["cell"], "anchor": base["anchor"], "clips": base["clips"], "extra": [extra],
              "_about": "Run 54 lane E part 3: tools/r54e/fencer54.py (the Rime Fencer on a rig; the body is PixelLab candidate 6, our Snow style)"}
        (OUT / "fencer_r54.json").write_text(json.dumps(js, indent=1) + "\n", encoding="utf-8", newline="\n")
        print("wrote", OUT)


if __name__ == "__main__":
    main()
