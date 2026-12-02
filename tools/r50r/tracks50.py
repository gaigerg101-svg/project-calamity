"""Run 50 R: the motion specs (clip49 spec format: segments of holds, rig_of, second_poses = part transforms per drawing, events, tempo).

gallop: the rotary gallop on the LEAP drawing's jointed rig (tools/r50r/rig_leap50). Footfalls in a 24-tick cycle at 6.5 px/tick (stride 156 px):
far hind 0-7, near hind 2-9, the extended suspension 9-12 (the drawing's own stretch), near fore 12-18, far fore 14-20, the gathered suspension 20-24.
A planted paw is solved by two-bone IK to a point that moves back 6.5 px a tick in the cell (so it stands still on the floor while the body runs), its
lowest pixels on the feet line (iterated on the baked pixels). Every drawing with a planted paw is on ONES (a paw held 2 ticks slides 6.5 px on the
second); only the two suspensions are on twos. Hips and chest bob as two offset balls (the hips lowest in the hind stance, the chest lowest in the
fore stance); the spine flexes in the gather; the head counters the pitch; the tail streams and lags.
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "tools/r49r"))
import bake  # noqa: E402

LEAP50 = HERE / "rig_leap50"
GROUND = 146
_RIG: dict[str, bake.Rig] = {}
_PX: dict[str, np.ndarray] = {}


def rig50() -> bake.Rig:
    if "leap50" not in _RIG:
        _RIG["leap50"] = bake.Rig(LEAP50)
    return _RIG["leap50"]


def _px(rg: bake.Rig, part: str) -> np.ndarray:
    if part not in _PX:
        a = np.array(Image.open(LEAP50 / f"{part}.png").convert("RGBA"))
        ys, xs = np.where(a[..., 3] > 0)
        _PX[part] = np.stack([xs + 0.5, ys + 0.5, np.ones(len(xs))], axis=0)
    return _PX[part]


def _ang(m: np.ndarray) -> float:
    return math.degrees(math.atan2(m[1, 0], m[0, 0]))


# legs: (upper part, lower part, bend side: +1 = the middle joint behind the shoulder->paw line, -1 = in front)
LEGS = {"nf": ("nf_up", "nf_lo", 1), "ff": ("ff_up", "ff_lo", 1), "nh": ("nh_up", "nh_lo", 1), "fh": ("fh_up", "fh_lo", 1)}


def _rest(rg: bake.Rig, up: str, lo: str) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """(shoulder / hip pivot, elbow / hock pivot, the PAD point) in rest cell px. The pad = the centre of the paw's lowest pixels when the lower part
    hangs straight down: ONE fixed pixel of the paw that the IK places (a 'lowest pixels' target jumps between heel and toes as the paw rolls)."""
    key = f"rest:{up}:{lo}"
    if key in _PX:
        S, E, P = _PX[key]
        return S, E, P
    S = np.array(rg.parts[rg.ix[up]]["pivot"], float)
    E = np.array(rg.parts[rg.ix[lo]]["pivot"], float)
    q = _px(rg, lo)
    d = (q[0] - E[0]) ** 2 + (q[1] - E[1]) ** 2
    k = int(d.argmax())
    a = math.atan2(q[1][k] - E[1], q[0][k] - E[0])
    r = math.pi / 2 - a
    c, s = math.cos(r), math.sin(r)
    x, y = q[0] - E[0], q[1] - E[1]
    yr = s * x + c * y
    xr = c * x - s * y
    sel = yr >= yr.max() - 2.0
    px, py = float(xr[sel].mean()), float(yr[sel].max()) - 0.5
    P = np.array([E[0] + c * px + s * py, E[1] - s * px + c * py])  # rotate back by -r
    _PX[key] = (S, E, P)
    return S, E, P


def solve_leg(rg: bake.Rig, pose: dict, leg: str, target: tuple[float, float]) -> None:
    """Two-bone IK: the lower part's pad point (see _rest) to `target` (cell px, before the root offset), writing rot into pose."""
    up, lo, side = LEGS[leg]
    S0, E0, T0 = _rest(rg, up, lo)
    L1, L2 = float(np.linalg.norm(E0 - S0)), float(np.linalg.norm(T0 - E0))
    pose[up] = {"rot": 0.0}
    pose[lo] = {"rot": 0.0}
    W = rg.worlds(pose)
    par = rg.parts[rg.ix[up]]["parent"]
    Wp = W[rg.ix[par]]
    S = (Wp @ np.array([S0[0], S0[1], 1.0]))[:2]
    T = np.array(target, float)
    v = T - S
    lm = L1 + L2
    d = float(np.clip(np.linalg.norm(v), max(abs(L1 - L2) + 0.5, 0.6 * lm), 1e9))  # never folded tighter than 60 %: near full fold the elbow flips
    if d > 0.88 * lm:  # soft IK: the reach eases into full stretch instead of snapping the joint straight (the knee-pop of a hard clamp)
        k = 0.12 * lm
        d = 0.88 * lm + k * (1.0 - math.exp(-(d - 0.88 * lm) / k))
    d = min(d, lm - 0.25)
    base = math.atan2(v[1], v[0])
    A = math.acos(max(-1.0, min(1.0, (L1 * L1 + d * d - L2 * L2) / (2 * L1 * d))))
    a1 = base + side * A
    E = S + L1 * np.array([math.cos(a1), math.sin(a1)])
    a2 = math.atan2(T[1] - E[1], T[0] - E[0])
    r1 = math.degrees(a1 - math.atan2(E0[1] - S0[1], E0[0] - S0[0]))
    r2 = math.degrees(a2 - math.atan2(T0[1] - E0[1], T0[0] - E0[0]))
    pose[up] = {"rot": _wrap(r1 - _ang(Wp))}
    pose[lo] = {"rot": _wrap(r2 - r1)}


def _wrap(a: float) -> float:
    while a > 180.0:
        a -= 360.0
    while a < -180.0:
        a += 360.0
    return a


def contact(rg: bake.Rig, pose: dict, part: str) -> tuple[float, float]:
    """The paw's contact point as baked: the mean column of its lowest pixels (bottom row and the one above) and that row."""
    W = rg.worlds(pose)[rg.ix[part]]
    q = W @ _px(rg, part)
    ymax = float(q[1].max())
    sel = q[1] >= ymax - 1.5
    return float(q[0][sel].mean()), ymax


def pad_at(rg: bake.Rig, pose: dict, leg: str) -> tuple[float, float]:
    """Where the paw's pad point lands as BAKED (rotations quantized to 2 degrees, whole-pixel moves)."""
    up, lo, _ = LEGS[leg]
    _, _, P = _rest(rg, up, lo)
    q = rg.worlds(pose)[rg.ix[lo]] @ np.array([P[0], P[1], 1.0])
    return float(q[0]), float(q[1])


def plant(rg: bake.Rig, pose: dict, leg: str, cx: float, ground: float = GROUND + 0.5, iters: int = 4) -> None:
    """IK the paw's PAD point to column cx on the feet line, corrected on the BAKED pad position (the 2-degree quantum moves a 45 px leg's paw ~1.5 px);
    if a toe or heel then hangs below the line, the target rises by the excess (x kept)."""
    lo = LEGS[leg][1]
    tx, ty = cx, ground
    solve_leg(rg, pose, leg, (tx, ty))
    for _ in range(iters):
        px, py = pad_at(rg, pose, leg)
        y = contact(rg, pose, lo)[1]
        ex = cx - px
        ey = (ground - y) if y > ground + 0.05 else (ground - py if py < ground - 0.6 and y < ground - 0.6 else 0.0)
        if abs(ex) < 0.5 and abs(ey) < 0.5:
            break
        tx += ex
        ty += ey
        solve_leg(rg, pose, leg, (tx, ty))


def _smooth(s: float) -> float:
    s = min(1.0, max(0.0, s))
    return s * s * (3 - 2 * s)


GALLOP = {
    "cycle": 24, "v": 6.5,
    # leg: (touchdown tick, liftoff tick, pad column at touchdown (cell), swing lift px, reach px (fore: forward late in the swing; hind: back early))
    "feet": {"fh": (0, 7, 112.0, 12.0, 0.0), "nh": (2, 9, 106.0, 14.0, 0.0), "nf": (12, 18, 230.0, 18.0, 10.0), "ff": (14, 20, 234.0, 16.0, 10.0)},
    "holds": [1] * 24,  # on ones: every drawing with a planted paw must be (a held drawing slides the paw 6.5 px), and the suspensions move as fast
    "pitch": -10.0, "pitch_bob": 0.5, "dy": 13.0, "hip_bob": 5.0, "chest_bob": 3.5, "flex": 11.0, "hollow": 3.0,
    "stretch": 0.5, "stretch_w": 3.0, "stretch_at": {"nf": 8.0, "ff": 10.0, "nh": 11.5, "fh": 10.0},
}


def gallop_body(t: float, g: dict = GALLOP) -> dict:
    t = t * 24.0 / g["cycle"]  # the body's phases are written for a 24-tick cycle and scale with it
    C = 24.0
    ph = 2 * math.pi / C
    h = g["hip_bob"] * math.cos(ph * (t - 4.5))  # + = down: the hips lowest in the hind stance
    c = g["chest_bob"] * math.cos(ph * (t - 16.0))  # the chest lowest in the fore stance
    gather = max(0.0, math.cos(ph * (t - 22.0)))  # the spine ARCHES in the gathered suspension ...
    stretch = max(0.0, math.cos(ph * (t - 10.0)))  # ... and lies flat, a little hollow, in the stretch
    flex = g["flex"] * gather - g["hollow"] * stretch
    pitch = g["pitch"] + g["pitch_bob"] * math.degrees(math.atan2(c - h, 88.0))
    # the tail streams: a wave down its two links, the base 3 ticks and the tip 6 ticks behind the hips' bob
    hb = lambda lag: math.cos(ph * (t - 4.5 - lag))  # noqa: E731
    return {"__root": {"dy": g["dy"] + 0.5 * (h + c), "pivot": [118, 84]}, "hips": {"rot": pitch - 0.5 * flex}, "chest": {"rot": flex},
            "head": {"rot": -0.7 * (pitch - g["pitch"]) - 0.6 * flex + 4.0 + 2.0 * math.sin(ph * (t - 3.0))},
            "jaw": {"rot": 8.0 + 3.0 * math.sin(ph * (t - 6.0))}, "crest": {"rot": -1.0 * math.sin(ph * (t - 5.0))},
            "t1": {"rot": 4.0 - 0.6 * (pitch - g["pitch"]) + 7.0 * hb(3.0)}, "t5": {"rot": 28.0 + 11.0 * hb(7.0)}}


def gallop_pose(t: float, g: dict = GALLOP) -> dict:
    rg = rig50()
    C, v = g["cycle"], g["v"]
    pose = gallop_body(t, g)
    for _ in range(12):  # the tail streams ABOVE the floor (its heavy tip would hang through it once the body drops into the stance)
        if contact(rg, pose, "t5")[1] <= GROUND - 8.0:
            break
        pose["t5"]["rot"] += 2.0
    for leg in ("fh", "nh", "ff", "nf"):
        td, lo, x0, lift, reach = g["feet"][leg]
        u = (t - td) % C
        st = lo - td
        if u < st:  # stance: the pad moves back v px a tick (stands still on the floor)
            plant(rg, pose, leg, x0 - v * u)
            continue
        # swing: a Hermite curve from the liftoff column to the next touchdown column that LEAVES and ARRIVES near the floor's speed (no step at either
        # end), lifted on a sine; plus the REACH: the forelegs stretch far ahead late in the swing (the extended suspension), the hind legs far back
        # early (the push-off's follow-through), the leap drawing's own long flat line; the gather comes from the curve's tuck and overshoot
        s = (u - st) / (C - st)
        sw = C - st
        x_lo = x0 - v * st
        m = -0.6 * v * sw
        x = x_lo + (x0 - x_lo) * (3 * s * s - 2 * s ** 3) + m * (s ** 3 - 2 * s * s + s) + m * (s ** 3 - s * s)
        y = GROUND + 0.5 - max(lift * math.sin(math.pi * s), 3.0)
        if leg in ("nf", "ff"):
            bump = math.exp(-(((s - 0.78) / 0.16) ** 2)) * _smooth(min(1.0, (1.0 - s) / 0.12))  # peaks late; eased to 0 at touchdown
            x += reach * bump
            y -= 0.35 * reach * bump
        else:
            bump = math.exp(-(((s - 0.2) / 0.16) ** 2)) * _smooth(min(1.0, s / 0.12))  # peaks early; eased from 0 at liftoff
            x -= reach * bump
            y -= 0.4 * reach * bump
        solve_leg(rg, pose, leg, (x, y))
        # the extended suspension: the swinging legs are drawn TOWARD the leap drawing's own stretch (every leg rot 0: forelegs far ahead, hind legs far
        # back), a smooth bump in time around tick 10 that is 0 at every liftoff and touchdown (both ends stay the IK's)
        up, lw, _ = LEGS[leg]
        dt = (t - g["stretch_at"][leg] + C / 2) % C - C / 2
        we = g["stretch"] * math.exp(-((dt / g["stretch_w"]) ** 2)) * _smooth(min(1.0, (u - st) / 3.0)) * _smooth(min(1.0, (C - u) / 4.0))
        if we > 0.01:
            pose[up] = {"rot": (1.0 - we) * float(pose[up]["rot"])}
            pose[lw] = {"rot": (1.0 - we) * float(pose[lw]["rot"])}
        for _ in range(5):  # a swinging paw clears the floor by its LOWEST pixel (a heel or a knee can hang below the pad): >= 3 px
            cy = contact(rg, pose, LEGS[leg][1])[1]
            if cy <= GROUND - 3.0:
                break
            y -= cy - (GROUND - 3.5)
            solve_leg(rg, pose, leg, (x, y))
    return pose


def gallop_spec() -> dict:
    g = GALLOP
    holds = g["holds"]
    starts = [sum(holds[:i]) for i in range(len(holds))]
    poses = {i: gallop_pose(float(t)) for i, t in enumerate(starts)}
    n = len(holds)
    return {"segments": [holds], "rig_of": {i: "leap50" for i in range(n)}, "second_poses": poses, "kind": "loop", "loop": True,
            "stride_px": round(g["v"] * g["cycle"], 1), "events": {"tell_end": 0, "strike_on": 0, "strike_off": n - 1, "recover_end": n - 1},
            "tempo": {"first": [g["cycle"]], "learned": [g["cycle"]]}}


def body_pose(pitch: float, dy: float, flex: float = 0.0, head: float = 8.0, t1: float = 6.0, t5: float = 40.0, jaw: float = 8.0) -> dict:
    return {"__root": {"dy": dy, "pivot": [118, 84]}, "hips": {"rot": pitch - 0.5 * flex}, "chest": {"rot": flex}, "head": {"rot": head},
            "jaw": {"rot": jaw}, "crest": {"rot": 0.0}, "t1": {"rot": t1}, "t5": {"rot": t5}}


def posed(body: dict, feet: dict[str, tuple[float, float | None]]) -> dict:
    """A leap50 drawing: the body, then each leg's pad planted at (x, floor) when y is None, else IK'd to (x, y)."""
    rg = rig50()
    pose = {k: dict(v) for k, v in body.items()}
    for leg in ("fh", "nh", "ff", "nf"):
        x, y = feet[leg]
        if y is None:
            plant(rg, pose, leg, x)
        else:
            solve_leg(rg, pose, leg, (x, y))
    return pose


def _stand(crouch: float, pitch: float, k: int = 0):
    import tracks49  # noqa: E402
    return tracks49.walk_poses(24, crouch=crouch, pitch_extra=lambda ph: pitch)[k]


def _motion(holds: list[int]) -> dict:
    n = len(holds)
    return {"tell_end": 0, "strike_on": 0, "strike_off": n, "recover_end": n - 1}


def gallop_in_spec() -> dict:
    """Walk -> gallop in 3 drawings (4 ticks): the standing rig gathers (front down, haunches sink: the walk's own pose with a lean), CUT by parts on a
    1-tick drawing to the leap drawing's gathered suspension (the gallop's tick 22), then tick 23; the gallop's drawing 0 follows."""
    holds = [2, 1, 1]
    return {"segments": [holds], "rig_of": {1: "leap50", 2: "leap50"}, "pose_list": [_stand(10.0, 5.0, 18), None, None],
            "second_poses": {1: gallop_pose(22.0), 2: gallop_pose(23.0)}, "kind": "motion", "events": _motion(holds),
            "tempo": {"first": [0, sum(holds), 0], "learned": [0, sum(holds), 0]}}


def skid_spec() -> dict:
    """The brake in 4 drawings (7 ticks): the forelegs stab forward and stay planted ahead while the body rocks back onto the haunches (nose up,
    rump down, hind paws under the hips), the tail swings up; then the CUT (a 1-tick drawing) to the standing rig in a low crouch."""
    holds = [1, 1, 1, 4]  # the brake is fast: the leap drawings on ones, the stand held
    b = [body_pose(-22.0, 13.0, head=13.0, t1=10.0, t5=44.0, jaw=10.0), body_pose(-21.0, 14.0, head=12.0, t1=11.0, t5=45.0, jaw=8.0),
         body_pose(-20.0, 14.5, head=11.0, t1=10.0, t5=44.0, jaw=6.0)]
    f = [{"nf": (214.0, None), "ff": (222.0, None), "nh": (112.0, None), "fh": (118.0, None)},
         {"nf": (213.0, None), "ff": (221.0, None), "nh": (111.0, None), "fh": (117.0, None)},
         {"nf": (212.0, None), "ff": (220.0, None), "nh": (110.0, None), "fh": (116.0, None)}]
    return {"segments": [holds], "rig_of": {0: "leap50", 1: "leap50", 2: "leap50"}, "pose_list": [None, None, None, _stand(8.0, -3.0, 0)],
            "second_poses": {i: posed(b[i], f[i]) for i in range(3)}, "kind": "motion", "events": _motion(holds),
            "tempo": {"first": [0, sum(holds), 0], "learned": [0, sum(holds), 0]}}


def coil_pose(k: float, n: int = 8, depth: float = 1.0) -> dict:
    """The coil on the PRONE drawing (Run 46 stagger frame 18, chest and chin on the floor): the haunches rock UP over the front paws (the whole body
    turned 4 degrees about the forepaws' contact: the rump rises ~10 px; it wiggles by lifting 0-2 px), the hind leg counter-turned to keep its foot under, the head held level
    and still (eyes on the target), the tail lashing slowly; depth 0..1 eases in from the drawing as it lies."""
    a = 2 * math.pi * k / n
    rr = depth * 6.0  # a constant turn (the bake quantizes to 2 degrees: a wiggle in the turn would step the whole body); the rump wiggle is a lift
    return {"__root": {"rot": rr, "dx": 0, "dy": -round(depth * (1.0 + 1.0 * math.sin(a))), "pivot": [150, 146]}, "torso": {"rot": 0.0}, "head": {"rot": -rr + 1.2 * math.sin(a - 0.6)},
            "jaw": {"rot": 3.0 + 2.0 * math.sin(2 * a)}, "nf": {"rot": 0.0}, "crest": {"rot": 3.0 * math.sin(a + 0.5)},
            "tail": {"rot": 6.0 + 6.0 * math.sin(a + 1.0)}, "nh": {"rot": -rr - 2.0}}


def coil_spec() -> dict:
    """The coil alone: 8 prone drawings x 3 ticks, a 24-tick loop (lane T loops it while the tell holds: keys.coil, hold [0, 7])."""
    holds = [3] * 8
    n = len(holds)
    return {"segments": [holds], "rig_of": {i: "prone" for i in range(n)}, "second_poses": {i: coil_pose(float(i)) for i in range(n)}, "kind": "loop",
            "loop": True, "keys": {"coil": list(range(n))}, "hold": [0, n - 1], "events": _motion(holds) | {"strike_off": n - 1},
            "tempo": {"first": [sum(holds)], "learned": [sum(holds)]}}


def _fl(pitch: float, dy: float, flex: float = 0.0, head: float = 0.0, jaw: float = 10.0, t1: float = 4.0, t5: float = 20.0, crest: float = 0.0,
        legs: dict[str, tuple[float, float]] | None = None) -> dict:
    """A leap50 flight drawing by hand: body + the four legs' (upper, lower) local rotations (0, 0 = the leap drawing's own stretch)."""
    d = {"__root": {"dy": dy, "pivot": [118, 84]}, "hips": {"rot": pitch - 0.5 * flex}, "chest": {"rot": flex}, "head": {"rot": head}, "jaw": {"rot": jaw},
         "crest": {"rot": crest}, "t1": {"rot": t1}, "t5": {"rot": t5}}
    for leg, (a, b) in (legs or {}).items():
        up, lo, _ = LEGS[leg]
        d[up], d[lo] = {"rot": a}, {"rot": b}
    return d


FLIGHT_HOLDS = {"launch": [1, 1, 1], "loop": [2] * 8, "land": [2, 1, 4]}


def flight_spec() -> dict:
    """ONE flight clip on the leap drawing's jointed rig, for every flight path (lane T maps them): 3 launch drawings (the hind legs still pushing back
    and down, the forelegs reaching up and forward, the body rising nose-up), a LOOPED middle of 8 drawings (hold [3, 10]: the long flat stretch, the
    legs paddling a few degrees, the tail streaming in a wave, the jaw working) that a long flight cycles through at 2-3 ticks a drawing instead of
    stretching six drawings to 7 ticks each, and 3 landing drawings: the forelegs reach down, plant, and the squash is the legs FOLDING (elbows and
    hocks bend, the body drops onto them), never a root scale. Landing 1-2 plant the forepaws on the feet line (IK)."""
    import math as m
    h = FLIGHT_HOLDS
    poses: dict[int, dict] = {}
    poses[0] = _fl(-8.0, 4.0, head=4.0, jaw=8.0, t1=6.0, t5=26.0, legs={"nf": (-6.0, -2.0), "ff": (-4.0, -2.0), "nh": (-12.0, -6.0), "fh": (-10.0, -4.0)})
    poses[1] = _fl(-6.0, 3.0, head=3.0, jaw=10.0, t1=5.0, t5=24.0, legs={"nf": (-4.0, -2.0), "ff": (-3.0, -2.0), "nh": (-8.0, -4.0), "fh": (-6.0, -2.0)})
    poses[2] = _fl(-4.0, 2.0, head=2.0, jaw=12.0, t1=4.0, t5=22.0, legs={"nf": (-2.0, 0.0), "ff": (-2.0, 0.0), "nh": (-4.0, -2.0), "fh": (-2.0, -2.0)})
    n_loop = len(h["loop"])
    for k in range(n_loop):
        a = 2 * m.pi * k / n_loop
        poses[3 + k] = _fl(-4.0, 2.0 + round(0.8 * m.sin(a + 0.8)), head=1.0 * m.sin(a - 0.5), jaw=12.0 + 3.0 * m.sin(2 * a),
                           t1=4.0 + 1.0 * m.sin(a - 1.0), t5=20.0 + 2.0 * m.sin(a - 2.0), crest=1.0 * m.sin(a),
                           legs={"nf": (1.5 * m.sin(a), 2.0 * m.sin(a - 0.6)), "ff": (1.5 * m.sin(a + 0.9), 2.0 * m.sin(a + 0.3)),
                                 "nh": (1.5 * m.sin(a + m.pi), 1.5 * m.sin(a + m.pi - 0.6)), "fh": (1.5 * m.sin(a + m.pi + 0.9), 1.5 * m.sin(a + m.pi + 0.3))})
    i0 = 3 + n_loop
    # the landing: reach (close to the loop's pose), the forepaws strike the floor (1 tick), the squash held: legs folded, body dropped onto them.
    # FK on the leap drawing's own leg line (a straight fore leg is lower rot +9, a straight hind -21 from the rest angles); a planted leg's upper
    # angle is searched so its lowest pixel sits on the feet line (IK near full stretch bends the leg and jumps: Run 50 R, 18:39)
    rg = rig50()

    def fk(body: dict, legs: dict[str, tuple[float, float]], plant_legs: tuple[str, ...] = ()) -> dict:
        pose = {k: dict(v) for k, v in body.items()}
        for leg, (ru, rl) in legs.items():
            up, lo, _ = LEGS[leg]
            pose[up], pose[lo] = {"rot": ru}, {"rot": rl}
        for leg in plant_legs:
            up, lo, _ = LEGS[leg]
            base = float(pose[up]["rot"])
            best = None
            for dd in range(-30, 31, 2):
                pose[up] = {"rot": base + dd}
                y = contact(rg, pose, lo)[1]
                if y <= GROUND + 0.5 and (best is None or y > best[1]):
                    best = (base + dd, y)
            pose[up] = {"rot": best[0] if best else base}
        return pose

    poses[i0] = fk(body_pose(-4.0, 3.0, head=-1.0, t1=5.0, t5=21.0, jaw=12.0), {"nf": (0.0, 0.0), "ff": (0.0, 0.0), "nh": (-2.0, 0.0), "fh": (-2.0, 0.0)})
    poses[i0 + 1] = fk(body_pose(-1.0, 6.0, flex=2.0, head=-3.0, t1=8.0, t5=26.0, jaw=12.0), {"nf": (18.0, 0.0), "ff": (16.0, 0.0), "nh": (-22.0, 4.0), "fh": (-20.0, 4.0)},
                       ("nf", "ff"))
    # the squash: the forelegs fold (elbows bend) under the dropping chest; the hind legs are still swinging down (the recover's standing drawing plants them)
    poses[i0 + 2] = fk(body_pose(0.0, 10.0, flex=5.0, head=-5.0, t1=10.0, t5=30.0, jaw=8.0), {"nf": (30.0, -12.0), "ff": (28.0, -12.0), "nh": (-38.0, 10.0), "fh": (-36.0, 10.0)},
                       ("nf", "ff"))
    holds = h["launch"] + h["loop"] + h["land"]
    n = len(holds)
    # the forepaws' strike to the floor (landing drawing 2, 1 tick) carries a smear: the fore legs at the reach drawing's angles, dithered pale, behind
    return {"segments": [h["launch"], h["loop"], h["land"]], "rig_of": {i: "leap50" for i in range(n)}, "second_poses": poses, "kind": "motion",
            "hold": [3, 3 + n_loop - 1], "keys": {"land": [n - 1]}, "smears": [i0 + 1],
            "smear50": {i0 + 1: {"from": [poses[i0]], "parts": ["nf_up", "nf_lo", "ff_up", "ff_lo"]}},
            "events": {"tell_end": 3, "strike_on": 3, "strike_off": 3 + n_loop, "recover_end": n - 1},
            "tempo": {"first": [sum(h["launch"]), sum(h["loop"]), sum(h["land"])], "learned": [sum(h["launch"]), sum(h["loop"]), sum(h["land"])]}}


def pounce_spec() -> dict:
    """The pounce (and the flame pounce: one clip, the red twin is the tell flash), re-baked on the spacing rule and ending its tell in the COIL.
    tell (48 ticks at first meeting = lane T's table): the standing rig crouches (Run 46's own crouch tracks, Run 49's samples, every drawing on twos),
    a 1-tick drawing CUTS by parts onto the prone drawing (the coil entering, haunches half up), then the coil loop (the coil clip's 8 drawings, keys.coil,
    hold range: lane T holds it >= 50 % of the tell). strike (16): a 1-tick cut onto the leap drawing's jointed rig = the flight clip's launch, its
    stretch on twos, the reach. recover (28): the forepaws strike the floor (1-tick smear), the squash held (the key pose), a 1-tick cut to the standing
    rig's landing absorb, the rise on twos (Run 46's own tracks). No root scale anywhere (Run 49 squashed the push-off and the contact with a root sx)."""
    import tracks49  # noqa: E402
    base = tracks49.pounce_spec()
    base["tracks"]["jaw"] = tracks49._scaled(base["tracks"]["jaw"], 0.8)  # the growl opens 6 px in one crouch drawing: a little less
    base["tracks"]["tail"] = tracks49._scaled(base["tracks"]["tail"], 0.25)
    if "tail_w" in base["tracks"]:
        base["tracks"]["tail_w"] = tracks49._scaled(base["tracks"]["tail_w"], 0.5)  # and its wave  # Run 46's landing whips the tail 16 px a drawing: a third of the swing
    fl = flight_spec()["second_poses"]
    crouch = [0, 5, 9, 12, 15, 17, 20, 22]  # Run 49's tell drawings' sample ticks on Run 46's crouch (0-32)
    rise = [51, 52, 53, 54, 55, 56, 58, 60, 62, 64, 66, 68, 69, 70, 71, 72, 73, 74, 75]  # Run 46's absorb and rise (48-76): the cut, the fast parts on ones
    tell = [1] + [2] * 7 + [1] + [4] * 8  # drawing 0 one tick: at the flame's 50-tick tell the stretch would hold the first crouch drawing 3
    strike = [1, 1, 1, 2, 2, 3, 2, 2, 2]  # the apex (drawing 22, the loop's middle) held 3: a key pose
    recover = [1, 3, 1] + [1] * 5 + [2] * 5 + [1] * 8  # the strike smear, the squash (key), the cut, the absorb on ones, the rise on twos, the stand-up on ones
    holds = tell + strike + recover
    starts = [sum(holds[:i]) for i in range(len(holds))]
    rig_of: dict[int, str] = {}
    second: dict[int, dict] = {}
    shift: dict[int, float] = {}
    i = 0
    for k, st in enumerate(crouch):  # 0-7 standing crouch
        shift[i] = float(st) - starts[i]
        i += 1
    rig_of[i], second[i] = "prone", coil_pose(0.0, depth=0.5)  # 8: the cut onto the prone drawing
    i += 1
    coil0 = i
    for k in range(8):  # 9-16: the coil loop
        rig_of[i], second[i] = "prone", coil_pose(float(k))
        i += 1
    for src in (0, 1, 2, 3, 5, 7, 9, 10, 11):  # 17-25: launch (cut on 17), the stretch, the reach
        rig_of[i], second[i] = "leap50", fl[src]
        i += 1
    for src in (12, 13):  # 26 the strike smear, 27 the squash
        rig_of[i], second[i] = "leap50", fl[src]
        i += 1
    for st in rise:  # 28-38: the cut to the standing rig's absorb, the rise
        shift[i] = float(st) - starts[i]
        i += 1
    n = len(holds)
    assert i == n, (i, n)
    nt, ns = len(tell), len(strike)
    fsm = flight_spec()["smear50"]
    return {"tracks": base["tracks"], "segments": [tell, strike, recover], "rig_of": rig_of, "second_poses": second, "sample_shift": shift,
            "keys": {"coil": list(range(coil0, coil0 + 8)), "apex": [nt + 5], "land": [nt + ns + 1]}, "hold": [coil0, coil0 + 7], "smears": [nt + ns],
            "smear50": {nt + ns: list(fsm.values())[0]},
            "events": {"tell_end": nt, "strike_on": nt, "strike_off": nt + ns, "recover_end": n - 1},
            "tempo": {"first": [sum(tell), sum(strike), sum(recover)], "learned": [38, sum(strike), sum(recover)]}}


def rake_spec() -> dict:
    """The rake (rake1) re-baked on the spacing rule from Run 49's own tracks (tools/r49r/tracks49.py rake_tracks "hi": the rear-up lean, the paw drawn back
    in the clear air under the chest, the low forward rake that leads the lunge). tell 30: 28 drawings, the lean and the draw-back on ones (Run 49: 11 drawings, holds up to 5);
    strike 10: the crescent smear (1 tick), the overshoot (1), the HIT held 4 (the key pose), the settle on twos; recover 26: 26 drawings on ones
    (Run 49: holds up to 4). The tail's swing halved (Run 49's tail tip jumped 20 px between drawings)."""
    import tracks49  # noqa: E402
    tr = tracks49.rake_tracks("hi")
    tr["tail"] = tracks49._scaled(tr["tail"], 0.35)
    tell = [1] * 30  # the lean and the draw-back on ones
    strike = [1, 1, 2, 1, 1, 1, 1, 1, 1]  # smear, overshoot, the HIT held (key), the settle on ones
    recover = [1] * 25  # 25 drawings for the table's 26 ticks: a sum equal to the table puts every boundary on a whole tick, where float error in
    # R46Look._a_frame doubles one drawing and skips the next (measured: 18/26*26 = 17.999...)
    samples = [float(k) for k in range(30)] + [30.0, 31.0, 32.0, 34.0, 35.0, 36.0, 37.0, 38.0, 39.0] + [40.0 + k * 26.0 / 25.0 for k in range(25)]
    holds = tell + strike + recover
    starts = [sum(holds[:i]) for i in range(len(holds))]
    shift = {i: samples[i] - starts[i] for i in range(len(holds))}
    nt = len(tell)
    arc = {nt: {"from": 28.5, "to": 30.0}, nt + 1: {"from": 29.6, "to": 31.0}}
    stretch = {nt: 1.04, nt + 1: 1.16, nt + 2: 1.14, nt + 3: 1.10, nt + 4: 1.06, nt + 5: 1.03}  # the arm's stretch lets go over 3 drawings
    extra = {i: {"nf_up": {"sy": v}, "nf_lo": {"sy": v}} for i, v in stretch.items()}
    n = len(holds)
    return {"tracks": tr, "segments": [tell, strike, recover], "sample_shift": shift, "arc": arc, "extra": extra, "smear": {},
            "keys": {"hit": [nt + 2]}, "smears": [nt, nt + 1], "recock": [15, 24],  # Run 49's recock [4, 7] = ticks 15-24 of the tell
            "events": {"tell_end": nt, "strike_on": nt, "strike_off": nt + len(strike), "recover_end": n - 1},
            "tempo": {"first": [30, 10, 26], "learned": [16, 10, 26]}}


BALL_DIR = HERE.parents[0] / "r49r" / "rig_ball"


def _ball_grounded(pose: dict) -> dict:
    """The ball's lowest pixel put on the feet line (a spiked ball bobs a little as it rolls): the root dy found on the baked pixels."""
    if "ball" not in _RIG:
        _RIG["ball"] = bake.Rig(BALL_DIR)
    rg = _RIG["ball"]
    pose = {k: dict(v) for k, v in pose.items()}
    pose.setdefault("__root", {"dx": 0, "dy": 0, "pivot": [133.6, 93.0]})
    pose["__root"]["dy"] = 0
    a = rg.render(pose)
    ys = np.where(a[..., 3] > 0)[0]
    pose["__root"]["dy"] = float(GROUND - int(ys.max())) if len(ys) else 0.0
    return pose


def roll_spec() -> dict:
    """The ball (roll, roll_red, roll_gold) with the CURL-IN on the rig: Run 49 kept Run 46's own model-drawn curl frames (they boil) and played them backwards
    for the uncurl. Now: the standing rig crouches (Run 46's crouch tracks, on twos) to its deepest point (a key held 4), a 1-tick CUT by parts onto the
    curled-ball drawing OPENED (its head turned 32 degrees off the ball, its tail 44, the whole ball rolled back 48: the cat tumbling forward), which closes
    evenly on ones as the ball rolls forward into its first spin drawing (held 4); the spin is Run 49's (22 drawings, one turn, per-part lag); the uncurl is the
    curl-in's drawings backwards, a 1-tick cut to the standing crouch and the rise on twos. 59 drawings (a clip strip stays <= 16384 px wide)."""
    import tracks49  # noqa: E402
    sys.path.insert(0, str(HERE.parents[0] / "r49r"))
    import make_ball as MB  # noqa: E402
    base = tracks49.pounce_spec()
    crouch = [0.0, 5.0, 9.0, 12.0, 15.0, 17.0, 20.0, 22.0, 24.0, 26.0, 28.0]
    nc = 8

    def curl(u: float) -> dict:
        e = u  # an even close: the spin that follows keeps the same speed
        return _ball_grounded({"hub": {"rot": -48.0 * (1.0 - e)}, "head": {"rot": -32.0 * (1.0 - e)}, "tail": {"rot": 44.0 * (1.0 - e)}, "spikes": {"rot": 0.0},
                               "__root": {"dx": 0, "dy": 0, "pivot": [133.6, 93.0]}})

    curls = [curl(k / nc) for k in range(nc)]
    spin = [_ball_grounded(MB.spin_pose(k)) for k in range(MB.N)]
    rise = [28.0, 24.0, 20.0, 17.0, 14.0, 11.0, 8.0, 4.0, 0.0]
    tell = [2] * 10 + [4] + [1] * nc + [4]
    strike = list(MB.SPIN_HOLDS)
    recover = [1] * nc + [1] + [2] * 8
    holds = tell + strike + recover
    starts = [sum(holds[:i]) for i in range(len(holds))]
    rig_of: dict[int, str] = {}
    second: dict[int, dict] = {}
    shift: dict[int, float] = {}
    i = 0
    for s in crouch:
        shift[i] = s - starts[i]
        i += 1
    for c in curls:
        rig_of[i], second[i] = "ball", c
        i += 1
    rig_of[i], second[i] = "ball", spin[0]  # the closed ball, held: the spin starts from it
    i += 1
    nt = i
    for s in spin:
        rig_of[i], second[i] = "ball", s
        i += 1
    ns = i - nt
    for c in reversed(curls):
        rig_of[i], second[i] = "ball", c
        i += 1
    for s in rise:
        shift[i] = s - starts[i]
        i += 1
    n = len(holds)
    assert i == n, (i, n)
    return {"tracks": base["tracks"], "segments": [tell, strike, recover], "rig_of": rig_of, "second_poses": second, "sample_shift": shift,
            "keys": {"windup": [10], "ball": [nt - 1]}, "hold": [nt, nt + ns - 1], "center_above_ground": 53,
            "events": {"tell_end": nt, "strike_on": nt, "strike_off": nt + ns, "recover_end": n - 1},
            "tempo": {"first": [40, 52, 30], "learned": [26, 52, 30]}}


def flinch_spec() -> dict:
    """A hit flinch on the standing rig (the one approved drawing): the head snaps back and up, the jaw opens in a snarl, the front lifts and the body
    recoils a few px, the crest flares, the tail jerks; then it settles back to the stance. 14 ticks: the snap on ones (the hit pose held 2, the key),
    the settle on twos. A one-shot overlay for a hit taken outside an attack (red twin for the hit flash: no modulate)."""
    sys.path.insert(0, str(HERE.parents[0] / "r46a"))
    from rig46 import Track  # noqa: E402
    tr = {
        "pitch": Track([(0, 0), (2, -5), (6, -4, "s"), (14, 0, "s")]),
        "dx": Track([(0, 0), (2, -4), (6, -3, "s"), (14, 0, "s")]),
        "drop": Track([(0, 0), (2, 1), (14, 0, "s")]),
        "head_p": Track([(0, 0), (2, -7), (6, -5, "s"), (14, 0, "s")]),
        "jaw": Track([(0, 0), (2, 10), (6, 8, "s"), (14, 0, "s")]),
        "tail": Track([(0, 0), (3, 2, "s"), (8, -0.5, "s"), (14, 0, "s")]),
        "tail_w": Track([(0, 2), (14, 2)]),
        "tail_ph": Track([(0, 0), (14, 0.5, "l")]),
        "tail_lag": Track([(0, 3), (14, 3)]),
        "crest": Track([(0, (0, 0)), (2, (-1, -1)), (8, (0, 0)), (14, (0, 0))]),
    }
    holds = [1, 1, 1, 1, 1, 2, 2, 2, 3]
    samples = [0.0, 1.0, 2.0, 3.0, 4.0, 5.0, 7.0, 9.0, 11.0]
    starts = [sum(holds[:i]) for i in range(len(holds))]
    n = len(holds)
    return {"tracks": tr, "segments": [holds], "sample_shift": {i: samples[i] - starts[i] for i in range(n)}, "kind": "motion",
            "keys": {"hit": [2]}, "events": {"tell_end": 0, "strike_on": 0, "strike_off": n, "recover_end": n - 1},  # the snap on ones, the settle on twos
            "tempo": {"first": [0, sum(holds), 0], "learned": [0, sum(holds), 0]}}


def turn_spec() -> dict:
    """The turn-around on the standing rig (a side-view drawing has no front view: the 2D trick): the body GATHERS (forepaws step back, hind paws step in,
    a crouch, the head dips and tucks, the tail curls up) to its most compact pose, the sprite flips there (events.tell_end = the flip drawing: the game
    sets the new facing when it reaches it), and the same drawings play back out the other way. 12 drawings, 14 ticks, on ones but the tuck (2 + 2)."""
    sys.path.insert(0, str(HERE.parents[0] / "r46a"))
    from rig46 import Track  # noqa: E402
    tr = {
        "nf": Track([(0, (0, 0)), (3, (-7, -2), "s"), (6, (-15, 0), "s")]),
        "ff": Track([(0, (0, 0)), (3, (-6, -2), "s"), (6, (-12, 0), "s")]),
        "nh": Track([(0, (0, 0)), (2, (4, -3), "s"), (5, (12, -2), "s"), (6, (14, 0), "s")]),
        "fh": Track([(0, (0, 0)), (2, (3, -2), "s"), (5, (9, -2), "s"), (6, (11, 0), "s")]),
        "drop": Track([(0, 0), (6, 7, "s")]),
        "pitch": Track([(0, 0), (6, 5, "s")]),
        "head_p": Track([(0, 0), (6, 11, "s")]),
        "jaw": Track([(0, 0), (6, 2)]),
        "tail": Track([(0, 0), (6, 5, "s")]),
        "tail_w": Track([(0, 2), (6, 2)]),
        "tail_ph": Track([(0, 0), (6, 0.8, "l")]),
        "tail_lag": Track([(0, 2), (6, 2)]),
    }
    samples = [1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 6.0, 5.0, 4.0, 3.0, 2.0, 1.0]
    holds = [1, 1, 1, 1, 1, 2, 2, 1, 1, 1, 1, 1]
    starts = [sum(holds[:i]) for i in range(len(holds))]
    n = len(holds)
    return {"tracks": tr, "segments": [holds[:6], holds[6:], []], "sample_shift": {i: samples[i] - starts[i] for i in range(n)}, "kind": "motion",
            "keys": {"flip": [6]}, "events": {"tell_end": 6, "strike_on": 6, "strike_off": n, "recover_end": n - 1},
            "tempo": {"first": [7, 7, 0], "learned": [7, 7, 0]}}


SPECS = {"turn": (turn_spec, []), "flinch": (flinch_spec, ["red"]), "roll": (roll_spec, ["red", "gold"]), "rake1": (rake_spec, ["red", "gold"]), "pounce": (pounce_spec, ["red"]), "flight": (flight_spec, ["red"]), "gallop": (gallop_spec, ["red"]), "gallop_in": (gallop_in_spec, []), "skid": (skid_spec, []), "coil": (coil_spec, ["red"])}


def walk_spec() -> dict:
    """The stalking walk on ones: Run 49's own gait (tools/r49r/tracks49.py walk_poses: 28 px half-stride, 62 % stance, a 6 px stalking crouch) sampled at
    every tick of its 64-tick cycle instead of 24 drawings on 3-3-2 (a planted paw held 3 ticks slid 4 px at 1.4 px a tick). stride_px for lane T's
    distance-driven gait: 1.4 x 64 = 89.6."""
    import tracks49  # noqa: E402
    n = 64
    return {"pose_list": tracks49.walk_poses(n), "segments": [[1] * n], "kind": "loop", "loop": True, "stride_px": 89.6,
            "events": {"tell_end": 0, "strike_on": 0, "strike_off": n - 1, "recover_end": n - 1}, "tempo": {"first": [n], "learned": [n]}}


SPECS["walk"] = (walk_spec, [])


def idle_spec() -> dict:
    """The breathing idle (seen between every attack): Run 49's own tracks (tools/r49r/tracks49.py idle_spec: the head lags the breath, the jaw, the tail,
    the crest) sampled 64 times across its 96-tick breath on 2-1-2-1 holds (Run 49: 16 drawings of 5-8 ticks; the re-timer's split hit the 64-drawing
    strip cap and left 5-8 tick holds): every hold <= 2."""
    import tracks49  # noqa: E402
    base = tracks49.idle_spec()
    holds = [2, 1] * 32
    n = len(holds)
    return {"tracks": base["tracks"], "segments": [holds], "kind": "idle", "events": {"tell_end": 0, "strike_on": 0, "strike_off": n - 1, "recover_end": n - 1},
            "tempo": {"first": [96], "learned": [96]}}


SPECS["idle"] = (idle_spec, [])


def coil_wall_spec() -> dict:
    """The wall-launch / dive coil: the CLING compressed on the wall drawing's own rig (the body sinks 6 px down the wall, the hind legs draw up under it,
    the head pulls in, the forearm tucks, the tail lashes slowly), a 24-tick loop of 8 x 3 (keys.coil, hold [0, 7]) that lane T holds through the
    wall-launch tell and the dive's hang. Wall meta (origin "wall", ground_y 112, anchor_x 136) as Run 49's cling."""
    import math as m
    n = 8
    second = {}
    for k in range(n):
        a = 2 * m.pi * k / n
        second[k] = {"torso": {"rot": 4.0}, "head": {"rot": -8.0 + 2.0 * m.sin(a - 0.6)}, "jaw": {"rot": 3.0 + 2.0 * m.sin(2 * a)}, "arm": {"rot": -10.0 + 2.0 * m.sin(a)},
                     "hind": {"rot": 20.0 + 2.0 * m.sin(a + 0.5)}, "fhind": {"rot": 14.0}, "crest": {"rot": 2.0 * m.sin(a + 0.5)}, "tail": {"rot": 10.0 + 5.0 * m.sin(a - 1.0)},
                     "__root": {"dx": 0, "dy": 6.0 - round(1.0 * m.sin(a)), "pivot": [90, 120]}}
    holds = [3] * n
    return {"segments": [holds], "rig_of": {i: "wall" for i in range(n)}, "second_poses": second, "kind": "loop", "loop": True, "tracks": {}, "no_ground": True,
            "keys": {"coil": list(range(n))}, "hold": [0, n - 1], "meta_extra": {"ground_y": 112, "anchor_x": 136, "origin": "wall"},
            "events": {"tell_end": 0, "strike_on": 0, "strike_off": n - 1, "recover_end": n - 1}, "tempo": {"first": [sum(holds)], "learned": [sum(holds)]}}


SPECS["coil_wall"] = (coil_wall_spec, ["red"])


def _retimed(name: str) -> dict:
    import retime  # noqa: E402
    return retime.add_smears(retime.retime(name)[0])


# Run 49's clips re-timed on the spacing rule (tools/r50r/retime.py builds them; these entries let the meters read their poses)
SPECS.update({"slam": (lambda: _retimed("slam"), ["red"]), "roar": (lambda: _retimed("roar"), ["red"]), "climb": (lambda: _retimed("climb"), ["red"])})
for _nm, _tags in (("stagger", ["red"]), ("throw", ["red"]), ("death", []), ("plea_in", []), ("plea", []), ("cling", ["red"])):
    SPECS[_nm] = ((lambda n=_nm: _retimed(n)), _tags)
