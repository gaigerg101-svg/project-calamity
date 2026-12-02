"""Run 49 R: new motion tracks (rig46 Track format, ticks at the first-meeting tempo) keyed by RESEARCH.md s.1:
one clear anticipation, the paw on an ARC, a 1-tick overshoot, the hit drawing held longest of the strike, the longest recovery,
the tail 3-6 ticks behind (tail_lag), a smear for the big gap. Poses go through rig46.pose_from (IK paws, front pitch, tail chain).
Convention: pitch + = nose down; nf = paw target offset from the planted rest paw; tail + = lifts; jaw deg."""
from __future__ import annotations

import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "r46a"))
from rig46 import Track  # noqa: E402

# rake1: tell 30, strike 10, recover 26 (first meeting); learned tempo warps each segment, the proportions stay
RAKE_HOLDS = {
    "tell": [5, 4, 3, 3, 2, 3, 2, 3, 2, 1, 2],  # 30: slow in, the peak held with a 1-tick quiver, never three alike
    "strike": [1, 1, 5, 3],  # 10: smear, overshoot, the HIT (held longest), settle
    "recover": [4, 3, 3, 2, 3, 2, 3, 2, 2, 1, 1],  # 26: the longest phase
}


def rake_tracks(variant: str = "hi") -> dict:
    tr = _rake_base()
    if variant == "up":  # the paw rises BACK and UP on a clean extended arm (above the back line), then chops down and forward on an arc
        tr["nf"] = Track([(0, (0, 0)), (6, (-10, -14), "s"), (14, (-28, -44), "s"), (22, (-40, -70), "s"), (26, (-42, -76)), (29, (-43, -79)),
                          (30, (22, -66), "i"), (31, (52, -6), "o"), (32, (45, -4)), (40, (43, -3), "s"), (48, (24, -8), "s"), (56, (6, -3), "s"), (66, (0, 0), "s")])
        tr["nf_r"] = Track([(0, 0), (22, 30, "s"), (29, 36), (30, 10, "i"), (31, 22, "o"), (32, 14), (40, 10, "s"), (52, 2, "s"), (66, 0, "s")])
    if variant == "hi":
        # round 2 (the lead's gate, 13:08). A paw raised ABOVE the chest line in clear air is not possible from the one standing drawing (the arm turns into a lump over the
        # fur: tried, kept as the "up" variant); so the anticipation is a REAR-UP LEAN (front rises 25 px, haunches sink, head up, tail up) with the near paw drawn back and lifted
        # 35 px off the ground in the gap under the chest (clear air), and the strike is a low forward rake that leads the lunge: chest + head +16 px, hips drop, the hind legs
        # push (planted paws, the hips travel), the arm stretched 12-16 % on the overshoot; recovery drags back on the ground, the chest settles back with a small overshoot.
        # The high paw comes with the rear-up SECOND drawing (the roar/slam rear, cut into the same parts). Timings unchanged.
        tr["pitch"] = Track([(0, 0), (8, -4, "s"), (22, -14, "s"), (29, -16), (30, 0, "i"), (31, 12, "o"), (32, 11), (40, 10, "s"), (46, 3, "s"), (52, -3, "s"), (58, 1, "s"), (66, 0, "s")])
        tr["dx"] = Track([(0, 0), (22, -8, "s"), (29, -9), (30, 3, "o"), (31, 16, "o"), (32, 15), (40, 15, "s"), (48, 9, "s"), (54, 1, "s"), (58, -2, "s"), (66, 0, "s")])
        tr["drop"] = Track([(0, 0), (24, 5, "s"), (29, 5), (31, 8, "o"), (40, 8, "s"), (50, 2, "s"), (66, 0, "s")])
        tr["head_p"] = Track([(0, 0), (22, -8, "s"), (29, -9), (31, -13, "o"), (36, -15, "s"), (44, -11, "s"), (52, -3, "s"), (60, 1, "s"), (66, 0, "s")])  # the head stays UP and clear of the arm at the hit (round 3: two snouts)
        tr["nf"] = Track([(0, (0, 0)), (6, (-8, -8), "s"), (14, (-28, -18), "s"), (22, (-44, -28), "s"), (26, (-47, -32)), (29, (-48, -34)),
                          (29.5, (-6, -3), "i"), (30, (20, -14), "o"), (31, (96, -2), "o"), (32, (88, -2)), (40, (86, -1), "s"), (46, (50, 0), "s"), (52, (20, 0), "s"), (58, (4, 0), "s"), (62, (-3, 0), "s"), (66, (0, 0), "s")])
        tr["nf_r"] = Track([(0, 0), (22, 25, "s"), (29, 30), (30, 10, "i"), (31, -10, "o"), (32, -6), (40, -4, "s"), (52, 2, "s"), (66, 0, "s")])
        tr["jaw"] = Track([(0, 0), (20, 6, "s"), (29, 12), (31, 34, "o"), (38, 28, "s"), (46, 10, "s"), (56, 2, "s"), (66, 0, "s")])
    return tr


def _rake_base() -> dict:
    return {
        "pitch": Track([(0, 0), (8, -3, "s"), (22, -8, "s"), (29, -9), (30, 3, "o"), (31, 10, "o"), (32, 9), (40, 8, "s"), (52, 4, "s"), (66, 0, "s")]),
        "dx": Track([(0, 0), (22, -5, "s"), (29, -6), (30, 1, "o"), (31, 7, "o"), (32, 6), (40, 6, "s"), (52, 3, "s"), (66, 0, "s")]),
        "drop": Track([(0, 0), (24, 2, "s"), (29, 2), (31, 1, "o"), (40, 1, "s"), (66, 0, "s")]),
        "nf": Track([(0, (0, 0)), (6, (-9, -5), "s"), (14, (-30, -12), "s"), (22, (-46, -20), "s"), (26, (-50, -25)), (29, (-52, -28)),
                     (30, (6, -14), "i"), (31, (52, -6), "o"), (32, (46, -4)), (40, (44, -3), "s"), (48, (24, -8), "s"), (56, (6, -3), "s"), (66, (0, 0), "s")]),
        "nf_r": Track([(0, 0), (22, 18, "s"), (29, 24), (30, 0, "i"), (31, 22, "o"), (32, 14), (40, 10, "s"), (52, 2, "s"), (66, 0, "s")]),
        "head_p": Track([(0, 0), (22, 5, "s"), (29, 7), (31, -5, "o"), (36, -2), (52, 2, "s"), (66, 0, "s")]),
        "jaw": Track([(0, 0), (20, 6, "s"), (29, 10), (31, 32, "o"), (38, 26, "s"), (46, 10, "s"), (56, 2, "s"), (66, 0, "s")]),
        "tail": Track([(0, 0), (14, 5, "s"), (26, 9, "s"), (33, -6, "o"), (46, 8, "s"), (58, -2, "s"), (66, 0, "s")]),
        "tail_w": Track([(0, 2), (26, 4), (36, 6), (50, 4), (66, 2)]),
        "tail_ph": Track([(0, 0), (66, 7.0, "l")]),
        "tail_lag": Track([(0, 4), (66, 4)]),
        "crest": Track([(0, (0, 0)), (29, (0, 0)), (31, (-3, 2)), (35, (2, -1)), (44, (-1, 1)), (52, (0, 0)), (66, (0, 0))]),
    }


def rake_spec(variant: str = "hi") -> dict:
    h = RAKE_HOLDS
    arm = ["nf_up", "nf_lo", "nf_paw"]
    smear = {11: {"parts": arm, "ticks": [29.3, 29.6, 29.82]}, 12: {"parts": arm, "ticks": [30.35, 30.7]}}  # drawings 11 (tick 30) and 12 (tick 31)
    if variant == "hi":  # a clean crescent along the paw path (solid pixels, tapering 1 -> 3 px, in FRONT of the body, the arm on top of it); stretch the arm at the hit
        smear = {}
        arc = {11: {"from": 28.5, "to": 30.0}, 12: {"from": 29.6, "to": 31.0}}
        stretch = {11: 1.04, 12: 1.16, 13: 1.14, 14: 1.08}
        extra = {i: {"nf_up": {"sy": v}, "nf_lo": {"sy": v}} for i, v in stretch.items()}
        return {"tracks": rake_tracks(variant), "arc": arc, "extra": extra, "smear": smear, "segments": [h["tell"], h["strike"], h["recover"]],
                "events": {"tell_end": len(h["tell"]), "strike_on": len(h["tell"]), "strike_off": len(h["tell"]) + len(h["strike"]), "recover_end": len(h["tell"]) + len(h["strike"]) + len(h["recover"]) - 1},
                "tempo": {"first": [sum(h["tell"]), sum(h["strike"]), sum(h["recover"])], "learned": [16, 10, 26]}}
    return {"tracks": rake_tracks(variant), "smear": smear, "segments": [h["tell"], h["strike"], h["recover"]],
            "events": {"tell_end": len(h["tell"]), "strike_on": len(h["tell"]), "strike_off": len(h["tell"]) + len(h["strike"]), "recover_end": len(h["tell"]) + len(h["strike"]) + len(h["recover"]) - 1},
            "tempo": {"first": [sum(h["tell"]), sum(h["strike"]), sum(h["recover"])], "learned": [16, 10, 26]}}


# ---------------------------------------------------------------------------------------------------------------- pounce
# Run 46's own authored pounce tracks (tools/r46a/rig46.py pounce_tracks: crouch 0-32, push-off 32-36, stretch 36-42, reach 42-48, land 48-76), now baked on the rig
# instead of redrawn by the model. Table (first meeting): tell 32, flight 16, recover 28 (learned tell 18): 28 drawings, as Run 46's clip.
POUNCE_HOLDS = {
    "tell": [5, 4, 3, 3, 2, 3, 2, 3, 3, 2, 1, 1],  # 32: slow crouch, the rump wiggle and the gather, a 1-tick quiver before the push-off
    "strike": [2, 2, 3, 4, 3, 2],  # 16: push-off, leaves the ground, full stretch, the apex held longest, reach down, claws out
    "recover": [3, 3, 4, 3, 2, 3, 4, 3, 2, 1],  # 28: contact + absorb, hold low with breath, rise to the stalk stance (= the approved drawing)
}


def _scaled(tr: "Track", k: float) -> "Track":
    """The same track with every value times k (a gentler crouch: the hind thighs are cut from one flat drawing and tear past ~45 degrees)."""
    return Track([(key[0], tuple(float(x) * k for x in key[1]) if isinstance(key[1], (tuple, list)) else float(key[1]) * k, *key[2:]) for key in tr.keys])


def pounce_spec(soft: float = 0.55) -> dict:
    import rig46
    h = POUNCE_HOLDS
    tr = rig46.pounce_tracks()
    for k in ("drop", "hip"):
        tr[k] = _scaled(tr[k], soft)
    for k, kk in (("nh", 0.7), ("fh", 0.7), ("nh_r", 0.7), ("fh_r", 0.7)):
        tr[k] = _scaled(tr[k], kk)
    return {"tracks": tr, "segments": [h["tell"], h["strike"], h["recover"]],
            "events": {"tell_end": len(h["tell"]), "strike_on": len(h["tell"]), "strike_off": len(h["tell"]) + len(h["strike"]), "recover_end": len(h["tell"]) + len(h["strike"]) + len(h["recover"]) - 1},
            "tempo": {"first": [sum(h["tell"]), sum(h["strike"]), sum(h["recover"])], "learned": [18, 16, 28]}}


# ---------------------------------------------------------------------------------------------------------------- pounce by parts (second drawing = Run 46's pounce frame 16, the full flat stretch)
def _lp(dy: float, chest: float = 0.0, head: float = 0.0, nf: float = 0.0, nh: float = 0.0, t1: float = 0.0, t5: float = 0.0, jaw: float = 0.0, crest: float = 0.0, fh: float | None = None) -> dict:
    d = {"chest": {"rot": chest}, "head": {"rot": head}, "jaw": {"rot": jaw}, "crest": {"rot": crest}, "nf_up": {"rot": nf}, "nh_lo": {"rot": nh},
         "fh_lo": {"rot": nh if fh is None else fh}, "t1": {"rot": t1}, "t5": {"rot": t5}, "__root": {"dy": dy, "pivot": [118, 84]}}
    return d


def pounce2_spec(soft: float = 0.55) -> dict:
    """The tell and the landing are the standing drawing's rig (Run 46's crouch tracks); the FLIGHT (drawings 12-17) is the leap drawing's parts: ONE drawing, so
    its rosettes never redraw. Crossing: drawing 11 = the standing rig stretched 10 % along the body (the push-off), 12 = the leap parts on the ground (dy +20),
    14 = the full stretch, 15 = the apex (held longest), 17 = the landing reach; 18 = the standing rig stretched 8 % on contact, then it relaxes."""
    sp = pounce_spec(soft)
    sp["rig_of"] = {i: "leap" for i in range(12, 18)}
    sp["second_poses"] = {
        12: _lp(20, chest=-8, nf=-10, nh=-10, t1=-8, jaw=12),
        13: _lp(10, chest=-6, nf=-6, nh=-4, t1=-4, jaw=14),
        14: _lp(2, jaw=16),
        15: _lp(-4, chest=2, nf=2, nh=4, t1=6, t5=8, jaw=18, crest=-3),
        16: _lp(6, chest=6, head=6, nf=14, nh=8, t1=10, t5=12, jaw=20),
        17: _lp(14, chest=9, head=8, nf=24, nh=14, t1=12, t5=16, jaw=24),
    }
    sp["extra"] = {11: {"__root": {"sx": 1.10, "pivot": [125, 100]}}, 18: {"__root": {"sx": 1.08, "pivot": [125, 100]}}}
    return sp


# ---------------------------------------------------------------------------------------------------------------- idle (loop, 16 drawings x 6 ticks = 96)
def _loop(fn, period: float, step: float = 4.0) -> "Track":
    import math
    n = int(round(period / step))
    return Track([(i * step, fn(2 * math.pi * i / n), "s") for i in range(n + 1)])


def idle_spec() -> dict:
    import math
    P = 96.0
    tr = {
                "head_p": _loop(lambda a: 5.0 * math.sin(a - 0.7), P),  # the head lags the breath
        "drop": _loop(lambda a: 1.6 * math.sin(a - 0.4), P),
        "jaw": _loop(lambda a: 2.0 + 2.0 * math.sin(a - 0.9), P),
        "tail": _loop(lambda a: 4.0 * math.sin(a - 1.3), P),
        "tail_w": _loop(lambda a: 4.0 + 1.5 * math.sin(a), P),
        "tail_ph": Track([(0, 0.0), (P, 2 * math.pi, "l")]),
        "tail_lag": Track([(0, 5), (P, 5)]),
        "crest": _loop(lambda a: (0.8 * math.sin(a - 1.0), 0.6 * math.cos(a - 1.0)), P),
    }
    return {"tracks": tr, "segments": [[5, 6, 5, 6, 8, 5, 6, 5, 6, 5, 6, 6, 8, 5, 6, 8]], "kind": "idle", "events": {"tell_end": 0, "strike_on": 0, "strike_off": 15, "recover_end": 15}, "tempo": {"first": [96], "learned": [96]}}


# ---------------------------------------------------------------------------------------------------------------- walk (loop, 24 drawings, 104 ticks)
def walk_poses(n: int = 24, A: float = 28.0, lift_h: float = 9.0, stance: float = 0.62, bob_a: float = 2.5, crouch: float = 6.0, dy_extra=None, pitch_extra=None, head_extra=None,
               tail_amp: float = 5.0, tail_rate: float = 1.0) -> list:
    """The gait of rimefang_motion.clip_walk with its numbers raised to the lead's note (13:45): at the data's walk speed (1.4 px/tick) a 64-tick cycle needs a
    half-stride of ~28 px (stance 62 % = 40 ticks x 1.4 = 56 px = 2A), so the legs swing 25-35 degrees, the paw lifts 9 px on the forward swing, the body bobs 2.5 px
    on contact, and the body carries a 6 px stalking crouch so the arm can reach (shoulder height 54 px vs reach 57 px)."""
    import math
    import rimefang_motion as rm
    out = []
    order = {"nh": 0.0, "nf": 0.25, "fh": 0.5, "ff": 0.75}
    for i in range(n):
        ph = i / n
        pz = rm.Pose()
        bob = -bob_a * abs(math.sin(2 * math.pi * ph * 2 + 0.6)) + bob_a / 2 + crouch + (dy_extra(ph) if dy_extra else 0.0)
        rm.base_front(pz, bob, 1.5 * math.sin(2 * math.pi * ph * 2 + 1.0) - 1.0 + (pitch_extra(ph) if pitch_extra else 0.0))
        pz.move(rm.HEAD + ["neck"], (0.0, 1.0))
        pz.rotate(rm.HEAD, "neck", 3.0 * math.sin(2 * math.pi * (ph - 0.1)) + (head_extra(ph) if head_extra else 0.0))
        pz.jaw(2.0)
        for k, off in order.items():
            u = (ph - off) % 1.0
            paw = rm.BASE[rm.LEGS[k][3]].copy()
            if u < stance:
                f = u / stance
                paw[0] += A - 2 * A * f
                paw[1] = rm.GROUND[k]
                lr = 0.0
            else:
                f = (u - stance) / (1 - stance)
                paw[0] += -A + 2 * A * rm.ease(f)
                paw[1] = rm.GROUND[k] - lift_h * math.sin(math.pi * f)
                lr = -25.0 * math.sin(math.pi * f)
            pz.ik(k, paw, lr)
        pz.tail_wave(-2.0, tail_amp, 2 * math.pi * (ph - 0.15) * tail_rate, 0.55)
        out.append(pz)
    return out


def walk_spec() -> dict:
    holds = [3, 3, 2] * 8  # 64 ticks a cycle (Run 46's walk was 104: at 1.4 px/tick it slid), no three alike
    return {"pose_list": walk_poses(24), "segments": [holds], "kind": "loop", "events": {"tell_end": 0, "strike_on": 0, "strike_off": 23, "recover_end": 23}, "tempo": {"first": [64], "learned": [64]}}


# ---------------------------------------------------------------------------------------------------------------- roar by parts (second drawing = Run 46's roar frame 17, the rear-up)
def _rp(torso: float = 0.0, head: float = 0.0, jaw: float = 0.0, arm: float = 0.0, crest: float = 0.0, tail: float = 0.0, dy: float = 0.0, dx: float = 0.0) -> dict:
    return {"torso": {"rot": torso}, "head": {"rot": head}, "jaw": {"rot": jaw}, "arm": {"rot": arm}, "crest": {"rot": crest}, "tail": {"rot": tail},
            "__root": {"dx": dx, "dy": dy, "pivot": [120, 168]}}


# drawing 5 (the first REAR drawing) is a 1-tick crossing smear: the cut by parts is the only spike the meter allows
ROAR_HOLDS = {"tell": [4, 3, 4, 3, 4, 1, 5, 5, 3, 4], "strike": [1, 2, 1, 1, 2, 1, 1, 2, 1, 1, 2, 1, 1, 2, 1, 1, 2, 1], "recover": [2, 1, 2, 1, 2, 1, 2, 1, 2]}


def roar_spec() -> dict:
    """The tall canvas (256 x 240, feet on row 234; the standing rig is drawn 88 px lower). Tell: the standing rig lifts its front (pitch 0 -> -48, head up, arms lifting)
    for 5 drawings, then the REAR drawing's parts lean back and straighten up (5 drawings). Roar hold (18 drawings): the rear parts only: the jaw pulses, the head throws back,
    the crest flares, the arm and the tail sway. Recover: the rear parts fall forward, then the standing rig comes down to the approved stance."""
    import math
    h = ROAR_HOLDS
    nT, nS, nR = len(h["tell"]), len(h["strike"]), len(h["recover"])
    tr = {
        "pitch": Track([(0, 0), (4, -10, "s"), (7, -26, "s"), (11, -44, "s"), (14, -60, "s"), (60, 0, "s")]),
        "drop": Track([(0, 0), (4, 2), (7, 4), (11, 6), (14, 7), (60, 0)]),
        "head_p": Track([(0, 0), (4, -5), (7, -12), (11, -20), (14, -28), (60, 0)]),
        "jaw": Track([(0, 0), (7, 6), (14, 14), (60, 0)]),
        "nf": Track([(0, (0, 0)), (4, (4, -8)), (7, (10, -20)), (11, (18, -34)), (14, (24, -46)), (60, (0, 0))]),
        "ff": Track([(0, (0, 0)), (4, (4, -8)), (7, (10, -20)), (11, (18, -34)), (14, (24, -46)), (60, (0, 0))]),
        "tail": Track([(0, 0), (7, 6), (14, 12), (60, 0)]),
        "tail_w": Track([(0, 2), (60, 4)]), "tail_ph": Track([(0, 0), (60, 6.0, "l")]), "tail_lag": Track([(0, 4), (60, 4)]),
    }
    # recover ticks for the standing drawings: 31..36 -> pitch -46 .. 0 (the track above is read by TICK of each drawing's start; give them their own track)
    seg = h["tell"] + h["strike"] + h["recover"]
    starts = [sum(seg[:i]) for i in range(len(seg))]
    rec0 = nT + nS  # first recover drawing
    rise = {nT + nS + 3 + j: v for j, v in enumerate((-46, -34, -22, -12, -4, 0))}  # drawings 31..36
    tr["pitch"] = Track([(0, 0), (4, -10, "s"), (7, -26, "s"), (11, -44, "s"), (14, -60, "s"), (starts[rec0 + 3] - 0.5, -60, "s")] + [(starts[i], v, "s") for i, v in rise.items()])
    second: dict[int, dict] = {}
    for j, i in enumerate(range(5, 10)):  # the rear drawing leans back and straightens
        second[i] = _rp(torso=(-28, -20, -12, -6, 0)[j], head=(-12, -9, -6, -4, -4)[j], jaw=(8, 12, 14, 16, 18)[j], arm=(34, 24, 16, 8, 4)[j], tail=(14, 11, 8, 6, 4)[j], dy=0)
    for j in range(nS):  # the roar hold
        a = 2 * math.pi * j / nS
        second[nT + j] = _rp(torso=4 * math.sin(a), head=-6 - 4 * math.sin(a + 0.8), jaw=16 + 6 * math.sin(2 * a), arm=10 * math.sin(a + 1.2), crest=8 * math.sin(2 * a + 0.5), tail=10 * math.sin(a + 1.0))
    for j in range(3):  # falling forward
        second[nT + nS + j] = _rp(torso=(10, 20, 32)[j], head=(-2, 2, 6)[j], jaw=(10, 4, 0)[j], arm=(-4, -12, -20)[j], crest=(-2, -4, -6)[j], tail=(4, 0, -4)[j], dy=(0, 2, 4)[j])
    rig_of = {i: "rear" for i in second}
    return {"tracks": tr, "segments": [h["tell"], h["strike"], h["recover"]], "rig_of": rig_of, "second_poses": second, "canvas": [256, 240], "offsets": {"stand": (0, 88), "rear": (0, 0)},
            "events": {"tell_end": nT, "strike_on": nT, "strike_off": nT + nS, "recover_end": nT + nS + nR - 1}, "hold": [nT, nT + nS - 1], "tempo": {"first": [36, 24, 14], "learned": [20, 24, 14]}}


# ---------------------------------------------------------------------------------------------------------------- slam by parts (the rear drawing again)
SLAM_HOLDS = {"tell": [3, 3, 2, 3, 3, 2, 3, 3, 2, 3, 3, 2, 3, 3, 2], "strike": [2, 4], "recover": [4, 3, 3, 4, 3, 3, 4, 3, 3]}  # 40 / 6 / 30 ticks


def _drawing_tracks(starts: list[float], per: dict[int, dict]) -> dict:
    """Tracks keyed at each STANDING drawing's own start tick (values per drawing index): {index: {"pitch": .., "drop": .., "nf": (dx, dy), ...}}."""
    names = {k for v in per.values() for k in v}
    tr = {}
    for nm in names:
        keys = [(starts[i], v[nm], "l") for i, v in sorted(per.items()) if nm in v]
        if len(keys) == 1:
            keys = keys * 2
            keys[1] = (keys[1][0] + 1, keys[1][1], "l")
        tr[nm] = Track(keys)
    return tr


def slam_spec() -> dict:
    """Run 46's slam on the rear drawing: the standing rig lifts its front (5 drawings), the REAR parts lean back and wind up with the arm and head thrown back (10 drawings,
    the reared hold the lead noted), the strike is 2 drawings: the rear parts fall forward (2 ticks), then the standing rig LANDS low, paws out, the HIT held 4 ticks;
    recovery: it stays low, then rises to the approved stance (9 drawings, 30 ticks)."""
    h = SLAM_HOLDS
    nT, nS, nR = len(h["tell"]), len(h["strike"]), len(h["recover"])
    seg = h["tell"] + h["strike"] + h["recover"]
    starts = [float(sum(seg[:i])) for i in range(len(seg))]
    stand = {0: {"pitch": 0, "drop": 0}, 1: {"pitch": -10, "drop": 2}, 2: {"pitch": -24, "drop": 3}, 3: {"pitch": -38, "drop": 4}, 4: {"pitch": -50, "drop": 5}}
    land = {nT + 1: {"pitch": 14, "drop": 14, "nf": (44, 0), "ff": (38, 0), "head_p": -6}}
    rec = [(12, 13, 36), (10, 12, 30), (8, 9, 22), (6, 6, 14), (4, 4, 8), (3, 3, 6), (2, 2, 3), (1, 1, 1), (0, 0, 0)]
    for j, (pt, dr, nfx) in enumerate(rec):
        land[nT + nS + j] = {"pitch": pt, "drop": dr, "nf": (nfx, 0), "ff": (int(nfx * 0.85), 0), "head_p": -pt * 0.4}
    per = {**stand, **land}
    for i in per:
        per[i].setdefault("nf", (0, 0))
        per[i].setdefault("ff", (0, 0))
        per[i].setdefault("head_p", 0)
    for i, v in stand.items():
        v["nf"] = (4 * i, -9 * i)
        v["ff"] = (4 * i, -9 * i)
        v["head_p"] = -5.5 * i
    tr = _drawing_tracks(starts, per)
    tr.update({"tail_w": Track([(0, 2), (80, 4)]), "tail_ph": Track([(0, 0), (80, 8.0, "l")]), "tail_lag": Track([(0, 4), (80, 4)]), "tail": Track([(0, 0), (20, 10), (40, 12), (45, -4), (60, 0)])})
    second: dict[int, dict] = {}

    def sp(torso: float = 0.0, head: float = 0.0, jaw: float = 0.0, narm: float = 0.0, farm: float = 0.0, tail: float = 0.0, dy: float = 0.0) -> dict:
        return {"torso": {"rot": torso}, "head": {"rot": head}, "jaw": {"rot": jaw}, "narm": {"rot": narm}, "farm": {"rot": farm}, "tail": {"rot": tail}, "__root": {"dx": 0, "dy": dy, "pivot": [105, 186]}}

    for j, i in enumerate(range(5, nT)):  # 10 drawings on the slam wind-up drawing: BOTH paws over the head, the body winding back, the claws flexing
        u = j / 9.0
        second[i] = sp(torso=-2 - 8 * u + 2.0 * math.sin(j * 1.3), head=-4 - 8 * u, jaw=8 + 10 * u, narm=-6 * u + 6 * math.sin(j * 0.9), farm=-4 * u + 6 * math.sin(j * 0.9 + 1.0), tail=10 - 8 * u + 4 * math.sin(j))
    second[nT] = sp(torso=22, head=10, jaw=4, narm=22, farm=22, tail=-8, dy=6)  # the fall: ONE clean drawing, the arms swing down
    rig_of = {i: "slam" for i in second}
    return {"tracks": tr, "segments": [h["tell"], h["strike"], h["recover"]], "rig_of": rig_of, "second_poses": second, "canvas": [256, 240], "offsets": {"stand": (0, 88), "rear": (0, 0), "slam": (0, 0)},
            "events": {"tell_end": nT, "strike_on": nT, "strike_off": nT + nS, "recover_end": nT + nS + nR - 1}, "tempo": {"first": [40, 6, 30], "learned": [24, 6, 30]}}


# ---------------------------------------------------------------------------------------------------------------- ridden (loop 23 drawings, 100 ticks)
def ridden_spec() -> dict:
    """The hero rides the back and the leopard FIGHTS him (the lead's note, 14:12): the body rocks +-7 degrees (three rocks a loop), the head tosses back toward the rider every 20 ticks
    (five sharp tosses a loop), the tail lashes fast, and once a loop it BUCKS (hips up 6 px while the front dips 8 degrees). A heavy low stalk underneath (half-stride 17 px at
    the ridden speed). The rosettes stay put: it is the same parts, moved. Run 46's holds (100 ticks)."""
    import math
    holds = [4, 5, 4, 4, 5, 4, 4, 5, 4, 4, 5, 4, 5, 4, 4, 5, 4, 4, 5, 4, 4, 5, 4]
    starts = [sum(holds[:i]) / 100.0 for i in range(len(holds))]  # each drawing is posed at ITS start tick
    k = {"i": 0}

    def at(f):
        def g(ph: float) -> float:
            return f(starts[min(k["i"], len(starts) - 1)])
        return g

    def buck(ph: float) -> float:
        return max(0.0, math.sin(math.pi * (ph - 0.58) / 0.10)) if 0.58 <= ph <= 0.68 else 0.0

    poses = []
    for i in range(len(holds)):
        k["i"] = i
        ph = starts[i]
        poses += walk_poses(len(holds), A=17.0, lift_h=6.0, stance=0.66, bob_a=3.0, crouch=5.0,
                            dy_extra=lambda _p, ph=ph: -6.0 * buck(ph), pitch_extra=lambda _p, ph=ph: 7.0 * math.sin(2 * math.pi * ph * 3 + 0.5) + 8.0 * buck(ph),
                            head_extra=lambda _p, ph=ph: -18.0 * max(0.0, math.sin(2 * math.pi * ph * 5)) ** 3, tail_amp=16.0, tail_rate=2.0)[i:i + 1]
    return {"pose_list": poses, "segments": [holds], "kind": "loop", "events": {"tell_end": 0, "strike_on": 0, "strike_off": 22, "recover_end": 22}, "tempo": {"first": [100], "learned": [100]}}


# ---------------------------------------------------------------------------------------------------------------- the wall (climb loop 60 ticks, cling idle 90 ticks): Run 46's climb frame 8 cut into parts (160 x 224 cell, ground_y 112, anchor_x 136)
def _wp(torso: float = 0.0, head: float = 0.0, jaw: float = 0.0, arm: float = 0.0, hind: float = 0.0, fhind: float = 0.0, crest: float = 0.0, tail: float = 0.0, dy: float = 0.0) -> dict:
    return {"torso": {"rot": torso}, "head": {"rot": head}, "jaw": {"rot": jaw}, "arm": {"rot": arm}, "hind": {"rot": hind}, "fhind": {"rot": fhind}, "crest": {"rot": crest}, "tail": {"rot": tail},
            "__root": {"dx": 0, "dy": dy, "pivot": [90, 120]}}


WALL_META = {"ground_y": 112, "anchor_x": 136, "origin": "wall"}


def _wall_spec(holds: list[int], fn, kind: str, tempo: int) -> dict:
    import math
    t = 0
    second = {}
    for i, h in enumerate(holds):
        second[i] = fn(2 * math.pi * t / sum(holds))
        t += h
    n = len(holds)
    return {"segments": [holds], "rig_of": {i: "wall" for i in range(n)}, "second_poses": second, "kind": kind, "tracks": {}, "no_ground": True, "events": {"tell_end": 0, "strike_on": 0, "strike_off": n - 1, "recover_end": n - 1},
            "tempo": {"first": [tempo], "learned": [tempo]}}


def climb_spec() -> dict:
    import math
    return _wall_spec([4, 5, 3] * 5, lambda a: _wp(torso=3 * math.sin(a), head=4 * math.sin(a - 0.5), jaw=2, arm=22 * math.sin(a), hind=18 * math.sin(a + math.pi), fhind=10 * math.sin(a + math.pi * 0.6),
                                                  crest=2 * math.sin(a), tail=12 * math.sin(a - 1.2), dy=1.5 * math.sin(2 * a)), "loop", 60)


def cling_spec() -> dict:
    import math
    return _wall_spec([5, 7, 6] * 5, lambda a: _wp(head=4 * math.sin(a - 0.7), jaw=2 + 2 * math.sin(a), arm=5 * math.sin(a + 0.4), hind=4 * math.sin(a), crest=3 * math.sin(a + 0.5),
                                                  tail=10 * math.sin(a - 1.0), dy=1.4 * math.sin(a)), "idle", 90)


# ---------------------------------------------------------------------------------------------------------------- prone clips (stagger, death, plea_in, plea): the crouched-flat drawing = Run 46's stagger frame 18
def _pp(torso: float = 0.0, head: float = 0.0, jaw: float = 0.0, nf: float = 0.0, crest: float = 0.0, tail: float = 0.0, dy: float = 0.0, nh: float = 0.0) -> dict:
    # the prone drawing already lies ON the floor: a positive dy or a head turned down sinks it (the feet-line check), so breathing only ever rises
    return {"torso": {"rot": torso}, "head": {"rot": min(head, 5.0)}, "jaw": {"rot": jaw}, "nf": {"rot": nf}, "crest": {"rot": crest}, "tail": {"rot": tail}, "nh": {"rot": nh},
            "__root": {"dx": 0, "dy": min(dy, 0.0), "pivot": [96, 112]}}


def _stand_tracks(segs: list[list[int]], per: dict[int, dict]) -> dict:
    flat = [h for sg in segs for h in sg]
    starts = [float(sum(flat[:i])) for i in range(len(flat))]
    for v in per.values():
        v.setdefault("nf", (0, 0))
        v.setdefault("ff", v["nf"])
        v.setdefault("head_p", 0)
        v.setdefault("jaw", 0)
    tr = _drawing_tracks(starts, per)
    total = float(sum(flat)) + 10
    tr.update({"tail_w": Track([(0, 2), (total, 4)]), "tail_ph": Track([(0, 0), (total, 6.0, "l")]), "tail_lag": Track([(0, 4), (total, 4)])})
    return tr


def _spec_prone(segs: list[list[int]], stand: dict[int, dict], prone: dict[int, dict], events: dict, tempo: dict, kind: str = "motion", hold: list[int] | None = None) -> dict:
    sp = {"tracks": _stand_tracks(segs, stand) if stand else {}, "segments": segs, "rig_of": {i: "prone" for i in prone}, "second_poses": prone, "events": events, "tempo": tempo, "kind": kind}
    if not stand:
        sp["tracks"] = {"tail_w": Track([(0, 2), (200, 4)]), "tail_ph": Track([(0, 0), (200, 6.0, "l")]), "tail_lag": Track([(0, 4), (200, 4)])}
    if hold:
        sp["hold"] = hold
    return sp


def stagger_spec() -> dict:
    """tell 20 ticks: the hit throws the head back, the front buckles (the standing rig, 3 drawings), the body drops onto the prone drawing and settles; the 72-tick sway loop
    (14 drawings, hold [5, 18]) is the prone parts breathing, the head swaying, the tail twitching; the rise (16 ticks) lifts the head, then the standing rig gets up."""
    import math
    segs = [[3, 4, 4, 5, 4], [5, 4] * 8, [5, 4, 3, 4]]  # the sway loop: 16 drawings of 4-5 ticks = 72 (the meter allows <= 5)
    stand = {0: {"pitch": -6, "drop": 0, "head_p": -10, "jaw": 14}, 1: {"pitch": 8, "drop": 8, "nf": (20, 0), "head_p": 0, "jaw": 4}, 2: {"pitch": 14, "drop": 16, "nf": (36, 0), "ff": (30, 0), "head_p": 8},
             22: {"pitch": 12, "drop": 12, "nf": (30, 0), "head_p": 6}, 23: {"pitch": 5, "drop": 5, "nf": (12, 0)}, 24: {"pitch": 0, "drop": 0}}
    prone = {3: _pp(head=-4, torso=-2, dy=-3), 4: _pp(dy=1)}
    holds = segs[1]
    t = 0
    for j, h in enumerate(holds):
        a = 2 * math.pi * t / sum(holds)
        prone[5 + j] = _pp(torso=5 * math.sin(a), head=5 * math.sin(a - 0.8) - 2, jaw=6 + 6 * math.sin(2 * a), nf=8 * math.sin(a - 1.2), crest=5 * math.sin(a + 0.5), tail=16 * math.sin(a + 1.0), dy=2.0 * math.sin(a))
        t += h
    prone[21] = _pp(head=-10, torso=-4, dy=-2, nf=-8)
    return _spec_prone(segs, stand, prone, {"tell_end": 5, "strike_on": 5, "strike_off": 21, "recover_end": 24}, {"first": [20, 72, 16], "learned": [14, 72, 16]}, hold=[5, 20])


def death_spec() -> dict:
    segs = [[4, 1, 4, 3], [4, 3, 2, 3, 4, 2], [1, 4, 5, 4, 5, 5, 4, 5]]  # recover totals 33 (every hold <= 5; the brain time-warps it to the table's 36)
    stand = {0: {"pitch": -8, "drop": 1, "head_p": -14, "jaw": 18}, 1: {"pitch": -12, "drop": 0, "head_p": -22, "jaw": 24, "nf": (6, -10)}, 2: {"pitch": 4, "drop": 5, "head_p": 6, "jaw": 8},
             3: {"pitch": -6, "drop": 3, "head_p": -12, "jaw": 20}, 4: {"pitch": 10, "drop": 10, "nf": (24, 0), "head_p": 4, "jaw": 10}, 5: {"pitch": 16, "drop": 18, "nf": (38, 0), "head_p": 8, "jaw": 6}}
    prone = {6: _pp(head=-2, jaw=12, dy=-2, torso=-2), 7: _pp(head=4, jaw=10, torso=0, nf=0), 8: _pp(head=5, jaw=8, tail=6, nf=-2), 9: _pp(head=5, jaw=6, tail=4, nf=-4, torso=-2)}
    # the lying settle: the chest deflates, the paws slide out, the tail falls: every step >= 2 degrees on a part, so no two drawings are the same drawing
    last = [(5, 5, -2, 2, -6), (5, 4, -4, 0, -8), (5, 3, -4, -2, -10), (5, 2, -6, -4, -12), (5, 2, -6, -6, -14), (5, 1, -8, -8, -16), (5, 1, -8, -10, -16), (5, 0, -10, -12, -18)]
    for j, (hd, jw, to, tl, nfr) in enumerate(last):
        prone[10 + j] = _pp(head=hd, jaw=jw, torso=to, tail=tl, nf=nfr)
    return _spec_prone(segs, stand, prone, {"tell_end": 4, "strike_on": 4, "strike_off": 10, "recover_end": 17}, {"first": [12, 18, 36], "learned": [12, 18, 36]})


def plea_in_spec() -> dict:
    segs = [[3, 4, 3, 2, 3, 4, 3, 2], [2, 3, 2, 3, 2, 3, 2, 3], [3, 4, 2, 3, 4, 2, 3, 3]]
    stand = {i: {"pitch": 2 + 2.0 * i, "drop": 2.6 * i, "nf": (4.5 * i, 0), "head_p": 1.2 * i, "jaw": 2} for i in range(8)}
    prone = {}
    for j in range(8):  # the drop onto the floor and the settle: the tail, the paw and the chest all move each drawing
        prone[8 + j] = _pp(head=5 - 1.0 * j, torso=-4 + 1.0 * j, tail=12 - 3.0 * j, nf=8 - 2.0 * j, jaw=3, dy=-3 + 0.4 * j)
    for j in range(8):  # the plea: breathing, a slow tail, the paw
        prone[16 + j] = _pp(head=-3 + 2 * math.sin(j * 0.8), jaw=3 + 2 * math.sin(j * 0.8 + 1), torso=3 * math.sin(j * 0.8 - 0.5), tail=8 * math.sin(j * 0.8 + 1), nf=6 * math.sin(j * 0.8 - 1.0), dy=-1.5 + 1.5 * math.sin(j * 0.8))
    return _spec_prone(segs, stand, prone, {"tell_end": 8, "strike_on": 8, "strike_off": 16, "recover_end": 23}, {"first": [24, 20, 24], "learned": [24, 20, 24]})


def plea_spec() -> dict:
    segs = [[5, 7, 6, 5, 7, 6, 5, 7, 6, 5, 7, 6]]
    prone = {}
    t = 0
    for j, h in enumerate(segs[0]):
        a = 2 * math.pi * t / 72.0
        prone[j] = _pp(head=-3 + 4 * math.sin(a - 0.6), jaw=3 + 2 * math.sin(a), tail=10 * math.sin(a + 1.0), crest=4 * math.sin(a + 0.5), dy=-1.0 + 1.0 * math.sin(a), nf=5 * math.sin(a - 1.0))
        t += h
    return _spec_prone(segs, {}, prone, {"tell_end": 0, "strike_on": 0, "strike_off": 11, "recover_end": 11}, {"first": [72], "learned": [72]}, kind="idle")


# ---------------------------------------------------------------------------------------------------------------- throw (the ice spit: a coil, a head-thrust with the jaw wide, a tail lash)
def throw_spec() -> dict:
    """Run 46's table: tell 6 / strike 10 / recover 10 ticks. Tell: the front sinks and the head draws back (3 drawings of 1-2 ticks), the strike: the head THRUSTS forward and
    down with the jaw wide and the tail lashing the other way (7 drawings), recover: the head comes up, the tail settles (4 drawings, 10 ticks)."""
    h = {"tell": [2, 1, 2, 1], "strike": [1, 2, 1, 1, 2, 1, 2], "recover": [3, 2, 3, 2]}
    tr = {
        "pitch": Track([(0, 0), (2, 4, "s"), (5, 6), (6, -2, "o"), (8, 9, "o"), (12, 9), (16, 4, "s"), (22, 0, "s"), (30, 0)]),
        "drop": Track([(0, 0), (3, 4, "s"), (5, 5), (6, 2, "o"), (9, 6), (14, 6), (22, 0, "s"), (30, 0)]),
        "head_p": Track([(0, 0), (2, -10, "s"), (3, -13), (5, -16), (6, 16, "o"), (9, 18), (14, 12, "s"), (22, 0, "s"), (30, 0)]),  # round 2: the head LIFTS 6-8 px (nose up ~15 deg) before the thrust
        "jaw": Track([(0, 0), (2, 14, "s"), (3, 24), (4, 32), (5, 36), (6, 42, "o"), (9, 44), (14, 28, "s"), (20, 8, "s"), (26, 0)]),  # the jaw opens WIDE in the tell (20-26 deg), 34-36 on the thrust
        "tail": Track([(0, 0), (3, 14, "s"), (6, 18), (7, -14, "o"), (12, -8, "s"), (20, 2, "s"), (28, 0)]),
        "tail_w": Track([(0, 2), (30, 5)]), "tail_ph": Track([(0, 0), (30, 6.0, "l")]), "tail_lag": Track([(0, 3), (30, 3)]),
        "nf": Track([(0, (0, 0)), (6, (-4, 0)), (8, (10, 0), "o"), (14, (8, 0)), (22, (0, 0))]),
        "crest": Track([(0, (0, 0)), (6, (0, 0)), (8, (-3, 2), "o"), (14, (1, -1)), (24, (0, 0))]),
    }
    n1, n2, n3 = len(h["tell"]), len(h["strike"]), len(h["recover"])
    return {"tracks": tr, "segments": [h["tell"], h["strike"], h["recover"]], "events": {"tell_end": n1, "strike_on": n1, "strike_off": n1 + n2, "recover_end": n1 + n2 + n3 - 1},
            "tempo": {"first": [6, 10, 10], "learned": [6, 10, 10]}}


# ---------------------------------------------------------------------------------------------------------------- the rake with the HIGH paw (the slam drawing's near arm raised, the far arm down)
def _sl(torso: float = 0.0, head: float = 0.0, jaw: float = 0.0, narm: float = 0.0, farm: float = 0.0, tail: float = 0.0, dy: float = 0.0) -> dict:
    return {"torso": {"rot": torso}, "head": {"rot": head}, "jaw": {"rot": jaw}, "narm": {"rot": narm}, "farm": {"rot": farm}, "tail": {"rot": tail}, "__root": {"dx": 0, "dy": dy, "pivot": [105, 186]}}


def rake_rear_spec() -> dict:
    """The lead's first note (13:08) was a paw clearly ABOVE the chest line. From the standing drawing that is impossible (a lump); the slam's wind-up drawing (Run 46's slam
    frame 16, rig_slam) has the arms over the head. Here the tell rears the front up on the standing rig (4 drawings), then the SLAM drawing's parts hold ONE paw high (the near
    arm raised, the far arm swung down: it must not read as the slam, whose tell is BOTH paws up), leaning back further drawing by drawing with a 1-tick quiver; the smear drawing
    is the slam drawing falling forward with the near arm chopping down; the overshoot, hit and recovery are the standing rig as in the rake that shipped. The cell is 256 x 240
    (feet on row 234) like the roar and the slam: the reared leopard is taller than the 176 cell."""
    sp = rake_spec("hi")
    tr = sp["tracks"]
    tr["pitch"] = Track([(0, 0), (5, -10, "s"), (9, -20, "s"), (12, -30, "s"), (22, -30), (29, -30), (30, 2, "o"), (31, 12, "o"), (32, 11), (40, 10, "s"), (46, 3, "s"), (52, -3, "s"), (58, 1, "s"), (66, 0, "s")])
    sp["arc"] = {12: sp["arc"][12]}  # the crescent of the swing stays on the stand-rig strike drawing; drawing 11 is the slam drawing falling
    second = {}
    for j, i in enumerate(range(4, 11)):
        second[i] = _sl(torso=-6 - 1.5 * j, head=-4 - 2 * j, jaw=8 + 2 * j, narm=-12 - 3 * j + (2 if j == 5 else 0), farm=88 + (3 if j == 6 else 0), tail=10 - j)
    second[11] = _sl(torso=20, head=8, jaw=4, narm=34, farm=30, tail=-6, dy=4)
    sp["rig_of"] = {i: "slam" for i in second}
    sp["second_poses"] = second
    sp["canvas"] = [256, 240]
    sp["offsets"] = {"stand": (0, 88), "slam": (0, 0)}
    return sp


SPECS = {"rake1": ("rake_spec", ["red", "gold"], {"recock": [4, 7]}), "rake_rear": ("rake_rear_spec", ["red", "gold"], {"recock": [4, 7]}), "pounce": ("pounce2_spec", ["red"], {}), "idle": ("idle_spec", [], {}), "roar": ("roar_spec", ["red"], {"hold": [10, 27]}), "slam": ("slam_spec", ["red"], {}), "ridden": ("ridden_spec", [], {}), "throw": ("throw_spec", ["red"], {}), "climb": ("climb_spec", ["red"], WALL_META), "cling": ("cling_spec", ["red"], WALL_META), "stagger": ("stagger_spec", ["red"], {"hold": [5, 20]}), "death": ("death_spec", [], {}), "plea_in": ("plea_in_spec", [], {}), "plea": ("plea_spec", [], {}), "walk": ("walk_spec", [], {})}
