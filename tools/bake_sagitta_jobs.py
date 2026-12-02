#!/usr/bin/env python3
"""Sagitta bow poses (art lane, day 01): the key drawings of every Sagitta move, as data.

The bow is its own baked layer (like the Ferrum blade): the bake rig builds a low-poly recurve bow on the LEFT (front) hand
every drawing, bends its limbs with the draw, and writes the sockets bow_grip, bow_string, nock_top, nock_bot (and
arrow_tip while an arrow is on the string). The painter (tools/bake_weapon.py) draws the string as a 1 px line through
bow_string and the nocked arrow. The arms are keyed by wrist targets from each shoulder (the rig solves a 2-link arm in the
view plane); `twist` turns the chest toward the camera so the shoulders line up with the aim like an archer's.

Archer stance: front (left) arm out to the bow, back (right) hand pulls the string to the cheek, the chest twists open on the
draw, the hips sit back a little. The hold-to-repeat loop (default bow mode) is draw 0-4 -> quick_shot 0-12 -> draw 0-4 ...:
draw drawing 1 (half draw) = quick_shot drawing 0, and quick_shot drawing 3 (hand back on the string) = draw drawing 0.

Holds come from data/attacks/make_attacks.py (builder 3's): the drawings before the release share the startup, so the
release drawing starts on `release_f` (= startup); the draw keeps its full-draw drawing from tick `hold_f` (17).

    python tools/bake_sagitta_jobs.py            # write the bake job file and the hero_picks_v2.json entries
    python tools/bake_sagitta_jobs.py --list     # print drawings, holds and totals
"""
from __future__ import annotations

import importlib.util
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BAKE_JOBS = Path("C:/Users/gaige/calamity-bake/jobs/sagitta_v1.json")
PICKS = ROOT / "tools/hero_picks_v2.json"
OUT = "sagitta_v1"

IDLE = ("Sword_Idle", 0)
AIR = ("NinjaJump_Idle_Loop", 20)

LEG_MID = {"thigh_r": -80, "calf_r": -125, "thigh_l": -65, "calf_l": -115}
LEG_TUCK = {"thigh_r": -25, "calf_r": -115, "thigh_l": -45, "calf_l": -125}
LEG_DOWN = {"thigh_r": -10, "calf_r": -100, "thigh_l": -40, "calf_l": -120}  # knees up: the down shot points the bow past them
LEG_HOP = {"thigh_l": -62, "calf_l": -95, "thigh_r": -112, "calf_r": -122}  # the backstep hop: front leg reaching forward, back leg reaching for the floor behind (the stance width of the standing drawings: no pop)


def B(base, l, r, aim=0.0, drawn=False, bend=None, twist=0.0, lean=0.0, hips=(0.0, 0.0), legs=None, plant=None, tags=()):
    """One key drawing. l / r = wrist targets (dx, dy[, elbow]) in screen px from the left / right shoulder (+x toward the
    facing, +y up); aim = the arrow's screen angle (0 = forward, -45 = down-forward); drawn = the string is at the right
    hand (an arrow on it); bend 0..1 overrides the limb bend the rig works out from the pull."""
    clip, at = base
    ik = {"l": [float(l[0]), float(l[1]), l[2] if len(l) > 2 else "low"],
          "r": [float(r[0]), float(r[1]), r[2] if len(r) > 2 else "back"]}
    bow: dict = {"aim": float(aim), "drawn": bool(drawn)}
    if bend is not None:
        bow["bend"] = float(bend)
    d: dict = {"clip": clip, "at": at, "ik": ik, "bow": bow, "reset": True,
               "rot": {"spine_01": lean / 3.0, "spine_02": lean / 3.0, "spine_03": lean / 3.0}}
    if twist:
        d["twist"] = float(twist)
    if hips != (0.0, 0.0) and hips != (0, 0):
        d["hips"] = [float(hips[0]), float(hips[1])]
    if legs:
        d["seg"] = dict(legs)
    if plant is None:
        plant = clip != AIR[0] and not legs
    if plant:
        d["plant"] = True
    t = list(tags)
    if drawn and "draw" not in t and "release" not in t:
        t.append("draw")
    return d, t


# Arm targets (px from the shoulder, y up). The bow wrist sits about level with the shoulder, the arm nearly straight; the
# string hand travels from the resting string (just behind the bow) back to the cheek (just ahead of and above the right shoulder).
BOW_OUT = (12.5, 0.5, "low")       # front arm out to the bow
BOW_LOW = (9.0, -7.0, "low")       # bow lowered in front (ready / recovery)
NOCK = (9.0, 0.5, "low")           # string hand at the resting string (re-nocking)
HALF = (4.5, 1.5, "back")          # half draw (the quick shot looses from here)
THREE_Q = (2.5, 2.0, "back")
FULL = (1.0, 2.5, "back")          # anchor at the cheek
FLICK = (-3.0, 3.0, "back")        # after the release the open hand flies back past the ear
FLICK_BIG = (-5.0, 3.5, "back")
HAND_LOW = (3.0, -8.0, "low")      # string hand down by the hip

MOVES: dict[str, dict] = {}

# draw (22 ticks, the runner holds tick 17 = the full draw while the button is held in "hold to charge" mode; the default
# bow mode looses a quick shot after the draw has shown ticks 0-5 (measured in the held capture: draw 6 ticks, quick 14
# ticks = one arrow every 20 f), so drawing 1 (the half draw = quick_shot drawing 0) covers ticks 2-5)
DRAW_KEYS = [
    lambda **k: B(k.get("base", IDLE), BOW_OUT, NOCK, drawn=True, twist=12, hips=(0, 1), **k.get("x", {})),
    lambda **k: B(k.get("base", IDLE), BOW_OUT, HALF, drawn=True, twist=20, lean=-2, hips=(-1, 1), **k.get("x", {})),
    lambda **k: B(k.get("base", IDLE), BOW_OUT, THREE_Q, drawn=True, twist=26, lean=-3, hips=(-1, 1), **k.get("x", {})),
    lambda **k: B(k.get("base", IDLE), BOW_OUT, FULL, drawn=True, twist=30, lean=-3, hips=(-2, 1), **k.get("x", {})),
    lambda **k: B(k.get("base", IDLE), BOW_OUT, FULL, drawn=True, twist=30, lean=-4, hips=(-2, 1), tags=("hold",), **k.get("x", {})),
]
MOVES["draw"] = {"holds_fixed": [2, 4, 5, 6, 5], "ground": "anim", "keys": [f() for f in DRAW_KEYS]}

# quick shot (20 ticks, release on tick 1): half draw -> release (string snaps, the hand flicks back) -> hand returns to the
# string (= draw drawing 0, the seam of the held repeat: it covers ticks 9-13, the held repeat shows tick 13 last) -> bow
# lowering (ticks 14-19, only seen when the button is let go)
MOVES["quick_shot"] = {"wind": 1, "w": [3, 5, 5, 6], "ground": "anim", "keys": [
    B(IDLE, BOW_OUT, HALF, drawn=True, twist=20, lean=-2, hips=(-1, 1)),
    B(IDLE, BOW_OUT, FLICK, twist=22, lean=-3, hips=(-1, 1), tags=("release",)),
    B(IDLE, BOW_OUT, (5.0, 1.0, "back"), twist=16, lean=-1, hips=(0, 1)),
    B(IDLE, BOW_OUT, NOCK, drawn=True, bend=0.0, twist=12, hips=(0, 1)),
    B(IDLE, BOW_LOW, HAND_LOW, twist=6, hips=(0, 1)),
]}

# heavy shot (17 ticks, release on tick 1): full draw -> a big release (hand flung back, chest recoils) -> settle -> lower
MOVES["heavy_shot"] = {"wind": 1, "w": [3, 5, 8], "ground": "anim", "keys": [
    B(IDLE, BOW_OUT, FULL, drawn=True, twist=30, lean=-4, hips=(-2, 1)),
    B(IDLE, BOW_OUT, FLICK_BIG, twist=32, lean=-6, hips=(-3, 1), tags=("release",)),
    B(IDLE, BOW_OUT, (4.0, 0.0, "back"), twist=20, lean=-2, hips=(-1, 1)),
    B(IDLE, BOW_LOW, HAND_LOW, twist=6, hips=(0, 1)),
]}

AIRX = {"legs": LEG_MID}
# wave close: in the air `hips` moves the whole body, so the releases keep the air draw's hips (no body jump into the shot)
MOVES["air_draw"] = {"holds_fixed": [2, 4, 5, 6, 5], "ground": "none", "keys": [f(base=AIR, x=AIRX) for f in DRAW_KEYS]}
MOVES["air_quick"] = {"wind": 1, "w": [3, 5, 5, 6], "ground": "none", "keys": [
    B(AIR, BOW_OUT, HALF, drawn=True, twist=20, lean=-2, legs=LEG_MID),
    B(AIR, BOW_OUT, FLICK, twist=22, lean=-3, hips=(-1, 1), legs=LEG_TUCK, tags=("release",)),
    B(AIR, BOW_OUT, (5.0, 1.0, "back"), twist=16, lean=-1, hips=(-1, 1), legs=LEG_MID),
    B(AIR, BOW_OUT, NOCK, drawn=True, bend=0.0, twist=12, legs=LEG_MID),
    B(AIR, BOW_LOW, HAND_LOW, twist=6, legs=LEG_MID),
]}
MOVES["air_heavy"] = {"wind": 1, "w": [3, 5, 8], "ground": "none", "keys": [
    B(AIR, BOW_OUT, FULL, drawn=True, twist=30, lean=-4, legs=LEG_MID),
    B(AIR, BOW_OUT, FLICK_BIG, twist=32, lean=-6, hips=(-2, 1), legs=LEG_TUCK, tags=("release",)),
    B(AIR, BOW_OUT, (4.0, 0.0, "back"), twist=20, lean=-2, hips=(-1, 1), legs=LEG_MID),
    B(AIR, BOW_LOW, HAND_LOW, twist=6, legs=LEG_MID),
]}

# down shot (15 ticks, release on tick 5, the arrow flies 45 deg down): the bow tips down past the tucked knees
DOWN_OUT = (9.0, -8.5, "low")
MOVES["down_shot"] = {"wind": 2, "w": [3, 7], "ground": "none", "keys": [
    B(AIR, DOWN_OUT, (7.0, -4.0, "back"), aim=-45, drawn=True, twist=14, lean=4, legs=LEG_DOWN),
    B(AIR, DOWN_OUT, (2.5, -0.5, "back"), aim=-45, drawn=True, twist=26, lean=6, legs=LEG_DOWN),
    B(AIR, DOWN_OUT, (-1.5, 1.0, "back"), aim=-45, twist=26, lean=3, legs=LEG_TUCK, tags=("release",)),
    B(AIR, BOW_LOW, HAND_LOW, twist=8, legs=LEG_MID),
]}

# low shot (the strip keeps the name backstep_shot; 19 ticks, release on tick 6). Day 01 GG 10:50: no attack moves the hero
# backwards, so it is fired in place: a planted crouch (the hips drop 3-4 px over planted feet), draw low, loose, rise, lower.
MOVES["backstep_shot"] = {"wind": 2, "w": [3, 5, 5], "ground": "anim", "keys": [
    B(IDLE, BOW_OUT, NOCK, drawn=True, twist=12, lean=4, hips=(0, 3)),
    B(IDLE, BOW_OUT, THREE_Q, drawn=True, twist=26, lean=0, hips=(-1, 4)),
    B(IDLE, BOW_OUT, FLICK, twist=26, lean=-2, hips=(-1, 4), tags=("release",)),
    B(IDLE, BOW_OUT, (5.0, 1.0, "back"), twist=16, lean=1, hips=(0, 3)),
    B(IDLE, BOW_LOW, HAND_LOW, twist=6, hips=(0, 1)),
]}

# parry (22 ticks, live 0-7): the bow comes up across the body as a guard, held, then lowered
GUARD_L = (8.0, 6.0, "low")
MOVES["parry_sagitta"] = {"wind": 0, "w": [4, 4, 6, 8], "ground": "anim", "keys": [
    B(IDLE, GUARD_L, (6.0, 4.0, "back"), aim=35, twist=10, lean=-2, hips=(-1, 1), tags=("contact",)),
    B(IDLE, GUARD_L, (6.0, 4.0, "back"), aim=40, twist=12, lean=-3, hips=(-1, 1), tags=("contact",)),
    B(IDLE, BOW_OUT, (5.0, 0.0, "back"), aim=15, twist=10, lean=-1, hips=(0, 1)),
    B(IDLE, BOW_LOW, HAND_LOW, twist=6, hips=(0, 1)),
]}


# (move, drawing) -> (move, drawing) whose baked pick it shows: the first drawing of a shot is the draw drawing on screen when the
# shot starts (draw 1 at hold_min_f, draw 4 at hold_f), and quick shot drawing 3 (the hand back on the string) is draw drawing 0,
# so a seam of the held bow (ground and air) never shows a different drawing for 1 tick (bible rule 4.4)
SAME: dict[tuple[str, int], tuple[str, int]] = {
    ("quick_shot", 0): ("draw", 1), ("quick_shot", 3): ("draw", 0), ("heavy_shot", 0): ("draw", 4),
    ("air_quick", 0): ("air_draw", 1), ("air_quick", 3): ("air_draw", 0), ("air_heavy", 0): ("air_draw", 4),
}


def attack_totals() -> dict[str, tuple[int, int, int]]:
    """sprite_anim -> (startup, active, recovery) of every Sagitta move, from data/attacks/make_attacks.py (builder 3's)."""
    spec = importlib.util.spec_from_file_location("make_attacks_for_bow", ROOT / "data/attacks/make_attacks.py")
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    out: dict[str, tuple[int, int, int]] = {}
    for mv in mod.MOVES:
        if mv.get("type") == "sagitta" and mv.get("sprite_anim"):
            out[str(mv["sprite_anim"])] = (int(mv["startup_f"]), int(mv["active_f"]), int(mv["recovery_f"]))
    return out


def _share(total: int, weights: list[float], floor: int) -> list[int]:
    import bake_ferrum_jobs as fj
    return fj._share(total, weights, floor)


def build() -> tuple[dict, dict]:
    sys.path.insert(0, str(ROOT / "tools"))
    totals = attack_totals()
    jobs, anims = [], {}
    for name, mv in MOVES.items():
        s, a, r = totals.get(name, (0, 0, 0))
        total = s + a + r
        if "holds_fixed" in mv:
            holds = list(mv["holds_fixed"])
            if total and sum(holds) != total:  # re-timed draw: keep the full draw on hold_f, stretch the last hold
                holds[-1] += total - sum(holds)
        else:
            head = _share(s, [1.0] * mv["wind"], 2) if mv["wind"] and s else []
            holds = head + _share(a + r, [float(w) for w in mv["w"]], 2)
        mv["holds"] = holds
        mv["total"] = total
        assert len(holds) == len(mv["keys"]), (name, holds, len(mv["keys"]))
        assert not total or sum(holds) == total, (name, sum(holds), total)
        keys = [k[0] for k in mv["keys"]]
        jobs.append({"name": name, "clip": keys[0]["clip"], "reset": True, "keys": keys})
        frames = []
        for i, (_k, tags) in enumerate(mv["keys"]):
            f: dict = {"i": i, "clip": f"{OUT}/{name}", "rig_shift": 0}
            if (name, i) in SAME:
                src, j = SAME[(name, i)]
                f["i"], f["clip"] = j, f"{OUT}/{src}"
            if tags:
                f["tags"] = list(tags)
            frames.append(f)
        anims[name] = {"clip": f"{OUT}/{name}", "frames": frames, "holds": holds, "loop": False,
                       "ground": mv["ground"], "weapon": "sagitta"}
    return {"jobs": jobs}, anims


def main() -> int:
    jobs, anims = build()
    if "--list" in sys.argv:
        for n, mv in MOVES.items():
            tags = [k[1] for k in mv["keys"]]
            print(n, mv["total"], mv["holds"], tags)
        return 0
    BAKE_JOBS.write_bytes(json.dumps(jobs, indent=1).encode("utf-8"))
    picks = json.loads(PICKS.read_text(encoding="utf-8"))
    picks["anims"].update(anims)
    PICKS.write_bytes((json.dumps(picks, indent=1) + "\n").encode("utf-8"))
    print("wrote", BAKE_JOBS, "and", len(anims), "Sagitta animations into", PICKS.name)
    return 0


if __name__ == "__main__":
    sys.exit(main())
