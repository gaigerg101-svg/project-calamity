"""Run 50 lane N: the new attacks' clips (n_*) on Run 49's rig (tools/r49r, imported READ ONLY: bake, rig_pose, clip49; tools/r46a rig46 for the
keypoint tracks). Never a PixelLab redraw: the ONE approved standing drawing's parts are moved offline (RotSprite, 2-degree steps, whole-pixel moves).

  python tools/r50n/tracks_new.py n_tail            -> tools/r50n/staged/n_tail{,_red}.{png,json} + sheets (the lead has not looked yet)
  python tools/r50n/tracks_new.py n_tail --ship     -> assets/bosses/rimefang_r50/n_tail{,_red}.{png,json}

THE TAIL SWEEP (n_tail). He plants, the 5-link tail coils HIGH over his back (the tell: a hook you can read across the den), the hips drop and turn, and he
SPINS on the spot: the tail whips down low behind him, passes under him on the near side (drawn IN FRONT of the legs on the 1-tick smear drawings) and comes
out low on the other side; he ends facing the other way (his back to the hero: the punish window), the tail flicks up and settles. The spin's second half is
the same drawings MIRRORED about the anchor column inside the clip (a cell 2 * AX + 1 wide), so the clip plays as seen; the code flips his facing at the end of
the move (the mirrored rest drawing == the rest drawing facing the other way, pixel for pixel).
"""
from __future__ import annotations

import json
import math
import shutil
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/r49r"))
sys.path.insert(0, str(ROOT / "tools/r46a"))
import bake  # noqa: E402
import clip49  # noqa: E402
import rig_pose  # noqa: E402
import rig46  # noqa: E402
from rig46 import Track  # noqa: E402

OUT_SHIP = ROOT / "assets/bosses/rimefang_r50"
STAGE = ROOT / "tools/r50n/staged"
PROOF = ROOT / "proofs/r50/n"
AX = 150  # the anchor column in the wide cell (the stand rig's 128 + 22): the tail reaches ~140 px either side of him (a 301-px cell: <= 54 drawings in 16384 px)
TOP = 16  # head room over the stand cell: the tail's highest snap reaches above the stand drawing's top rows
CW, CH = 2 * AX + 1, 176 + TOP  # odd width: mirroring the cell (fliplr) is a mirror about the anchor column exactly
OFF = (AX - clip49.ANCHOR_X, TOP)
GROUND_Y = clip49.GROUND_Y + TOP  # 162
TAIL = ["t1", "t2", "t3", "t4", "t5"]
# the rest drawing's tail links: pivot -> next pivot (t5: pivot -> its tip pixel), image degrees (y down: 90 = straight down, 180 = back, 270 = up)
PIV = {"t1": (82.0, 100.0), "t2": (66.0, 110.0), "t3": (56.0, 126.0), "t4": (40.0, 118.0), "t5": (44.0, 96.0)}
TIP5 = (56.0, 86.0)


def _deg(a: tuple[float, float], b: tuple[float, float]) -> float:
    return math.degrees(math.atan2(b[1] - a[1], b[0] - a[0])) % 360.0


BASE_DIR = [_deg(PIV["t1"], PIV["t2"]), _deg(PIV["t2"], PIV["t3"]), _deg(PIV["t3"], PIV["t4"]), _deg(PIV["t4"], PIV["t5"]), _deg(PIV["t5"], TIP5)]


def _wrap180(a: float) -> float:
    return (a + 180.0) % 360.0 - 180.0


def tail_locals(dirs: tuple[float, ...]) -> dict[str, float]:
    """World directions of the 5 links (image degrees) -> their local rotations (each link is parented to the one before; the hips never rotate)."""
    out: dict[str, float] = {}
    prev = 0.0
    for i, n in enumerate(TAIL):
        world = _wrap180(float(dirs[i]) - BASE_DIR[i])
        out[n] = _wrap180(world - prev)
        prev = world
    return out


# ------------------------------------------------------------------------------------------------ the tail shapes (world directions per link)
REST = tuple(BASE_DIR)
COIL = (228.0, 254.0, 290.0, 328.0, 8.0)  # the hook over the back (the tell's peak): up, curling forward over the hips
COIL_B = (225.0, 250.0, 286.0, 324.0, 4.0)  # the lash: the hook a little back
LOW_BACK = (140.0, 158.0, 172.0, 180.0, 184.0)  # whipped down and straight out behind, a hand above the floor
UNDER = (104.0, 22.0, -6.0, -12.0, -20.0)  # under him on the near side, out toward his front paws (drawn in front of the legs), above the feet line
WHIP_MID = (196.0, 204.0, 200.0, 192.0, 186.0)  # the whip on its way down (a 1-tick smear drawing): straight back, level with the hips
COCK1 = (254.0, 272.0, 288.0, 306.0, 338.0)
COCK2 = (258.0, 276.0, 292.0, 310.0, 344.0)  # the cock: the raised tail pulled forward over the hips, the last tell drawings
HIGH = (250.0, 268.0, 282.0, 300.0, 330.0)  # THE SECOND CUE (the lead, 19:10): at the hot moment the coil SNAPS up to the tail's highest point, held with a quiver
HIGH_B = (247.0, 265.0, 279.0, 297.0, 326.0)
FLICK1 = (146.0, 166.0, 186.0, 206.0, 228.0)
OUT_HALF = (136.0, 156.0, 170.0, 178.0, 182.0)  # coming out the other side (mirrored drawing)
FLICK = (150.0, 172.0, 198.0, 232.0, 268.0)  # the follow-through: the tip whips up
RISE = (158.0, 184.0, 214.0, 248.0, 282.0)

# ticks at the first meeting (the learned tempo is the same: a tell of 40 every time, never shortened by learning)
HOLDS = {
    # 40: plant (0-4), the tail rises 4-30 on ones at an even speed (<= 6 px a drawing), the coil lashes slowly (30-36, key "coil"), the hip cocks (36-40)
    "tell": [4] + [1] * 26 + [3, 3] + [2, 2],  # the rise's 26 ones are re-spaced by spaced() in n_tail_spec (even spacing in SPACE, the holds follow the speed)
    # 14: the whip (1, smear), low behind (2), under him (1, smear, in front of the legs), out the other side (1, smear, mirrored), the HIT (3, key), flick (1, 1), rise (2, 2)
    "strike": [1, 1, 1, 1, 1, 3, 1, 1, 1, 1, 1, 1],  # (R's pop finder, 20:25: the whip on its own was 70 px a drawing: a half-low in-between at u1)
    "recover": [3, 3, 3, 3, 4, 4, 4, 6],  # re-spaced by spaced() too (54 -> 80, then the rest drawing held)  # 30: facing away (his back open), the tail settles, the body comes up to the stalk stance (= the rest drawing, mirrored)
}


def _ticks(holds: dict | None = None) -> list[float]:
    holds = holds or HOLDS
    out: list[float] = []
    t = 0
    for seg in ("tell", "strike", "recover"):
        for h in holds[seg]:
            out.append(float(t))
            t += h
    return out


def _rig() -> bake.Rig:
    global RIG
    if RIG is None:
        RIG = bake.Rig()
        RIG.offset = OFF
    return RIG


_CORNERS: dict[str, np.ndarray] = {}


def _corners() -> dict[str, np.ndarray]:
    if not _CORNERS:
        for p in _rig().parts:
            a = np.array(Image.open(bake.RIG_DIR / f"{p['name']}.png").convert("RGBA"))
            ys, xs = np.where(a[..., 3] > 0)
            if len(xs):
                _CORNERS[p["name"]] = np.array([[xs.min(), ys.min(), 1], [xs.max(), ys.min(), 1], [xs.min(), ys.max(), 1], [xs.max(), ys.max(), 1]], float).T
    return _CORNERS


def _pts(parts: dict, mirror: bool = False) -> dict[str, np.ndarray]:
    W = _rig().worlds(parts)
    d = {}
    for n, c in _corners().items():
        q = (W[RIG.ix[n]] @ c)[:2] + np.array([[OFF[0]], [OFF[1]]])
        if mirror:
            q[0] = 2 * AX - q[0]
        d[n] = q
    return d


def _jump(a: dict[str, np.ndarray], b: dict[str, np.ndarray]) -> tuple[float, str]:
    best, bn = 0.0, ""
    for n in a:
        m = float(np.max(np.hypot(*(b[n] - a[n]))))
        if m > best:
            best, bn = m, n
    return best, bn


def spaced(spec: dict, ta: int, tb: int, bar: float = 6.0) -> list[int]:
    """Drawing start ticks in [ta, tb): even spacing in SPACE (each drawing the farthest tick whose largest part move from the last is <= bar px, at least
    one tick on), so the holds follow the motion's own speed (long at the slow ends, ones in the fast middle) instead of a uniform beat."""
    out = [ta]
    prev = _pts(_pose(spec, float(ta)))
    t = ta
    while t < tb - 1:
        nxt = t + 1
        for c in range(t + 1, tb):
            if _jump(prev, _pts(_pose(spec, float(c))))[0] <= bar:
                nxt = c
            else:
                break
        out.append(nxt)
        prev = _pts(_pose(spec, float(nxt)))
        t = nxt
    return out


def _holds_from(starts: list[int], end: int) -> list[int]:
    return [b - a for a, b in zip(starts, starts[1:] + [end])]


TELL_F = 60  # (Run 50 lead, 19:10: the tell may be LENGTHENED, never shortened: 40 -> 60 so the second cue comes 36 ticks before the whip)
HOT_T = 24  # the snap: the tail whips to its highest point and the ring goes hot (the code's hot moment = HOT_T / TELL_F of the tell): 36 ticks before the
            # strike = a NEW read (22-30 ticks) still jumps in time


def tail_track() -> Track:
    # tell 0-60 (the rise 2-24, the SNAP 24-27 to the highest point = the hot cue, held with a quiver 27-54, the cock 54-60), strike 60-74, recover 74-104
    lerp = lambda a, b, k: tuple(x + (y - x) * k for x, y in zip(a, b))  # noqa: E731
    return Track([(0, REST), (2, REST), (4, lerp(REST, COIL, 0.06), "i"), (22, lerp(REST, COIL, 0.94), "l"), (24, COIL, "o"), (27, HIGH, "o"),
                  (34, HIGH_B, "s"), (41, HIGH, "s"), (48, HIGH_B, "s"), (54, COCK1, "s"), (57, COCK2, "s"), (59, lerp(COCK2, WHIP_MID, 0.5), "l"),
                  (60, WHIP_MID, "l"), (61, lerp(WHIP_MID, LOW_BACK, 0.5), "l"), (62, LOW_BACK, "l"), (63, UNDER, "l"), (64, OUT_HALF, "l"), (65, LOW_BACK, "l"), (68, FLICK1, "o"), (69, FLICK, "o"), (72, RISE, "s"),
                  (100, REST, "s"), (104, REST)])


def tail_body_warp(t: float) -> float:
    """The body keeps its 40-tick tell (plant 0-10, hold, the hip cock 37-40) stretched over the longer hold: 24-60 -> 24-40, and from the strike on t - 20."""
    if t <= 24.0:
        return t
    if t <= 60.0:
        return 24.0 + (t - 24.0) * (16.0 / 36.0)
    return t - 20.0


def body_tracks() -> dict:
    """The body on rig46 keypoint tracks (planted paws by IK): plant and growl, the hips cock, drop and brace on the whip, come back up."""
    return {
        "pitch": Track([(0, 0), (10, 5, "s"), (34, 6, "s"), (40, 3, "s"), (41, 7, "o"), (48, 6), (54, 4, "s"), (70, 1, "s"), (84, 0, "s")]),
        "drop": Track([(0, 0), (10, 2, "s"), (34, 3, "s"), (40, 2), (41, 5, "o"), (48, 5), (54, 3, "s"), (70, 1, "s"), (84, 0, "s")]),
        "hip": Track([(0, 0), (12, -2, "s"), (30, -4, "s"), (37, 2, "i"), (40, 3), (41, 7, "o"), (42, 3), (44, 3), (45, 7, "o"), (48, 7), (54, 4, "s"), (72, 1, "s"), (84, 0, "s")]),
        "dx": Track([(0, 0), (10, -2, "s"), (34, -4, "s"), (40, -5), (42, -2, "o"), (48, -2), (60, -1, "s"), (84, 0, "s")]),
        "head_p": Track([(0, 0), (12, 4, "s"), (34, 6, "s"), (40, 4), (44, -4, "o"), (54, -2, "s"), (70, 1, "s"), (84, 0, "s")]),
        "jaw": Track([(0, 0), (12, 6, "s"), (30, 14, "s"), (36, 12, "s"), (40, 16), (44, 24, "o"), (52, 14, "s"), (66, 4, "s"), (84, 0, "s")]),
        "crest": Track([(0, (0, 0)), (40, (0, 0)), (43, (-3, 2)), (48, (2, -1)), (56, (-1, 1)), (66, (0, 0)), (84, (0, 0))]),
        "tail": Track([(0, 0), (84, 0)]), "tail_w": Track([(0, 0), (84, 0)]), "tail_ph": Track([(0, 0), (84, 0)]), "tail_lag": Track([(0, 0), (84, 0)]),
    }


# drawings after the spin are mirrored; the smear drawings draw the tail IN FRONT of the legs and a crescent along its path
def n_tail_spec() -> dict:
    base = {"body": body_tracks(), "tail": tail_track(), "warp": tail_body_warp}
    rise = spaced(base, 2, HOT_T, 7.5)  # (7.5 / 8 px a drawing: 54 drawings of 301 px is Godot's 16384-px texture limit)
    settle = spaced(base, TELL_F + 14, TELL_F + 40, 8.0)
    hs = {"tell": [2] + _holds_from(rise, HOT_T) + [1, 1, 1] + [7, 7, 7, 6] + [3, 2, 1], "strike": list(HOLDS["strike"]), "recover": _holds_from(settle, TELL_F + 40) + [4]}  # the cock ends on a 1-tick pre-whip  # the held high tail (key "coil") quivers on sevens
    assert sum(hs["tell"]) == TELL_F and sum(hs["recover"]) == 30, hs
    n_rise = 1 + len(rise)  # the drawing index of the snap's first drawing
    nt = len(hs["tell"])
    ns = len(hs["strike"])
    nr = len(hs["recover"])
    s0 = nt  # the whip (smear), s0 + 1 half low, s0 + 2 low behind, s0 + 3 under him, s0 + 4 out the other side (the turn), s0 + 5 the HIT
    return {
        "name": "n_tail", "body": base["body"], "tail": base["tail"], "warp": tail_body_warp, "ticks": _ticks(hs),
        "holds": hs["tell"] + hs["strike"] + hs["recover"],
        "mirror": set(range(s0 + 4, nt + ns + nr)),  # from "out the other side" on
        "front_tail": {s0 + 3, s0 + 4},
        # crescent from drawing a's tail tip to drawing b's, bulging by (dx, dy) px in the middle
        "smear": {s0: (s0 - 1, s0, (-14.0, -10.0)), s0 + 3: (s0 + 2, s0 + 3, (0.0, 8.0)), s0 + 4: (s0 + 3, s0 + 4, (0.0, 6.0)),
                  s0 + 6: (s0 + 5, s0 + 6, (0.0, 4.0)), s0 + 7: (s0 + 6, s0 + 7, (6.0, 0.0))},
        "ghost": {s0 - 1: (57.0, 58.0), s0: (59.0, 59.5), s0 + 1: (60.0, 60.5), s0 + 2: (61.0, 61.5),  # dithered ghosts of the tail at these ticks behind the whip
                  n_rise + 1: (24.3, 24.6), n_rise + 2: (25.3, 25.6), n_rise + 3: (26.3, 26.6)},  # and behind the snap (the second cue)
        "events": {"tell_end": nt, "strike_on": nt, "strike_off": nt + ns, "recover_end": nt + ns + nr - 1},
        "tempo": {"first": [TELL_F, 14, 30], "learned": [TELL_F, 14, 30]},
        # the clip's facts for the code and the meters: the turn (the first mirrored drawing), the drawings where the tail is low (the hitbox's life), keys and smears
        "extra": {"turn": s0 + 4, "low": [s0 + 1, s0 + 6], "hot_k": HOT_T / TELL_F,
                  "keys": {"hot": n_rise + 3, "coil": list(range(n_rise + 3, nt - 3)), "hit": s0 + 5},
                  "smears": [n_rise + 1, n_rise + 2, nt - 1, s0, s0 + 1, s0 + 3, s0 + 4, s0 + 6, s0 + 7], "reach_px": 0},
    }


# ------------------------------------------------------------------------------------------------ THE CHARGE RAKE's tell (n_charge)
# A crouch-and-growl you can read as "he is about to RUN at you": everything low and forward (nose down, head low and out, the hind legs gathered under him,
# the weight rocked back), the jaw growling in pulses, the tail straight out BEHIND him and low (not up over the back: that is the tail sweep's coil),
# lashing at its tip. Then a 3-drawing launch (the weight rocks forward, a hind push) that hands over to lane R's gallop (drawn by distance) in the code.
BACK_LOW = (162.0, 172.0, 178.0, 182.0, 186.0)
BACK_LASH = (164.0, 175.0, 182.0, 188.0, 194.0)
STREAM = (170.0, 176.0, 178.0, 180.0, 180.0)


def charge_tail() -> Track:
    return Track([(0, REST), (4, REST), (22, BACK_LOW, "s"), (27, BACK_LASH, "s"), (32, BACK_LOW, "s"), (37, BACK_LASH, "s"), (40, BACK_LOW, "s"),
                  (44, STREAM, "o"), (50, STREAM)])


def charge_body() -> dict:
    return {
        "pitch": Track([(0, 0), (8, 4, "s"), (24, 10, "s"), (34, 11, "s"), (40, 10, "s"), (42, 2, "o"), (44, -4, "o"), (50, -4)]),
        "drop": Track([(0, 0), (8, 3, "s"), (24, 8, "s"), (34, 9, "s"), (40, 9), (42, 5, "o"), (44, 0, "o"), (50, 0)]),
        "hip": Track([(0, 0), (24, -3, "s"), (40, -4, "s"), (42, -1, "o"), (44, 2, "o"), (50, 2)]),
        "dx": Track([(0, 0), (24, -8, "s"), (34, -10, "s"), (40, -11), (42, -2, "o"), (44, 8, "o"), (50, 8)]),
        "head_p": Track([(0, 0), (16, 8, "s"), (34, 12, "s"), (40, 10), (44, -4, "o"), (50, -4)]),
        "head": Track([(0, (0, 0)), (24, (6, 6), "s"), (40, (7, 7)), (44, (4, 1), "o"), (50, (4, 1))]),
        "jaw": Track([(0, 0), (10, 10, "s"), (20, 22, "s"), (24, 17, "s"), (28, 24, "s"), (32, 18, "s"), (36, 25, "s"), (40, 21, "s"), (44, 14), (50, 14)]),
        "nh": Track([(0, (0, 0)), (24, (10, 0), "s"), (40, (12, 0)), (42, (-4, -2), "o"), (44, (-18, -8), "o"), (50, (-18, -8))]),
        "fh": Track([(0, (0, 0)), (24, (8, 0), "s"), (40, (9, 0)), (42, (-3, -2), "o"), (44, (-14, -6), "o"), (50, (-14, -6))]),
        "nf": Track([(0, (0, 0)), (24, (-6, 0), "s"), (40, (-8, 0)), (42, (8, -8), "o"), (44, (24, -16), "o"), (50, (24, -16))]),
        "ff": Track([(0, (0, 0)), (24, (-4, 0), "s"), (40, (-6, 0)), (42, (6, -6), "o"), (44, (20, -12), "o"), (50, (20, -12))]),
        "crest": Track([(0, (0, 0)), (40, (0, 0)), (43, (-3, 1)), (50, (-3, 1))]),
        "tail": Track([(0, 0), (50, 0)]), "tail_w": Track([(0, 0), (50, 0)]), "tail_ph": Track([(0, 0), (50, 0)]), "tail_lag": Track([(0, 0), (50, 0)]),
    }


def n_charge_spec() -> dict:
    base = {"body": charge_body(), "tail": charge_tail()}
    crouch = spaced(base, 0, 24)
    hs = {"tell": _holds_from(crouch, 24) + [3, 2, 3, 2, 3, 3], "strike": [2, 1, 2], "recover": [4]}  # the launch: its middle drawing a 1-tick smear
    assert sum(hs["tell"]) == 40, hs
    nt, ns, nr = len(hs["tell"]), len(hs["strike"]), len(hs["recover"])
    return {
        "name": "n_charge", "body": base["body"], "tail": base["tail"], "ticks": _ticks(hs), "holds": hs["tell"] + hs["strike"] + hs["recover"],
        "mirror": set(), "front_tail": set(), "smear": {},
        "events": {"tell_end": nt, "strike_on": nt, "strike_off": nt + ns, "recover_end": nt + ns + nr - 1},
        "tempo": {"first": [40, 5, 4], "learned": [40, 5, 4]},
        "extra": {"keys": {"crouch": [nt - 6, nt - 1]}, "smears": [nt + 1], "reach_px": 0},
    }


SPECS = {"n_tail": n_tail_spec, "n_charge": n_charge_spec}


# ------------------------------------------------------------------------------------------------ build
def _pose(spec: dict, t: float) -> dict:
    pz = rig46.pose_from(spec["body"], spec["warp"](t) if "warp" in spec else t)
    parts = {k: dict(v) for k, v in rig_pose.convert(pz.p, {"parts": _rig().parts}).items()}
    for n, rot in tail_locals(tuple(spec["tail"].at(t))).items():
        parts[n] = {"rot": rot, "dx": 0.0, "dy": 0.0}
    return parts


def _tip(rig: bake.Rig, parts: dict) -> tuple[float, float]:
    x, y = rig.point("t5", TIP5, parts)
    return x + OFF[0], y + OFF[1]


def _render(rig: bake.Rig, parts: dict, front_tail: bool) -> np.ndarray:
    order = rig.order
    if front_tail:
        tails = [rig.ix[n] for n in TAIL]
        rig.order = [i for i in order if i not in tails] + tails  # the tail passes on the near side: drawn over the legs
    try:
        fr = rig.render(parts, canvas=(CW, CH), offset=OFF)
        # the joint fillers: a link bent far from the drawing's own bend opens a wedge at its joint. Each link is drawn a second time turned HALF way back
        # toward its parent about its own pivot (its own fur pixels, never a new colour), under the real tail: the wedge fills like a bending tail.
        for n in TAIL:
            rot = float(parts.get(n, {}).get("rot", 0.0))
            if abs(rot) < 12.0:
                continue
            half = {k: dict(v) for k, v in parts.items()}
            half[n] = dict(half.get(n, {}))
            half[n]["rot"] = rot * 0.5
            g = rig.render(half, canvas=(CW, CH), offset=OFF, only=[n])
            m = (g[..., 3] > 0) & (fr[..., 3] == 0)
            fr[m] = g[m]
        return fr
    finally:
        rig.order = order


def _crescent(fr: np.ndarray, p0: tuple[float, float], p1: tuple[float, float], bulge: tuple[float, float]) -> np.ndarray:
    """A solid crescent (1 px at the old end growing to 3 px, a 1 px bright core on the thick half) through the tail tip's path, dipping `under` px toward the
    floor in the middle and never below the feet line; the ramp's pale ice (the same two colours as the rake's arc). Painted UNDER the body's pixels."""
    from PIL import ImageDraw
    a = np.array(p0, float)
    b = np.array(p1, float)
    m = 0.5 * (a + b) + np.array(bulge)
    c = 2.0 * m - 0.5 * (a + b)
    n = 40
    pts = []
    for k in range(n + 1):
        u = k / n
        q = (1 - u) ** 2 * a + 2 * (1 - u) * u * c + u * u * b
        pts.append((float(q[0]), float(min(q[1], GROUND_Y - 3))))
    outer = Image.new("L", (CW, CH), 0)
    core = Image.new("L", (CW, CH), 0)
    do, dc = ImageDraw.Draw(outer), ImageDraw.Draw(core)
    for k in range(n):
        w = 1 + int(round(2.0 * (k / (n - 1)) ** 1.2))
        do.line([pts[k], pts[k + 1]], fill=255, width=w)
        if w >= 3:
            dc.line([pts[k], pts[k + 1]], fill=255, width=1)
    mo, mc = np.array(outer) > 0, np.array(core) > 0
    out = fr.copy()
    free = out[..., 3] == 0
    sel_o, sel_c = mo & free, mc & free
    out[sel_o] = (181, 180, 208, 255)
    out[sel_c] = (208, 200, 255, 255)
    return out


RIG: bake.Rig = None  # type: ignore[assignment]


def _ghost(spec: dict, fr: np.ndarray, ticks: tuple[float, ...]) -> np.ndarray:
    """The whip's smear (R's smear50 idea): the tail's links at earlier ticks of its path, ordered-dithered in the ramp's pale ice (older = sparser), painted
    only where the drawing is empty (behind it). Solid pixels, alpha 255, no new colour."""
    out = fr.copy()
    H, W = fr.shape[:2]
    yy, xx = np.mgrid[0:H, 0:W]
    for k, tk in enumerate(ticks):
        g = _rig().render(_pose(spec, float(tk)), canvas=(CW, CH), offset=OFF, only=TAIL)
        m = (g[..., 3] > 0) & (out[..., 3] == 0)
        dense = (k + 1) / (len(ticks) + 1) >= 0.5
        pat = ((xx + yy) % 2 == 0) if dense else ((xx % 2 == 0) & (yy % 2 == 0))
        out[m & pat] = (181, 180, 208, 255)
    return out


def _no_strays(fr: np.ndarray) -> np.ndarray:
    """An opaque pixel with no opaque 8-neighbour (a tail link's fur tip turned far off its joint) is cleared: a lone pixel that lives one drawing
    reads as a flicker (pixel_lint's flicker rule)."""
    a = fr[..., 3] > 0
    p = np.pad(a, 1)
    n = sum(np.roll(np.roll(p, dy, 0), dx, 1) for dy in (-1, 0, 1) for dx in (-1, 0, 1) if dy or dx)[1:-1, 1:-1]
    lone = a & (n == 0)
    out = fr.copy()
    out[lone] = 0
    return out


def build(spec: dict) -> tuple[list[np.ndarray], list[dict], list[tuple[float, float]], list[int]]:
    _rig()
    frames: list[np.ndarray] = []
    poses: list[dict] = []
    tips: list[tuple[float, float]] = []
    shifts: list[int] = []
    for i, t in enumerate(spec["ticks"]):
        parts = _pose(spec, t)
        fr = _render(RIG, parts, i in spec["front_tail"])
        fr = _no_strays(fr)
        tips.append(_tip(RIG, parts))
        poses.append(parts)
        # the feet line: never below it (a limb or the tail swung past the line lifts the drawing by the excess)
        rows = np.where((fr[..., 3] > 0).any(1))[0]
        sh = 0
        if len(rows) and int(rows.max()) > GROUND_Y + 2:
            sh = int(rows.max()) - GROUND_Y
            fr = np.roll(fr, -sh, axis=0)
            fr[-sh:] = 0
        elif len(rows) and int(rows.max()) > GROUND_Y:
            fr[GROUND_Y + 1:] = 0  # a paw 1-2 px past the line (the IK's rounding) is pressed into the snow, never a whole-body 1-px bob
        shifts.append(-sh)
        frames.append(fr)
    # the smears (in unmirrored space; the mirror comes after)
    for i, (a, b, bulge) in spec["smear"].items():
        pa = tips[a]
        pb = tips[b]
        if i in spec["mirror"] and a not in spec["mirror"]:  # the turn: the crescent runs from under him out to the mirrored tip (drawn in the mirrored frame)
            pa = (2 * AX - tips[a][0], tips[a][1])
        frames[i] = _crescent(frames[i], pa, pb, bulge)
    for i, tks in spec.get("ghost", {}).items():
        frames[i] = _ghost(spec, frames[i], tks)
    for i in spec["mirror"]:
        frames[i] = np.ascontiguousarray(frames[i][:, ::-1])
    return frames, poses, tips, shifts


def sockets(i: int, spec: dict, parts: dict, fr: np.ndarray, dy: int) -> dict[str, list[int]]:
    s = clip49.sockets_for(RIG, parts, np.ascontiguousarray(fr[:, ::-1]) if i in spec["mirror"] else fr, dy)
    if i in spec["mirror"]:
        s = {k: [2 * AX - v[0], v[1]] for k, v in s.items()}
    return s


def write(spec: dict, frames: list[np.ndarray], poses: list[dict], shifts: list[int], tips: list[tuple[float, float]], out: Path) -> None:
    out.mkdir(parents=True, exist_ok=True)
    name = spec["name"]
    strip = np.zeros((CH, CW * len(frames), 4), np.uint8)
    for i, f in enumerate(frames):
        strip[:, i * CW:(i + 1) * CW] = f
    Image.fromarray(strip).save(out / f"{name}.png")
    socks = [sockets(i, spec, poses[i], frames[i], shifts[i]) for i in range(len(frames))]
    reach = max(abs(tips[i][0] - AX) for i in range(len(frames)))
    extra = dict(spec["extra"])
    extra["reach_px"] = int(round(reach))
    extra["mirror"] = sorted(spec["mirror"])
    meta = {"cell": [CW, CH], "frames": len(frames), "holds": spec["holds"], "events": spec["events"], "origin": "feet", "ground_y": GROUND_Y, "anchor_x": AX,
            "sockets": socks, "source": "rig bake of the approved drawing (tools/r50n/tracks_new.py on tools/r49r, Run 50 N)", "kind": "motion", "tempo": spec["tempo"]}
    meta.update(extra)
    (out / f"{name}.json").write_text(json.dumps(meta, separators=(",", ":")))
    sys.path.insert(0, str(ROOT / "tools/r45b"))
    import recolour_clip as RC  # noqa: E402
    img = RC.recolour(strip, RC.RAMPS["red"])
    Image.fromarray(img).save(out / f"{name}_red.png")
    subprocess.run([sys.executable, str(ROOT / "tools/r46a/snap_palette.py"), str(out / f"{name}_red.png")], check=True, capture_output=True)
    shutil.copy(out / f"{name}.json", out / f"{name}_red.json")


# ------------------------------------------------------------------------------------------------ looking (3x sheet, per-tick strip, part jumps)
def _on_bg(fr: np.ndarray) -> np.ndarray:
    bg = np.zeros_like(fr)
    bg[..., :3] = (34, 38, 48)
    bg[..., 3] = 255
    bg[GROUND_Y + 1:, :, :3] = (58, 54, 50)
    m = fr[..., 3] > 0
    bg[m] = fr[m]
    bg[:, AX, :3] = np.where(m[:, AX:AX + 1], bg[:, AX:AX + 1, :3], np.array([70, 70, 90], np.uint8))[:, 0]
    return bg


def sheet(frames: list[np.ndarray], holds: list[int], path: Path, cols: int = 6, scale: int = 3) -> None:
    from PIL import ImageDraw
    rows = (len(frames) + cols - 1) // cols
    im = Image.new("RGBA", (cols * CW, rows * (CH + 12)), (20, 20, 26, 255))
    d = ImageDraw.Draw(im)
    for i, f in enumerate(frames):
        x, y = (i % cols) * CW, (i // cols) * (CH + 12)
        im.paste(Image.fromarray(_on_bg(f)), (x, y))
        d.text((x + 3, y + CH), f"{i} h{holds[i]}", fill=(230, 230, 230, 255))
    im.resize((im.width * scale, im.height * scale), Image.NEAREST).save(path)


def tick_strip(frames: list[np.ndarray], holds: list[int], path: Path, t0: int, t1: int, cols: int = 12) -> None:
    from PIL import ImageDraw
    seq = []
    for i, h in enumerate(holds):
        seq += [i] * h
    seq = seq[t0:t1]
    rows = (len(seq) + cols - 1) // cols
    im = Image.new("RGBA", (cols * CW, rows * (CH + 10)), (20, 20, 26, 255))
    d = ImageDraw.Draw(im)
    for k, i in enumerate(seq):
        x, y = (k % cols) * CW, (k // cols) * (CH + 10)
        im.paste(Image.fromarray(_on_bg(frames[i])), (x, y))
        d.text((x + 3, y + CH - 1), f"t{t0 + k} d{i}", fill=(230, 230, 230, 255))
    im.save(path)


def part_jumps(spec: dict, poses: list[dict]) -> list[tuple[int, str, float]]:
    """The largest move of any part between neighbouring drawings (px, its pixel bbox corners through the world transforms; mirrored drawings mirrored)."""
    corners: dict[str, np.ndarray] = {}
    for p in RIG.parts:
        a = np.array(Image.open(bake.RIG_DIR / f"{p['name']}.png").convert("RGBA"))
        ys, xs = np.where(a[..., 3] > 0)
        if len(xs):
            corners[p["name"]] = np.array([[xs.min(), ys.min(), 1], [xs.max(), ys.min(), 1], [xs.min(), ys.max(), 1], [xs.max(), ys.max(), 1]], float).T
    pts: list[dict[str, np.ndarray]] = []
    for i, parts in enumerate(poses):
        W = RIG.worlds(parts)
        d = {}
        for n, c in corners.items():
            q = (W[RIG.ix[n]] @ c)[:2] + np.array([[OFF[0]], [OFF[1]]])
            if i in spec["mirror"]:
                q[0] = 2 * AX - q[0]
            d[n] = q
        pts.append(d)
    out = []
    for i in range(1, len(pts)):
        best, bn = 0.0, ""
        for n in pts[i]:
            m = float(np.max(np.hypot(*(pts[i][n] - pts[i - 1][n]))))
            if m > best:
                best, bn = m, n
        out.append((i, bn, best))
    return out


def main() -> None:
    ship = "--ship" in sys.argv
    names = [a for a in sys.argv[1:] if not a.startswith("--")] or ["n_tail"]
    out = OUT_SHIP if ship else STAGE
    PROOF.mkdir(parents=True, exist_ok=True)
    for name in names:
        spec = SPECS[name]()
        frames, poses, tips, shifts = build(spec)
        write(spec, frames, poses, shifts, tips, out)
        sheet(frames, spec["holds"], PROOF / f"{name}_sheet3x.png")
        tot = sum(spec["holds"])
        tick_strip(frames, spec["holds"], PROOF / f"{name}_ticks.png", 0, tot)
        jumps = part_jumps(spec, poses)
        smears = set(spec["extra"]["smears"])
        worst = max((j for j in jumps if j[0] not in smears and j[0] - 1 not in smears), key=lambda j: j[2])
        print(name, len(frames), "drawings", tot, "ticks", spec["events"], "reach", int(max(abs(t[0] - AX) for t in tips)), "shifts", {i: s for i, s in enumerate(shifts) if s})
        print("  part jumps > 6 px (drawing, part, px):", [(i, n, round(v, 1)) for i, n, v in jumps if v > 6.0])
        print("  worst outside the smears/turn:", worst)


if __name__ == "__main__":
    main()
