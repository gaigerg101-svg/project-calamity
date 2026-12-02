#!/usr/bin/env python3
"""Ferrum attack poses (art lane): the key drawings of every Ferrum move, as data.

Day 01 re-key (v2): every move is IN PLACE (no rig `shift`, so HeroVisual's comp_x is 0), the hips move (weight shift:
`hips` = pelvis offset in screen px, the feet stay planted by 2-bone leg IK in the rig when `plant` is on; air moves key the
legs with thigh / calf angles), the grip hand stays away from the face, and slash 1 -> 2 -> 3 -> 1 loop: the last recovery
drawing of each slash is close to the next slash's wind-up (hold-to-repeat chains them with a 0-frame gap).

Writes the bake rig job file (C:/Users/gaige/calamity-bake/jobs/ferrum_v2.json) and the matching `anims` entries of
tools/hero_picks_v2.json. Each drawing is a UAL clip frame (legs and torso base) plus forward-kinematics edits in the view
plane: absolute screen angles of the arm segments (0 = forward, 90 = up, 180 = back, -90 = down), a torso lean in degrees
(+ = forward) and the absolute screen angle of the blade (`blade`). Holds are FITTED to the AttackData of each move
(data/attacks/make_attacks.py: startup split over the wind-up drawings, so the strike drawing lands on the first active
tick; active + recovery shared by the weights of the drawings after it), so a re-timing only needs a re-run and a re-pack.

    python tools/bake_ferrum_jobs.py            # write both files
    python tools/bake_ferrum_jobs.py --list     # print drawings, holds and totals
"""
from __future__ import annotations

import importlib.util
import math
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BAKE_JOBS = Path("C:/Users/gaige/calamity-bake/jobs/ferrum_v2.json")
PICKS = ROOT / "tools/hero_picks_v2.json"
OUT = "ferrum_v2"

IDLE = ("Sword_Idle", 0)
AIR = ("NinjaJump_Idle_Loop", 20)
POGO = ("NinjaJump_Idle_Loop", 60)


def K(base, ua, fa, blade, lean=0.0, ub=-130.0, fb=-150.0, tags=(), hips=(0.0, 0.0), plant=None, legs=None, dx=0):
    """One key drawing. ua/fa = screen angles of the right (sword) upper arm and forearm; ub/fb the left arm.
    hips = (forward px, down px) of the pelvis; plant = keep the feet where the clip has them (default: ground clips);
    legs = {"thigh_r": deg, "calf_r": deg, ...} absolute leg angles (air moves)."""
    clip, at = base
    seg = {"upperarm_r": ua, "lowerarm_r": fa, "upperarm_l": ub, "lowerarm_l": fb}
    if legs:
        seg.update(legs)
    rot = {"spine_01": lean / 3.0, "spine_02": lean / 3.0, "spine_03": lean / 3.0}
    d = {"clip": clip, "at": at, "seg": seg, "rot": rot, "wrist": 0, "blade_abs": blade}
    if hips != (0.0, 0.0) and hips != (0, 0):
        d["hips"] = [float(hips[0]), float(hips[1])]
    if plant is None:
        plant = clip != AIR[0]
    if plant:
        d["plant"] = True
    if dx:
        d["shift"] = dx
    return d, list(tags), dx


ARM_L = 7.8  # px: upper arm, and forearm + grip offset, measured from the v2 bake (shoulder to grip about 15.6 px fully reached)


def arm(dx: float, dy: float, elbow: str = "low") -> dict:
    """Upper arm and forearm screen angles that put the grip at (dx, dy) px from the right shoulder (+x toward the facing,
    +y UP). Two-link solve with equal links; the elbow takes the lower of the two solutions (or the upper one)."""
    d = min(math.hypot(dx, dy), 2.0 * ARM_L - 0.01)
    base = math.atan2(dy, dx)
    a = math.acos(d / (2.0 * ARM_L))
    sols = sorted([base + a, base - a], key=math.sin)
    ua = sols[0] if elbow == "low" else sols[1]
    ex, ey = ARM_L * math.cos(ua), ARM_L * math.sin(ua)
    fa = math.atan2(dy - ey, dx - ex)
    return {"ua": round(math.degrees(ua), 1), "fa": round(math.degrees(fa), 1)}


def H(dx: float, dy: float, blade: float, elbow: str = "low", **kw) -> dict:
    """Key arguments from a grip target (px from the shoulder, y up) and a blade angle."""
    return {**arm(dx, dy, elbow), "blade": blade, **kw}


READY = dict(ua=-60, fa=5, blade=-55, lean=0, ub=-130, fb=-150)

# Layout rules (80 x 64 cell, feet at (40, 61); the right shoulder is about 38 px above the floor and 3 px behind the anchor):
# - a blade tip stays 1 px inside the cell: up from the shoulder <= 21 + hips down, forward <= 41 - hips forward, so the
#   overhead positions lean BACK (140-160 deg) and forward cuts point 25-40 deg up or 10-60 deg down;
# - the grip stays 6.5 px or more from the head socket (about 5 px ahead of the shoulder, level with it): no fist on the face;
# - ground moves keep the feet planted (rig leg IK); the hips carry the weight forward on the cut and back on the wind-up.
# move name -> {"wind": drawings before the strike, "w": weights of the drawings from the strike on, "ground", "keys"}
MOVES: dict[str, dict] = {}

# Day 01 wave close (review A1 items 1, 3-6): drawing 0 is the back-swing (measured against the previous move's end or idle),
# the strike drawing STARTS the forward sweep (overheads at about 108 deg, still inside hit rect 0), every change that is not
# into or out of a strike/smear drawing moves the tip 40 px or less (in-between drawings where the blade turns over the head),
# the last drawing of slash 1 sits near the guard (a single tap hands off to idle without a pop), and the air and pogo moves
# key the hips (in the air `hips` moves the whole upper body: the chest moves 3 px or more).

# slash 1: a downward cut. Cocked far back (wind-up) -> overhead (the strike drawing: the sweep starts, hit rect 0) -> front-high
# -> low front (the other two rects), weight onto the front leg; it ends low in front near the guard (idle and slash 2's load).
MOVES["slash_1"] = {"wind": 1, "w": [3, 3, 3, 4, 4], "ground": "anim", "keys": [
    K(IDLE, **H(-4, 1, 150, lean=-6, ub=-60, fb=-25, hips=(-2, 1))),
    K(IDLE, **H(-1, -4.5, 108, lean=-2, ub=-80, fb=-45, hips=(-1, 1)), tags=("strike", "smear")),
    K(IDLE, **H(12, 3, 28, lean=6, ub=-130, fb=-150, hips=(2, 2)), tags=("contact",)),
    K(IDLE, **H(11, -5, -30, lean=10, ub=-150, fb=-170, hips=(3, 3)), tags=("contact",)),
    K(IDLE, **H(9, -8, -55, lean=7, ub=-140, fb=-155, hips=(2, 2))),
    K(IDLE, **H(10, -6, -65, lean=2, ub=-130, fb=-145, hips=(0, 1))),
]}

# slash 2: a rising cut. The blade drops back under the hero (the load: the end of slash 1 flows in) -> straight down (the strike
# drawing: the rising sweep starts) -> low front -> high front, the hips rise with the blade; the blade turns over the head
# (in-between) and it ends cocked back over the shoulder, where slash 3 starts.
MOVES["slash_2"] = {"wind": 1, "w": [3, 3, 4, 3, 3, 3], "ground": "anim", "keys": [
    K(IDLE, **H(0, -6, -110, lean=5, ub=-120, fb=-110, hips=(1, 2))),
    K(IDLE, **H(4, -6, -85, lean=6, ub=-150, fb=-165, hips=(2, 3)), tags=("strike", "smear")),
    K(IDLE, **H(10, -6, -15, lean=2, ub=-140, fb=-150, hips=(3, 2)), tags=("contact",)),
    K(IDLE, **H(12, 2, 33, lean=-4, ub=-150, fb=-160, hips=(1, 1)), tags=("contact",)),
    K(IDLE, **H(13, 0, 36, lean=-6, ub=-140, fb=-150, hips=(0, 1))),
    K(IDLE, **H(7, -7, 95, lean=-5, ub=-140, fb=-150, hips=(-1, 1))),
    K(IDLE, **H(-3, 1, 140, lean=-5, ub=-90, fb=-55, hips=(-1, 1))),
]}

# slash 3: the big finisher, no lunge: cocked far back -> overhead (strike) -> front-high -> low front with the hips driven
# forward and down over planted feet, held low, then up through level, a raised guard and over the head to the cocked pose that
# slash 1 starts from (every step 40 px or less of tip travel).
MOVES["slash_3"] = {"wind": 1, "w": [3, 3, 4, 3, 3, 3, 3, 3], "ground": "anim", "keys": [
    K(IDLE, **H(-4, 1, 150, lean=-6, ub=-55, fb=-15, hips=(-2, 1))),
    K(IDLE, **H(-1, -4.5, 108, lean=-2, ub=-80, fb=-45, hips=(-1, 1)), tags=("strike", "smear")),
    K(IDLE, **H(13, 1, 28, lean=8, ub=-130, fb=-140, hips=(3, 3)), tags=("contact",)),
    K(IDLE, **H(10, -6, -35, lean=16, ub=-160, fb=-175, hips=(5, 4)), tags=("contact",)),
    K(IDLE, **H(9, -9, -55, lean=15, ub=-150, fb=-165, hips=(5, 4))),
    K(IDLE, **H(9, -7, 5, lean=8, ub=-135, fb=-150, hips=(3, 3))),
    K(IDLE, **H(11, -4, 45, lean=2, ub=-110, fb=-90, hips=(1, 2))),
    K(IDLE, **H(5, -7, 95, lean=-2, ub=-90, fb=-60, hips=(0, 1))),
    K(IDLE, **H(-2, -2, 132, lean=-2, ub=-80, fb=-45, hips=(0, 1))),
]}

LEG_TUCK = {"thigh_r": -25, "calf_r": -115, "thigh_l": -45, "calf_l": -125}
LEG_KICK = {"thigh_r": -105, "calf_r": -145, "thigh_l": -75, "calf_l": -120}
LEG_MID = {"thigh_r": -80, "calf_r": -125, "thigh_l": -65, "calf_l": -115}
LEG_HTUCK = {"thigh_r": -52, "calf_r": -120, "thigh_l": -55, "calf_l": -120}  # half way MID -> TUCK (no leg pop on the cock)
# air slash: the blade swings up past the head -> cocked back, the body leans back -> overhead (strike: the sweep starts) ->
# front-high, the hips drive forward with the kick -> front-low -> ready
MOVES["air_slash"] = {"wind": 2, "w": [2, 4, 3, 3, 3], "ground": "none", "keys": [
    K(AIR, **H(0, -10, 100, lean=0, ub=-150, fb=-170), legs=LEG_MID),
    K(AIR, **H(-4, 1, 150, lean=-7, ub=-30, fb=10), legs=LEG_HTUCK),
    K(AIR, **H(1, -9, 110, lean=-3, ub=-140, fb=-150, hips=(-1, 0)), legs=LEG_MID, tags=("strike", "smear")),
    K(AIR, **H(10, 2, 25, lean=8, ub=-150, fb=-130, hips=(2, 1)), legs=LEG_KICK, tags=("contact",)),
    K(AIR, **H(11, -6, -40, lean=8, ub=-140, fb=-120, hips=(2, 1)), legs=LEG_KICK),
    K(AIR, **H(10, -7, -55, lean=2, ub=-125, fb=-100, hips=(2, 1)), legs=LEG_MID),
    K(AIR, ua=-60, fa=5, blade=-45, lean=-2, ub=-125, fb=-110, legs=LEG_MID),
]}

# up slash: crouch and load low behind, then rise and cut up the front (the blade never touches the top of the cell)
MOVES["up_slash"] = {"wind": 3, "w": [2, 4, 2, 4, 6], "ground": "anim", "keys": [
    K(IDLE, **H(10, -6, -55, lean=4, ub=-130, fb=-150, hips=(0, 2))),
    K(IDLE, **H(4, -6, -110, lean=6, ub=-120, fb=-130, hips=(-3, 4))),
    K(IDLE, **H(1, -9, -132, lean=6, ub=-110, fb=-115, hips=(-4, 5))),
    K(IDLE, **H(9, -6, 10, lean=0, ub=-130, fb=-140, hips=(2, 2)), tags=("strike", "smear")),
    K(IDLE, **H(12, 0, 36, lean=-5, ub=-150, fb=-150, hips=(4, 1)), tags=("contact",)),
    K(IDLE, **H(12, 0, 34, lean=-5, ub=-150, fb=-145, hips=(4, 1))),
    K(IDLE, **H(11, -3, 12, lean=-2, ub=-135, fb=-140, hips=(2, 1))),
    K(IDLE, **READY, hips=(0, 1)),
]}

# pogo: the blade raised (wind-up) -> stabbing down (the strike drawing: the bounce hit-stop freezes on it, blade down) -> the
# full stab with the hips dropped and the legs tucked -> recover to ready
POGO_TUCK = {"thigh_r": 5, "calf_r": -95, "thigh_l": -15, "calf_l": -105}
POGO_MID = {"thigh_r": -35, "calf_r": -115, "thigh_l": -50, "calf_l": -120}
POGO_HALF = {"thigh_r": -15, "calf_r": -105, "thigh_l": -32, "calf_l": -112}
MOVES["pogo_slash"] = {"wind": 1, "w": [2, 6, 3, 3], "ground": "none", "keys": [
    K(POGO, **H(11, -7, 52, lean=-2, ub=-100, fb=-60), legs=POGO_MID, plant=False),
    K(POGO, **H(9, -9, -80, lean=6, ub=-120, fb=-110, hips=(1, 2)), legs=POGO_MID, plant=False, tags=("strike", "smear")),
    K(POGO, **H(6, -10, -96, lean=10, ub=-125, fb=-125, hips=(2, 3)), legs=POGO_TUCK, plant=False, tags=("contact",)),
    K(POGO, **H(8, -9, -70, lean=5, ub=-130, fb=-120, hips=(1, 2)), legs=POGO_HALF, plant=False),
    K(POGO, **H(11, -6, -45, lean=0, ub=-130, fb=-110, hips=(0, 1)), legs=POGO_HALF, plant=False),
]}

# dash slash: the dash already carries the hero; the drawings stay in the centre of the cell now (no rig shift, comp_x 0)
MOVES["dash_slash"] = {"wind": 2, "w": [2, 4, 2, 4, 6], "ground": "none", "keys": [
    K(("Sword_Dash", 16), **H(-8, 0, 172, lean=0, ub=10, fb=35), plant=False),
    K(("Sword_Dash", 16), **H(-12, -1, 180, lean=0, ub=10, fb=35), plant=False),
    K(("Sword_Dash", 32), ua=-50, fa=-10, blade=-38, lean=0, ub=-150, fb=-130, plant=False, tags=("strike", "smear")),
    K(("Sword_Dash", 40), ua=-55, fa=-15, blade=-42, lean=0, ub=-160, fb=-140, plant=False, tags=("contact",)),
    K(("Sword_Dash", 52), ua=-64, fa=5, blade=-42, lean=0, ub=-160, fb=-140, plant=False),
    K(("Sword_Dash", 56), ua=-66, fa=-5, blade=-46, lean=0, ub=-140, fb=-110, plant=False),
    K(("Sword_Dash", 60), ua=-60, fa=-20, blade=-40, lean=0, ub=-125, fb=-125, plant=False),
]}

MOVES["parry_ferrum"] = {"wind": 0, "w": [2, 6, 4, 4, 6], "ground": "anim", "keys": [
    K(("Sword_Block", 8), ua=-65, fa=10, blade=50, lean=0, ub=-110, fb=-140, plant=False, tags=("contact",)),
    K(("Sword_Block", 16), ua=-70, fa=-5, blade=55, lean=0, ub=-110, fb=-140, plant=False, tags=("contact",)),
    K(("Sword_Block", 40), ua=-70, fa=-5, blade=45, lean=0, ub=-110, fb=-140, plant=False),
    K(("Sword_Block", 68), ua=-66, fa=0, blade=10, lean=0, ub=-120, fb=-145, plant=False),
    K(("Sword_Block", 90), **READY, plant=False),
]}


def attack_totals() -> dict[str, tuple[int, int, int]]:
    """sprite_anim -> (startup, active, recovery) of every Ferrum move, from data/attacks/make_attacks.py (builder 3's)."""
    spec = importlib.util.spec_from_file_location("make_attacks_for_bake", ROOT / "data/attacks/make_attacks.py")
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    out: dict[str, tuple[int, int, int]] = {}
    for mv in mod.MOVES:
        if mv.get("type") == "ferrum" and mv.get("sprite_anim"):
            out[str(mv["sprite_anim"])] = (int(mv["startup_f"]), int(mv["active_f"]), int(mv["recovery_f"]))
    return out


def _share(total: int, weights: list[float], floor: int) -> list[int]:
    """Split `total` ticks by the weights (largest remainder), then lift any share under `floor` (when the total allows it)
    by taking ticks from the biggest share."""
    n = len(weights)
    if n == 0:
        return []
    ws = sum(weights)
    raw = [total * w / ws for w in weights]
    out = [int(r) for r in raw]
    for k in sorted(range(n), key=lambda j: raw[j] - int(raw[j]), reverse=True)[:total - sum(out)]:
        out[k] += 1
    if total >= floor * n:
        while min(out) < floor:
            out[out.index(max(out))] -= 1
            out[out.index(min(out))] += 1
    return out


def fit_holds(startup: int, active: int, recovery: int, wind: int, weights: list[int]) -> list[int]:
    """Wind-up drawings share the startup (the strike drawing starts on the first active tick); the strike and every later
    drawing share active + recovery by their weights. A drawing holds 2 ticks or more when the totals allow it."""
    head = _share(startup, [1.0] * wind, 2) if wind else []
    if wind and startup == 0:
        head = []
    return head + _share(active + recovery, [float(w) for w in weights], 2)


def build() -> tuple[dict, dict]:
    totals = attack_totals()
    jobs, anims = [], {}
    for name, mv in MOVES.items():
        s, a, r = totals.get(name, (0, 0, 0))
        holds = fit_holds(s, a, r, mv["wind"], mv["w"]) if name in totals else [2] * len(mv["keys"])
        mv["holds"] = holds
        mv["total"] = s + a + r
        assert len(holds) == len(mv["keys"]), (name, holds)
        assert name not in totals or sum(holds) == mv["total"], (name, sum(holds), mv["total"])
        keys = [k[0] for k in mv["keys"]]
        jobs.append({"name": name, "clip": keys[0]["clip"], "wrist": 0, "reset": True, "keys": keys})
        frames = []
        for i, (_k, tags, dx) in enumerate(mv["keys"]):
            f: dict = {"i": i, "clip": f"{OUT}/{name}", "rig_shift": int(dx)}
            if tags:
                f["tags"] = tags
            frames.append(f)
        anims[name] = {"clip": f"{OUT}/{name}", "frames": frames, "holds": holds, "loop": False,
                       "ground": mv["ground"], "weapon": "ferrum"}
    return {"jobs": jobs}, anims


def main() -> int:
    jobs, anims = build()
    if "--list" in sys.argv:
        for n, mv in MOVES.items():
            print(n, mv["total"], mv["holds"])
        return 0
    BAKE_JOBS.write_bytes(json.dumps(jobs, indent=1).encode("utf-8"))
    picks = json.loads(PICKS.read_text(encoding="utf-8"))
    picks["anims"].update(anims)
    PICKS.write_bytes((json.dumps(picks, indent=1) + "\n").encode("utf-8"))
    print("wrote", BAKE_JOBS, "and", len(anims), "Ferrum animations into", PICKS.name)
    return 0


if __name__ == "__main__":
    sys.exit(main())
