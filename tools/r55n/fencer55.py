"""Run 55 lane N: the Rime Fencer re-rigged with JOINTED limbs (docs/goal54/ENEMY_ATTACKS.md "Part 3 design"; data/enemies/r54/fencer_r54.json).
Run 54 (tools/r54e/fencer54.py) cut the ONE kept body into seven parts with single-part legs and a single-part arm: the sweep could only crouch,
the walk slid and the finisher's wind-up turned the forearm across the torso. Here:
  * the parts: plate (torso + hood), head, back arm, UPPER ARM (pauldron + sleeve, shoulder -> elbow), FOREARM (elbow -> wrist), blade (hand +
    rapier), FRONT / BACK THIGH (hip -> knee), FRONT / BACK SHIN (the boots, knee -> sole), the cloak's HEM; cut by tools/r55n/fencer_cut55.py;
  * the plate behind the arm and the hips under the belt were painted in by PixelLab (inpaint, seed 5502: docs/goal55/GEN_PLAN_N.md N01), so the
    upper arm and the thighs turn without opening a hole; every part is a rigid drawing (nothing is redrawn between frames: no boil);
  * the bake is tools/r55n/bake55.py (bake52's RotSprite + snap + outline close, from layers); legs are posed by angle (FK from the hips).
python tools/r55n/fencer55.py [--write]
  writes (with --write) assets/enemies/fencer_r54/fencer_r54.png (idle, walk) + fencer_atk_r54.png (the attack clips, hurt, death) + fencer_r54.json:
  the paths Run 54 shipped, so the data, the script and the test keep reading the same files.
"""
from __future__ import annotations

import json
import math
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
from bake52 import point_in_poly  # noqa: E402
from bake55 import bake_layers, world_point  # noqa: E402
from fencer_cut55 import cut  # noqa: E402
from trim import trim_sheet  # noqa: E402

WORK = ROOT / "proofs/r55/n/work/fencer"
PLATE = ROOT / "tools/r55n/fencer_plate_n01.png"   # PixelLab inpaint N01 seed 5502 (kept): the body without its sword arm and legs, hips painted in
OUT = ROOT / "assets/enemies/fencer_r54"
PROOF = ROOT / "proofs/r55/n/fencer"
CELL = (128, 88)
OFF = (32, 18)
HEAD_POLY = [(27, 5), (48, 5), (48, 20), (40, 20), (40, 26), (27, 26)]
BACK_POLY = [(11, 1), (23, 1), (23, 20), (11, 20)]

# pivots in body coordinates (the 64x64 drawing)
PIV = {
    "plate": (32.0, 40.0), "hem": (28.0, 45.0), "head": (35.0, 26.0), "back_arm": (22.0, 19.0),
    "upper_arm": (42.0, 24.0), "forearm": (41.0, 35.0), "blade": (50.0, 37.0),
    "front_thigh": (37.0, 42.0), "front_shin": (44.0, 49.5), "back_thigh": (27.0, 42.0), "back_shin": (17.0, 50.0),
}
PARENT = {"hem": "plate", "head": "plate", "back_arm": "plate", "upper_arm": "plate", "forearm": "upper_arm", "blade": "forearm",
          "front_shin": "front_thigh", "back_shin": "back_thigh"}
Z = {"back_arm": -1, "plate": 0, "hem": 1, "back_shin": 2, "back_thigh": 3, "front_shin": 4, "front_thigh": 5, "head": 6, "upper_arm": 7,
     "forearm": 8, "blade": 9}


def layers() -> dict[str, np.ndarray]:
    """Every part as a full-cell RGBA layer (cell coordinates)."""
    L = cut()
    plate_src = np.array(Image.open(PLATE).convert("RGBA"))
    # the painted plate minus the hem's own pixels (the hem is its own part; where the paint covered the hem's top rows the paint stays)
    mask = np.array(Image.open(WORK / "mask_n01_plate.png").convert("L")) > 127
    hem = L["hem"][..., 3] > 0
    plate = plate_src.copy()
    plate[hem & ~mask] = 0
    H, W = plate.shape[:2]
    yy, xx = np.mgrid[0:H, 0:W]
    a = plate[..., 3] > 0
    head = point_in_poly(xx + 0.5, yy + 0.5, HEAD_POLY) & a
    back = point_in_poly(xx + 0.5, yy + 0.5, BACK_POLY) & a
    out_b: dict[str, np.ndarray] = {}
    for nm, m in (("head", head), ("back_arm", back)):
        lay = np.zeros_like(plate)
        lay[m] = plate[m]
        out_b[nm] = lay
    keep = np.zeros_like(a)
    keep |= head & (yy >= 22)          # the neck stays on the plate (a tipped head leaves no hole)
    keep |= back & (yy >= 17)          # the shoulder stays on the plate
    plate[(head | back) & ~keep] = 0
    out_b["plate"] = plate
    for nm in ("hem", "upper_arm", "forearm", "blade", "front_thigh", "front_shin", "back_thigh", "back_shin"):
        out_b[nm] = L[nm]
    out_b["kneel_legs"] = kneel_legs()
    out_b["key@hb"] = np.array(Image.open(ROOT / "tools/r55n/fencer_hurtback_n15c13.png").convert("RGBA"))   # N15 c13: struck in the back
    out_b["key@pa"] = np.array(Image.open(ROOT / "tools/r55n/fencer_parried_n23c1.png").convert("RGBA"))    # N23 c1: parried, the rapier knocked up
    for i in DIE_RUN:   # the death: N11's ordered fall, drawn whole (the lead, 00:40: "the same figure falling, in order")
        out_b["key@d%d" % i] = np.array(Image.open(ROOT / f"tools/r55n/fencer_die_n11c{i}.png").convert("RGBA"))
    out_b["key"] = np.zeros_like(plate)
    cell: dict[str, np.ndarray] = {}
    for nm, lay in out_b.items():
        c = np.zeros((CELL[1], CELL[0], 4), np.uint8)
        c[OFF[1]:OFF[1] + 64, OFF[0]:OFF[0] + 64] = lay
        cell[nm] = c
    return cell


KNEEL_SRC = ROOT / "tools/r55n/fencer_kneel_n02c1.png"   # PixelLab N02 candidate 1 (the lead, 23:40: ONE candidate's kneeling LEG PAIR as a rigid part set)
KNEEL_BELT = (30.0, 40.0)   # its belt's centre (the legs hang from here)
PURPLE = {(0x41, 0x49, 0x63), (0x34, 0x3A, 0x52), (0x3F, 0x41, 0x5D), (0x62, 0x62, 0x76), (0x27, 0x2D, 0x49), (0x2E, 0x31, 0x48), (0x51, 0x52, 0x73)}


def kneel_legs() -> np.ndarray:
    """N02 candidate 1 below its belt: the trousers, the boots and the hem between the knees; never its cloak or its sword hand (purple-greys) or its blade."""
    a = np.array(Image.open(KNEEL_SRC).convert("RGBA"))
    out = np.zeros_like(a)
    for y in range(40, 64):
        for x in range(0, 48):
            if a[y, x, 3] and tuple(int(v) for v in a[y, x, :3]) not in PURPLE:
                out[y, x] = a[y, x]
    return out


def P(p: tuple[float, float]) -> list[float]:
    return [p[0] + OFF[0], p[1] + OFF[1]]


DIE_RUN = [2, 3, 4, 6, 7, 11, 13, 14]
PARTS = ([{"name": n, "pivot": P(PIV[n]), "parent": PARENT.get(n), "z": Z[n]} for n in Z] + [{"name": "kneel_legs", "pivot": P(KNEEL_BELT), "parent": None, "z": 2}]
         + [{"name": "key", "pivot": P((32.0, 61.0)), "parent": None, "z": 20}])
USE_KNEEL_LEGS = True   # the drawn kneel leg pair in the sweep's low frames (False = the rig's own bent legs)


def _rot(p: tuple[float, float], piv: tuple[float, float], deg: float) -> tuple[float, float]:
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    return piv[0] + (p[0] - piv[0]) * c - (p[1] - piv[1]) * s, piv[1] + (p[0] - piv[0]) * s + (p[1] - piv[1]) * c


def pose(body=(0.0, 0.0, 0.0), head=0.0, back=0.0, ua=0.0, fa=0.0, bl=0.0, ft=0.0, fs=0.0, bt=0.0, bs=0.0, hem=0.0, hem_d=(0.0, 0.0),
         blade_d=(0.0, 0.0), ft_d=(0.0, 0.0), bt_d=(0.0, 0.0), lift=0, extra: dict | None = None, kl: bool = False) -> dict:
    """body = (rot, dx, dy) of the plate about the hips (+rot leans forward); ua / fa / bl = upper arm about the shoulder, forearm about the elbow,
    blade about the hand (+ = clockwise on screen: a hanging limb swings BACK, a forward-pointing one swings DOWN); ft / bt = a thigh about its
    hip (the hip follows the plate), fs / bs = a shin about its knee (relative to its thigh); ft_d / bt_d move a hip off the plate (a step)."""
    rot, dx, dy = body
    fr: dict = {"plate": {"rot": rot, "dx": dx, "dy": dy}, "head": {"rot": head}, "back_arm": {"rot": back}, "upper_arm": {"rot": ua},
                "forearm": {"rot": fa}, "blade": {"rot": bl, "dx": blade_d[0], "dy": blade_d[1]}, "hem": {"rot": hem, "dx": hem_d[0], "dy": hem_d[1]},
                "front_shin": {"rot": fs}, "back_shin": {"rot": bs}}
    for leg, r, d in (("front_thigh", ft, ft_d), ("back_thigh", bt, bt_d)):
        hip = PIV[leg]
        wx, wy = _rot(hip, PIV["plate"], rot)
        fr[leg] = {"rot": r, "dx": wx + dx - hip[0] + d[0], "dy": wy + dy - hip[1] + d[1]}
    if kl and USE_KNEEL_LEGS:
        for leg in ("front_thigh", "front_shin", "back_thigh", "back_shin", "hem"):
            fr[leg] = {**fr.get(leg, {}), "hide": True}
        bx, by = _rot((32.0, 39.5), PIV["plate"], rot)
        fr["kneel_legs"] = {"rot": 0.0, "dx": bx + dx - KNEEL_BELT[0], "dy": by + dy - KNEEL_BELT[1]}
    else:
        fr["kneel_legs"] = {"hide": True}
    if lift:
        fr["lift"] = lift
    if extra:
        fr.update(extra)
    return fr


def lerp(a: dict, b: dict, t: float) -> dict:
    return {k: (a[k] + (b[k] - a[k]) * t) if isinstance(a[k], (int, float)) and not isinstance(a[k], bool) else
            (a[k] if isinstance(a[k], bool) else tuple(x + (y - x) * t for x, y in zip(a[k], b[k]))) for k in a if k != "kl"}


def P_(**kw) -> dict:
    """A pose as keyword numbers (for in-betweens)."""
    base = {"body": (0.0, 0.0, 0.0), "head": 0.0, "back": 0.0, "ua": 0.0, "fa": 0.0, "bl": 0.0, "ft": 0.0, "fs": 0.0, "bt": 0.0, "bs": 0.0,
            "hem": 0.0, "hem_d": (0.0, 0.0), "blade_d": (0.0, 0.0), "ft_d": (0.0, 0.0), "bt_d": (0.0, 0.0)}
    base.update(kw)
    return base


def ease(t: float) -> float:
    return t * t * (3 - 2 * t)


def tween(a: dict, b: dict, ts: list[float]) -> list[dict]:
    return [lerp(a, b, ease(t)) for t in ts]


def F(d: dict) -> dict:
    if d.get("key"):
        fr = {p["name"]: {"hide": True} for p in PARTS}
        fr["key"] = {"img": d["key"]}
        return fr
    fr = pose(**{k: v for k, v in d.items() if k not in ("kl", "key")}, kl=bool(d.get("kl", False)))
    fr["key"] = {"hide": True}
    return fr


def KL(d: dict) -> dict:
    """The same pose on the drawn kneel legs."""
    return {**d, "kl": True}


REST = P_()
# --- idle: a fencer's breathing guard (the blade tip circles a little, the back hand floats, the hem sways)
IDLE = [P_(body=(0, 0, [0, 0, 1, 1, 1, 1, 0, 0][i]), head=[0, 0, 1, 1, 1, 0, 0, -1][i], back=[0, 2, 4, 5, 4, 2, 0, -2][i],
           bl=[0, 1, 2, 2, 1, 0, -1, -1][i], fa=[0, 1, 1, 0, -1, -1, 0, 0][i], hem=[0, 1, 2, 2, 1, 0, -1, -1][i],
           fs=[0, 0, 1, 1, 1, 1, 0, 0][i], bs=[0, 0, -1, -1, -1, -1, 0, 0][i]) for i in range(8)]
IDLE_H = [4] * 8
# --- walk: the fencer's advance; the front foot steps out (thigh up, shin folds, plants), the back foot follows (knee bends as it lifts)
WALK = []
for i in range(8):
    ph = i / 8.0 * 2 * math.pi
    s, c = math.sin(ph), math.cos(ph)
    WALK.append(P_(body=(1, 1 + 0.5 * s, abs(s) * 1.2), head=-1 * s, back=2 * c, bl=s, fa=0.5 * s,
                   ft=-9 * max(0.0, s) + 4 * max(0.0, -s), fs=10 * max(0.0, s), bt=8 * max(0.0, -s) - 3 * max(0.0, s), bs=14 * max(0.0, -s),
                   hem=3 * c))
WALK_H = [4] * 8

# --- the thrust: the hand draws back by the hip (the body leans away, the front knee loads), then the lunge: the front foot steps out, the back
#     leg straightens, the arm and the rapier go level at the hero
COIL = P_(body=(-5, -4, 2), head=-4, back=10, ua=50, fa=-117.5, bl=86.5, ft=6, fs=-10, bt=-6, bs=8, hem=4)   # the hand drawn BACK: the elbow behind the body line, the tip retreated and raised (not yet aimed)
LUNGE = P_(body=(7, 8, 1), head=3, back=-85, ua=-82, fa=70.5, bl=59.5, ft=-22, fs=22, bt=10, bs=-14, hem=-6, ft_d=(5, 0))
THRUST_TELL = tween(REST, COIL, [0.15, 0.33, 0.52, 0.7, 0.85, 0.95]) + [COIL]
THRUST_TELL_H = [4, 4, 4, 4, 4, 5, 11]   # 36 (Run 55 balance: the first-met tell 30 -> 36: a first-timer reads it at 22-34)
THRUST_STRIKE = [lerp(COIL, LUNGE, 0.55), LUNGE, lerp(LUNGE, P_(body=(6, 7, 1), head=2, back=-80, ua=-76, fa=69.5, bl=59.5, ft=-20, fs=20, bt=9, bs=-12,
                                                            hem=-5, ft_d=(5, 0)), 1.0)]
THRUST_STRIKE_H = [3, 2, 1]   # plays 2, 2, 2 (RULES_E E6: the first hold shows one tick short, the last one long)
THRUST_RECOVER = tween(THRUST_STRIKE[2], REST, [0.25, 0.55, 0.8, 1.0])
THRUST_RECOVER_H = [4, 4, 3, 3]
THRUST2_TELL = tween(REST, COIL, [0.3, 0.55, 0.8]) + [COIL]   # the re-chamber: the hand goes back again before the second lunge
THRUST2_TELL_H = [5, 5, 5, 9]   # 24 (Run 55 balance: the lead, 14 -> 24: a link a person can read)

# --- the finisher (GOLD): wound up FROM THE SHOULDER: the upper arm swings back and up, the elbow high behind the hood, the blade drawn back
#     over the far shoulder and levelled at him; the body turns away and sinks; then the longest lunge, over-extended (the punish window)
WIND = P_(body=(-9, -7, 3), head=-6, back=22, ua=140, fa=-123.5, bl=44.5, ft=8, fs=-14, bt=-8, bs=10, hem=8)
FIN_TELL = tween(REST, WIND, [0.12, 0.3, 0.5, 0.7, 0.86, 0.96]) + [WIND]
FIN_TELL_H = [3, 3, 4, 4, 4, 1, 11]
FIN_LUNGE = P_(body=(10, 12, 2), head=4, back=-92, ua=-90, fa=72.5, bl=59.5, ft=-28, fs=28, bt=14, bs=-18, hem=-9, ft_d=(8, 0))
FIN_STRIKE = [lerp(WIND, FIN_LUNGE, 0.5), FIN_LUNGE, FIN_LUNGE]
FIN_STRIKE_H = [3, 3, 2]   # plays 2, 3, 3
OVER = P_(body=(12, 12, 4), head=10, back=-84, ua=-77, fa=72.5, bl=66.5, ft=-30, fs=34, bt=14, bs=-16, hem=-8, ft_d=(8, 0))
FIN_RECOVER = [OVER] + tween(OVER, REST, [0.15, 0.3, 0.48, 0.64, 0.8, 0.92, 1.0])
FIN_RECOVER_H = [11, 5, 4, 4, 4, 4, 4, 4]

# --- the sweep (red, LOW): it drops to ONE KNEE (the back knee on the ground, the back shin flat behind, the front shin upright), the blade
#     swung back low behind the front knee; then a flat cut along the floor at the ankles
KNEEL = dict(body=(12, 3, 8), ft=-37, fs=36, bt=-41, bs=95, hem=-44, hem_d=(-2, -6), head=4, back=14)
# the coil: the blade drawn BACK behind the back leg, low (the anticipation goes the other way first); the cut: flat and forward at the ankles
SW_COIL = P_(ua=14, fa=107.5, bl=68.5, **{**KNEEL, "body": (6, 1, 8), "head": 2})   # the arm low and back, the tip resting on the floor behind him
SW_OUT = P_(ua=-15, fa=12, bl=62, **{**KNEEL, "body": (16, 6, 8), "head": 6, "back": -6})
SWEEP_TELL = tween(REST, SW_COIL, [0.12, 0.3, 0.5, 0.7]) + [KL(x) for x in tween(REST, SW_COIL, [0.86, 0.96])] + [KL(SW_COIL)]
SWEEP_TELL_H = [4, 4, 4, 4, 5, 4, 11]
SW_END = P_(ua=-20, fa=6, bl=62, **{**KNEEL, "body": (17, 7, 8), "head": 7, "back": -8})
SWEEP_STRIKE = [KL(lerp(SW_COIL, SW_OUT, 0.5)), KL(SW_OUT), KL(SW_END)]
SWEEP_STRIKE_H = [4, 4, 2]   # plays 3, 4, 3
SWEEP_RECOVER = [KL(SW_END), KL(lerp(SW_END, REST, 0.08))] + tween(SW_END, REST, [0.4, 0.6, 0.78, 0.92, 1.0])
SWEEP_RECOVER_H = [11, 5, 4, 4, 4, 4, 4]

# --- hurt: the blow knocks the hips back, the head snaps back, the knees give
HIT = P_(body=(-8, -4, 2), head=-12, back=20, ua=18, fa=8, bl=6, ft=8, fs=-6, bt=-8, bs=12, hem=6)
HURT = [lerp(REST, HIT, 0.7), HIT, lerp(HIT, REST, 0.5), lerp(HIT, REST, 0.85)]
HURT_H = [4, 4, 4, 4]
# hurt_back (IchorEnemy plays it for a blow from behind): the drawn lurch forward (N15 c13), then the rig eases back from a forward lean
FWD = P_(body=(8, 3, 2), head=8, back=-12, ua=-10, fa=12, bl=10, ft=-8, fs=10, bt=10, bs=-8, hem=-8)
HURT_BACK = [{"key": "hb"}, lerp(FWD, REST, 0.3), lerp(FWD, REST, 0.75)]
HURT_BACK_H = [6, 4, 4]
# parried (RimeFencer._show: the first 30 ticks of a stagger a parry caused): the drawn "thrown open" (N23 c1), then the rig reels on it
# Run 55 N (the Hall per tick, 03:55): the plate 2 px further forward (dx -5 -> -3) so the rear boot steps 7 -> 5 from the drawn parried key
# (was 7 -> 3: a 4 px slide on the join) and lands where the hurt's first drawing stands (5)
OPEN = P_(body=(-10, -3, 2), head=-14, back=24, ua=-60, fa=-30, bl=-20, ft=10, fs=-8, bt=-10, bs=14, hem=8)
OPEN2 = P_(body=(-8, -2, 2), head=-11, back=20, ua=-56, fa=-28, bl=-18, ft=8, fs=-6, bt=-8, bs=12, hem=6)
PARRIED = [{"key": "pa"}, OPEN, OPEN2, OPEN]
PARRIED_H = [10, 8, 6, 6]
# --- death: it reels back, the knees buckle to a kneel, the rapier drops, it topples forward onto its face (the body lies on the floor)
D1 = HIT
_KN = dict(ft=-37, fs=36, bt=-41, bs=95, hem=-40, hem_d=(-2, -6))
D2 = P_(body=(4, 1, 8), head=12, back=-50, ua=10, fa=60, bl=45, **_KN)                               # the knees give: down on one knee, arms dropping
D3 = P_(body=(22, 3, 8), head=18, back=-100, ua=20, fa=60, bl=45, **_KN)                             # slumps on the rapier, its tip on the floor
D4 = P_(body=(50, 6, 9), head=20, back=-140, ua=30, fa=40, bl=104, blade_d=(2, 4), **{**_KN, "hem": -60})   # the blade falls flat, it topples
D5 = P_(body=(82, 9, 10), head=10, back=-165, ua=40, fa=20, bl=87, blade_d=(4, 8), **{**_KN, "ft": -50, "fs": 40, "hem": -80})  # face down
D6 = P_(body=(86, 9, 10), head=4, back=-170, ua=42, fa=18, bl=85, blade_d=(4, 8), **{**_KN, "ft": -52, "fs": 38, "hem": -84})   # settles
DEATH_RIG = [D1, D2, D3, D4, D5, D6]   # Run 55 first slice: the rig's fall (kept for the comparison: USE_DRAWN_DEATH = False)
USE_DRAWN_DEATH = True
DEATH = [{"key": f"d{i}"} for i in DIE_RUN] if USE_DRAWN_DEATH else DEATH_RIG
DEATH_H = [4, 4, 3, 4, 4, 4, 4, 8] if USE_DRAWN_DEATH else [4, 5, 5, 4, 4, 8]

ATTACK_CLIPS = [("thrust_tell", THRUST_TELL, THRUST_TELL_H), ("thrust2_tell", THRUST2_TELL, THRUST2_TELL_H), ("thrust_strike", THRUST_STRIKE, THRUST_STRIKE_H),
                ("thrust_recover", THRUST_RECOVER, THRUST_RECOVER_H), ("finisher_tell", FIN_TELL, FIN_TELL_H), ("finisher_strike", FIN_STRIKE, FIN_STRIKE_H),
                ("finisher_recover", FIN_RECOVER, FIN_RECOVER_H), ("sweep_tell", SWEEP_TELL, SWEEP_TELL_H), ("sweep_strike", SWEEP_STRIKE, SWEEP_STRIKE_H),
                ("sweep_recover", SWEEP_RECOVER, SWEEP_RECOVER_H), ("hurt", HURT, HURT_H), ("hurt_back", HURT_BACK, HURT_BACK_H), ("parried", PARRIED, PARRIED_H), ("death", DEATH, DEATH_H)]
BASE_CLIPS = [("idle", IDLE, IDLE_H), ("walk", WALK, WALK_H)]
TICKS = {"thrust_tell": 36, "thrust2_tell": 24, "thrust_strike": 6, "thrust_recover": 14, "finisher_tell": 30, "finisher_strike": 8, "finisher_recover": 40,
         "sweep_tell": 36, "sweep_strike": 10, "sweep_recover": 36}
GROUND = OFF[1] + 61


# --- the smears (the brief: "strike 2-3 with a smear"; the lead, 23:40: the thin dark rapier vanished on the snow in every strike). Baked in the
#     crimson ramp, so Run 54's gold swap (EnemyArt.r54_gold_tex: ff3b2f / ff5a5a / e0314a -> parry gold) turns the finisher's smear gold.
HOT, CORE, TAIL = (0xFF, 0x5A, 0x5A), (0xFF, 0x3B, 0x2F), (0xE0, 0x31, 0x4A)
HAND = P(PIV["blade"])
TIP = P((63.0, 22.0))


def _blade(fr: dict, shift: int) -> tuple[np.ndarray, np.ndarray]:
    h = world_point(PARTS, fr, "blade", tuple(HAND))
    t = world_point(PARTS, fr, "blade", tuple(TIP))
    return np.array([h[0], h[1] + shift]), np.array([t[0], t[1] + shift])


def _put(a: np.ndarray, x: float, y: float, col: tuple[int, int, int]) -> None:
    xi, yi = int(round(x)), int(round(y))
    if 0 <= xi < a.shape[1] and 0 <= yi < a.shape[0] and a[yi, xi, 3] == 0:   # under the drawing: the smear never covers the body or the blade
        a[yi, xi] = (*col, 255)


def streak(a: np.ndarray, p0: np.ndarray, p1: np.ndarray, width: int) -> None:
    """A level streak from p0 (its tail) to p1 (the tip's side): `width` rows thick at the tip, tapering to 1 at the tail; the hot edge on top."""
    d = p1 - p0
    n = float(np.hypot(*d))
    if n < 1:
        return
    u = d / n
    v = np.array([-u[1], u[0]])
    steps = int(n * 2) + 1
    for i in range(steps + 1):
        t = i / steps
        w = width if t > 0.35 else max(3, int(round(width * (0.5 + t))))   # wider than the blade all along, so it shows above and below it
        c = p0 + d * t
        for k in range(w):
            off = k - (w - 1) / 2.0
            col = HOT if (k == 0 and t > 0.45) else (CORE if t > 0.3 else TAIL)
            _put(a, c[0] + v[0] * off, c[1] + v[1] * off, col)


def floor_arc(a: np.ndarray, x0: float, x1: float, y_floor: float, lift_end: float) -> None:
    """The sweep's low arc: a band 3 px thick hugging the floor from x0 (behind) to x1 (the front), its front end rising lift_end px to the tip."""
    if x1 <= x0:
        return
    for xi in range(int(x0), int(x1) + 1):
        t = (xi - x0) / max(1.0, x1 - x0)
        y = y_floor - lift_end * max(0.0, t - 0.7) / 0.3
        w = 1 if t < 0.25 else (2 if t < 0.55 else 3)
        for k in range(w):
            col = HOT if (k == w - 1 and t > 0.5) else (CORE if t > 0.25 else TAIL)
            _put(a, xi, y - k, col)


def blade_arc(a: np.ndarray, t_from: np.ndarray, t_to: np.ndarray, y_floor: float) -> None:
    """The blade tip's own path from the coil (behind, on the floor) to here: a shallow arc 2-5 px above the floor, 2 px thick, hot at its end."""
    x0, x1 = float(t_from[0]), float(t_to[0])
    if abs(x1 - x0) < 4:
        return
    n = int(abs(x1 - x0)) + 1
    for i in range(n + 1):
        t = i / n
        x = x0 + (x1 - x0) * t
        y = y_floor - 2 - 3 * math.sin(math.pi * t) + (float(t_to[1]) - y_floor) * max(0.0, t - 0.85) / 0.15
        for k in range(2):
            col = HOT if (k == 0 and t > 0.6) else (CORE if t > 0.25 else TAIL)
            _put(a, x, y - k, col)


def dress(out: dict[str, list[Image.Image]], frames: dict[str, list[dict]], shifts: dict[str, list[int]]) -> None:
    def bl(clip: str, i: int) -> tuple[np.ndarray, np.ndarray]:
        return _blade(frames[clip][i], shifts[clip][i])
    # the thrust: frame 0 streaks from the chambered tip to here, frame 1 (full reach) a short hot streak, frame 2 a thin tail
    for clip, wid in (("thrust_strike", 3), ("finisher_strike", 4)):
        a0 = [np.array(im) for im in out[clip]]
        h0, t0 = bl(clip, 0)
        h1, t1 = bl(clip, 1)
        h2, t2 = bl(clip, 2)
        u0 = (t0 - h0) / max(1.0, float(np.hypot(*(t0 - h0))))
        u1 = (t1 - h1) / max(1.0, float(np.hypot(*(t1 - h1))))
        streak(a0[0], t0 - u0 * (20 if clip == "thrust_strike" else 26), t0 + u0 * 2, wid + 2)      # a level streak along the blade's own line (it shows above and below the blade)
        streak(a0[1], t1 - u1 * (30 if clip == "thrust_strike" else 40), t1 + u1 * 3, wid + 2)
        streak(a0[2], t2 - (t2 - h2) * 0.6, t2 - (t2 - h2) * 0.1, 1)
        out[clip] = [Image.fromarray(x) for x in a0]
    # the sweep: the coil's tip on the floor behind -> a low arc along the floor to the front tip (the thing he jumps)
    a0 = [np.array(im) for im in out["sweep_strike"]]
    _h, tc = _blade(frames["sweep_tell"][-1], shifts["sweep_tell"][-1])
    _h0, ts0 = bl("sweep_strike", 0)
    _h1, ts1 = bl("sweep_strike", 1)
    _h2, ts2 = bl("sweep_strike", 2)
    fl = float(GROUND)
    floor_arc(a0[0], tc[0], max(ts0[0], tc[0] + 20), fl, 0)
    blade_arc(a0[0], tc, ts0, fl)   # the lead (03:31): the band reads as the SWORD's path: an arc of the blade just above the floor
    floor_arc(a0[1], tc[0] + 6, ts1[0], fl, max(0.0, fl - ts1[1]))
    floor_arc(a0[2], (tc[0] + ts2[0]) / 2 + 8, ts2[0] - 2, fl, max(0.0, fl - ts2[1]) * 0.6)
    out["sweep_strike"] = [Image.fromarray(x) for x in a0]


def bake_all() -> dict[str, list[Image.Image]]:
    L = layers()
    groups = BASE_CLIPS + ATTACK_CLIPS
    frames: list[dict] = []
    names: list[str] = []
    for nm, fl, _h in groups:
        frames += [F(d) for d in fl]
        names += [nm] * len(fl)
    sh: list[int] = []
    baked = bake_layers(L, PARTS, frames, ground=GROUND, shifts=sh)
    out: dict[str, list[Image.Image]] = {n: [] for n, _f, _h in groups}
    fr_by: dict[str, list[dict]] = {n: [] for n, _f, _h in groups}
    sh_by: dict[str, list[int]] = {n: [] for n, _f, _h in groups}
    for nm, im, fr, s_ in zip(names, baked, frames, sh):
        out[nm].append(Image.fromarray(im))
        fr_by[nm].append(fr)
        sh_by[nm].append(s_)
    dress(out, fr_by, sh_by)
    return out


def main() -> None:
    write = "--write" in sys.argv
    for nm, fl, h in BASE_CLIPS + ATTACK_CLIPS:
        assert len(fl) == len(h), nm
        if nm in TICKS:
            assert sum(h) == TICKS[nm], (nm, sum(h), TICKS[nm])
        assert max(h) <= 11 and h[0] >= 3 or nm in ("idle", "walk", "hurt", "hurt_back", "parried", "death"), (nm, h)
    out = bake_all()
    holds = {n: h for n, _f, h in BASE_CLIPS + ATTACK_CLIPS}
    PROOF.mkdir(parents=True, exist_ok=True)
    ck.contact_sheet(out, PROOF / "fencer_r55_3x.png", PROOF / "fencer_r55_sil_3x.png", scale=3, holds=holds)
    for nm, frs in out.items():
        print(f"{nm:18s} {len(frs)} drawings, ticks {sum(holds[nm])}, longest hold {max(holds[nm])}")
    if write:
        OUT.mkdir(parents=True, exist_ok=True)
        anchor = (OFF[0] + 32, OFF[1] + 61)
        bclips, bcell, banchor = trim_sheet({k: out[k] for k, _f, _h in BASE_CLIPS}, anchor)
        base = ck.write_extra_sheet(OUT / "fencer_r54.png", bclips, bcell, banchor, {"idle": {"holds": IDLE_H, "fps": 15, "loop": True, "raw": True},
                                                                                     "walk": {"holds": WALK_H, "fps": 15, "loop": True, "raw": True}})
        xclips, xcell, xanchor = trim_sheet({k: out[k] for k, _f, _h in ATTACK_CLIPS}, anchor)
        extra = ck.write_extra_sheet(OUT / "fencer_atk_r54.png", xclips, xcell, xanchor,
                                     {k: {"holds": h, "fps": 10, "loop": False, "raw": True} for k, _f, h in ATTACK_CLIPS})
        js = {"cell": base["cell"], "anchor": base["anchor"], "clips": base["clips"], "extra": [extra],
              "_about": "Run 55 lane N: tools/r55n/fencer55.py (the Rime Fencer on a jointed rig: upper arm / forearm, thigh / shin, hem; the plate "
                        "painted in behind them by PixelLab inpaint N01; the body is Run 54's PixelLab candidate 6, our Snow style)"}
        (OUT / "fencer_r54.json").write_text(json.dumps(js, indent=1) + "\n", encoding="utf-8", newline="\n")
        print("wrote", OUT)


if __name__ == "__main__":
    main()
