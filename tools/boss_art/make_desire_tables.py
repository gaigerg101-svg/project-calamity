#!/usr/bin/env python3
"""Writes Desire's pose tables: data/anim/boss_desire_<move>.json (Night 02, lane B, block B3).

A pose table is the source of the drawings: tools/boss_art/export_desire.mjs reads these files, renders every pose with
tools/boss_art/desire_rig.mjs (the pixelfx fighter rig, dressed as Desire) and writes the sheets. Each file: the pixelfx move it
starts from (`source`), the poses (rig pose keys: lean, crouch, turn, headTurn, fx/fy/fz near hand, bx/by/bz far hand, hy head nod,
halo 0..1, plus the exporter's own: y (hover, px, negative is up), fade 0..1 (a 4x4 ordered dither takes that share of the
pixels away: the blink)), and the `timeline`: [pose, 60 Hz ticks to hold]. For attacks `attack` names the entry of
data/bosses/desire.json and the exporter checks that startup + active + recovery equals the timeline's length.

Secondary motion is made here, not drawn by hand: the cloak (cl swing back, cu lift), the hair (hr swing back, hu lift), the wine panel
(pn) and the sleeves (sl) follow the body with a lag of one drawing and an overshoot (a damped spring, `follow`), so the robes are
always a beat behind the body and settle after it. Run: python tools/boss_art/make_desire_tables.py && node tools/boss_art/export_desire.mjs
"""
import json
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent.parent / "data" / "anim"

# the rest pose: three-quarters towards the viewer, arms hanging at her sides, hovering a hand's width off the floor
DEF = dict(turn=1.2, hipTurn=1.2, headTurn=1.15, fx=-8, fy=-17, fz=2.5, bx=8, by=-17, bz=1.5, ffx=-2, ffy=-4, fbx=3, fby=-4, y=-4)


def follow(seq, loop, k=0.55, damp=0.5):
    """Damped spring: each value chases the previous drawing's target, with a velocity (so it overshoots, then settles)."""
    n = len(seq)
    out = [0.0] * n
    y, v = seq[-1] if loop else seq[0], 0.0
    for rep in range(2 if loop else 1):
        for i in range(n):
            tgt = seq[i - 1] if (i > 0 or loop) else seq[0]
            v = v * damp + k * (tgt - y)
            y += v
            out[i] = y
    return out


def finish(poses, order, loop):
    """Fill the secondary motion of every pose in `order` (the pose names in play order)."""
    full = {n: {**DEF, **poses[n]} for n in poses}
    for n in order:
        full[n].setdefault("halo", 0.0)
    lean = [full[n].get("lean", 0.0) + 0.6 * (full[n].get("crouch", 0.0)) for n in order]
    hov = [-full[n]["y"] for n in order]
    arms = [max(0.0, (-min(full[n]["fy"], full[n]["by"])) - 17.0) for n in order]
    halo = [full[n]["halo"] for n in order]
    cl = follow([l * 1.0 + 0.25 * (h - 4) for l, h in zip(lean, hov)], loop, 0.5, 0.55)
    cu = follow([0.12 * a + 1.2 * ha for a, ha in zip(arms, halo)], loop, 0.6, 0.5)
    hr = follow([l * 1.3 for l in lean], loop, 0.5, 0.5)
    hu = follow([0.1 * a + 1.6 * ha for a, ha in zip(arms, halo)], loop, 0.6, 0.45)
    pn = follow([l * 0.5 for l in lean], loop, 0.45, 0.5)
    seen = set()
    for i, n in enumerate(order):
        if n in seen:
            continue
        seen.add(n)
        p = full[n]
        for key, vals, mul in (("cl", cl, 1.0), ("cu", cu, 1.0), ("hr", hr, 1.0), ("hu", hu, 1.0), ("pn", pn, 1.0)):
            p.setdefault(key, round(vals[i] * mul, 2))
        p.setdefault("sl", round(0.4 + 0.5 * halo[i], 2))
    return {n: {k: v for k, v in full[n].items()} for n in full}


def w(move, source, poses, timeline, loop=False, attack=None, note=None):
    order = [n for n, _ in timeline]
    d = {"move": move, "source": source, "loop": loop}
    if attack:
        d["attack"] = attack
    if note:
        d["note"] = note
    d["poses"] = finish(poses, order, loop)
    d["timeline"] = timeline
    (OUT / f"boss_desire_{move}.json").write_text(json.dumps(d, indent=1) + "\n", encoding="utf-8", newline="\n")


def R(**k):
    return k


# ---------------------------------------------------------------------------------------------------- locomotion
w("idle", "own: a hovering breath, 4 drawings; the robes and hair lag the body by one drawing (follow)",
  {"a": R(y=-4), "b": R(y=-6, hy=0.15, lean=1.2, fx=-8.5, bx=8.5), "c": R(y=-8, hy=0.25, lean=2.0, halo=0.15, fx=-9, bx=9, fy=-17.5, by=-17.5),
   "d": R(y=-6, hy=0.1, lean=0.8, fx=-8.5, bx=8.5)},
  [["a", 18], ["b", 18], ["c", 18], ["d", 18]], loop=True)

w("talk", "own: the talking idle for the cutscenes: a slow nod, the near hand opens and lifts as if to explain, the head turns a little",
  {"a": R(y=-4), "b": R(y=-4, hy=0.25, fx=-9, fy=-21, fz=4, headTurn=1.05),
   "c": R(y=-5, hy=0.1, fx=-10, fy=-26, fz=5, headTurn=1.0, lean=0.5),
   "d": R(y=-5, hy=0.3, fx=-10, fy=-27, fz=5, headTurn=1.05, lean=0.6),
   "e": R(y=-4, hy=0.0, fx=-9, fy=-22, fz=4, headTurn=1.15), "f": R(y=-4, hy=0.15, headTurn=1.2)},
  [["a", 14], ["b", 14], ["c", 18], ["d", 20], ["e", 16], ["f", 14]], loop=True)

w("drift", "own: a glide with a lean into it: the feet barely step, the hem trails behind, the cloak and hair stream back (a beat late)",
  {"s0": R(lean=2.5, y=-3), "s1": R(lean=3.2, y=-4, ffx=-1, fbx=3, ffy=-5, fx=-9, bx=7),
   "s2": R(lean=3.5, y=-3, ffx=1, fbx=1, fx=-7, bx=9), "s3": R(lean=2.5, y=-3),
   "s4": R(lean=3.2, y=-4, ffx=-3, fbx=1, fby=-5, fx=-7, bx=9), "s5": R(lean=3.5, y=-3, ffx=-3, fbx=3, fx=-9, bx=7)},
  [["s0", 8], ["s1", 8], ["s2", 8], ["s3", 8], ["s4", 8], ["s5", 8]], loop=True)

# ---------------------------------------------------------------------------------------------------- the blink
w("vanish", "pixelfx arcane/blink-out: the near hand rises, the halo flares, the body breaks up in an ordered dither and is gone (14 f)",
  {"v0": R(fx=2, fy=-27, fz=4, lean=-1, halo=0.6, hy=-0.1), "v1": R(fx=3, fy=-29, fz=4, lean=-2, halo=1.0, fade=0.25, y=-5),
   "v2": R(fx=3, fy=-29, fz=4, lean=-2, halo=1.0, fade=0.62, y=-7), "v3": R(fx=3, fy=-29, fz=4, lean=-2, halo=0.8, fade=0.92, y=-8)},
  [["v0", 3], ["v1", 4], ["v2", 4], ["v3", 3]])

w("appear", "pixelfx arcane/blink-in: the reverse: a dither of her fills in, the halo is already lit and dims (12 f)",
  {"a0": R(halo=1.0, fade=0.9, y=-8, lean=-2, fx=3, fy=-29, fz=4), "a1": R(halo=1.0, fade=0.55, y=-7, lean=-1, fx=3, fy=-28, fz=4),
   "a2": R(halo=0.8, fade=0.2, y=-5, lean=0, fx=0, fy=-24, fz=3), "a3": R(halo=0.5, y=-4, fx=-4, fy=-19)},
  [["a0", 3], ["a1", 3], ["a2", 3], ["a3", 3]])

w("tele", "pixelfx arcane/blink-out + blink-in + moves/holy-smite: she vanishes (14 f), is nowhere (10 f), steps out of the air next to you (8 f), "
  "draws the palm back with the halo lit (14 f = the tell: 22 f from her appearing to the blow, Night 02 B5), thrusts the open palm: a bolt of light (6 f), holds, and drifts back (38 f)",
  {"v0": R(fx=2, fy=-27, fz=4, lean=-1, halo=0.6, hy=-0.1), "v1": R(fx=3, fy=-29, fz=4, lean=-2, halo=1.0, fade=0.25, y=-5),
   "v2": R(fx=3, fy=-29, fz=4, lean=-2, halo=1.0, fade=0.62, y=-7), "v3": R(fx=3, fy=-29, fz=4, lean=-2, halo=0.8, fade=0.92, y=-8),
   "gone": R(fade=1.0, halo=0.0, y=-6),
   "a0": R(halo=1.0, fade=0.85, y=-7, lean=-2, fx=3, fy=-28, fz=4), "a1": R(halo=1.0, fade=0.45, y=-6, lean=-2, fx=3, fy=-28, fz=4),
   "a2": R(halo=0.95, fade=0.1, y=-5, lean=-3, fx=-2, fy=-31, fz=5, turn=0.9, hipTurn=0.9, headTurn=0.95),
   "w0": R(halo=1.0, y=-6, lean=-5, fx=-4, fy=-33, fz=6, turn=0.8, hipTurn=0.85, headTurn=0.85, bx=6, by=-22),
   "w1": R(halo=1.0, y=-7, lean=-6, fx=-6, fy=-35, fz=6, turn=0.75, hipTurn=0.8, headTurn=0.8, bx=5, by=-21, hy=-0.2),
   "t0": R(halo=1.0, y=-5, lean=4, fx=19, fy=-31, fz=5, turn=0.75, hipTurn=0.8, headTurn=0.85, bx=3, by=-20, ffx=1, ffy=-2),
   "t1": R(halo=1.0, y=-4, lean=7, fx=27, fy=-30, fz=5, turn=0.6, hipTurn=0.75, headTurn=0.8, bx=-1, by=-19, ffx=3, ffy=-2),
   "r0": R(halo=0.7, y=-4, lean=5, fx=25, fy=-29, fz=5, turn=0.7, hipTurn=0.8, headTurn=0.9, bx=2, by=-18),
   "r1": R(halo=0.4, y=-4, lean=3, fx=14, fy=-24, fz=4, turn=0.95, hipTurn=1.0, headTurn=1.05),
   "r2": R(halo=0.2, y=-4, lean=1, fx=-4, fy=-19), "r3": R(halo=0.0, y=-4)},
  [["v0", 3], ["v1", 4], ["v2", 4], ["v3", 3], ["gone", 10], ["a0", 3], ["a1", 3], ["a2", 2], ["w0", 6], ["w1", 8], ["t0", 2], ["t1", 4],
   ["r0", 8], ["r1", 10], ["r2", 10], ["r3", 10]],
  attack="tele", note="startup 46 (f0-45: she is gone f14-23, appears f24-31, draws back f32-45), active 6 (f46-51), recovery 38")

# ---------------------------------------------------------------------------------------------------- the feather fan
w("fan", "pixelfx holy/feather-burst: the arms cross low (8 f), sweep up and apart with the halo flaring (14 f), then both hands are thrown "
  "forward open and the feathers leave (f30), a long breath out (34 f)",
  {"f0": R(halo=0.3, y=-4, fx=-3, fy=-15, bx=3, by=-15),
   "f1": R(halo=0.55, y=-4, lean=-1, fx=5, fy=-14, bx=-5, by=-14, fz=5, bz=4),
   "f2": R(halo=0.9, y=-6, lean=-3, fx=-17, fy=-35, bx=17, by=-35, hy=-0.3),
   "f3": R(halo=1.0, y=-7, lean=-4, fx=-19, fy=-39, bx=19, by=-39, hy=-0.35),
   "f3b": R(halo=1.0, y=-6, lean=0, fx=2, fy=-34, fz=5, bx=2, by=-33, bz=4, turn=0.95, hipTurn=1.0, headTurn=1.0, hy=-0.1),  # the smear: the arms sweep through
   "f4": R(halo=1.0, y=-5, lean=5, fx=24, fy=-29, fz=5, bx=24, by=-27, bz=4, turn=0.8, hipTurn=0.9, headTurn=0.9),
   "f5": R(halo=0.7, y=-4, lean=3, fx=19, fy=-26, fz=5, bx=19, by=-24, bz=4, turn=0.9, hipTurn=1.0),
   "f6": R(halo=0.4, y=-4, lean=1, fx=6, fy=-20, bx=10, by=-19), "f7": R(halo=0.1, y=-4)},
  [["f0", 6], ["f1", 8], ["f2", 8], ["f3", 6], ["f3b", 2], ["f4", 8], ["f5", 12], ["f6", 12], ["f7", 10]],
  attack="fan", note="startup 30 (f0-29; the feathers leave on f30), active 8 (f30-37), recovery 34")

# ---------------------------------------------------------------------------------------------------- halo pillars
w("pillars", "pixelfx holy/holy-pillar (the pillar is the effect; her part is moves/holy-smite's raised hands): the halo flares gold and closes "
  "(14 f), both hands go up palms open with the head back (28 f), then they come down together and the pillars stand (f42), she holds, breathes out (40 f)",
  {"p0": R(halo=0.5, y=-5, fx=-5, fy=-22, bx=5, by=-22),
   "p1": R(halo=0.8, y=-6, lean=-1, fx=-9, fy=-31, bx=9, by=-31, hy=-0.2),
   "p2": R(halo=1.0, y=-8, lean=-2, fx=-8, fy=-42, bx=8, by=-42, hy=-0.4),
   "p3": R(halo=1.0, y=-9, lean=-3, fx=-6, fy=-47, bx=6, by=-47, hy=-0.45),
   "p3b": R(halo=1.0, y=-6, lean=2, fx=-6, fy=-26, bx=6, by=-26, hy=0.0),  # the smear: the hands drop through
   "p4": R(halo=1.0, y=-3, lean=5, crouch=2, fx=-6, fy=-9, bx=6, by=-9, hy=0.3, ffy=-3),
   "p5": R(halo=0.8, y=-3, lean=4, crouch=1, fx=-6, fy=-11, bx=6, by=-11, hy=0.2),
   "p6": R(halo=0.4, y=-4, lean=1, fx=-6, fy=-15, bx=6, by=-15), "p7": R(halo=0.1, y=-4)},
  [["p0", 6], ["p1", 8], ["p2", 14], ["p3", 12], ["p3b", 2], ["p4", 6], ["p5", 14], ["p6", 12], ["p7", 14]],
  attack="pillars", note="startup 42 (f0-41; the floor rings show from f10, the pillars stand on f42), active 6 (f42-47), recovery 40")

# ---------------------------------------------------------------------------------------------------- time stop
w("stop_in", "pixelfx arcane/time-stop: the halo lights, the near hand lifts a clock to her chest, both arms open wide: everything but you holds still (30 f)",
  {"s0": R(halo=0.3, y=-4), "s1": R(halo=0.7, y=-5, fx=-3, fy=-26, fz=5, hy=-0.1, lean=-1),
   "s2": R(halo=1.0, y=-7, fx=-17, fy=-30, bx=17, by=-30, lean=-2, hy=-0.3), "s3": R(halo=1.0, y=-8, fx=-21, fy=-32, bx=21, by=-32, lean=-2, hy=-0.35)},
  [["s0", 6], ["s1", 8], ["s2", 8], ["s3", 8]])

w("stop_hold", "pixelfx arcane/time-stop: she hangs open-armed with the halo breathing while the sigils turn on the floor",
  {"h0": R(halo=1.0, y=-8, fx=-21, fy=-32, bx=21, by=-32, lean=-2, hy=-0.35), "h1": R(halo=0.85, y=-9, fx=-22, fy=-33, bx=22, by=-33, lean=-2, hy=-0.3),
   "h2": R(halo=1.0, y=-8, fx=-21, fy=-31, bx=21, by=-31, lean=-2, hy=-0.35)},
  [["h0", 12], ["h1", 12], ["h2", 12]], loop=True)

w("stop_out", "time runs again: both palms snap shut towards you and the halo dims (20 f)",
  {"o0": R(halo=1.0, y=-6, fx=15, fy=-30, fz=5, bx=15, by=-28, bz=4, lean=4, turn=0.8, hipTurn=0.9, headTurn=0.9),
   "o1": R(halo=0.6, y=-5, fx=9, fy=-24, bx=10, by=-22, lean=2), "o2": R(halo=0.2, y=-4, lean=1)},
  [["o0", 6], ["o1", 7], ["o2", 7]])

# ---------------------------------------------------------------------------------------------------- hurt, withdraw, cutscene poses
w("hurt", "own: a flinch, the head goes back, the robes jump forward",
  {"h0": R(lean=-4, hy=-0.35, y=-6, halo=0.35, fx=-6, bx=10), "h1": R(lean=-2, hy=-0.15, y=-5, halo=0.15)},
  [["h0", 8], ["h1", 4]])

w("withdraw", "pixelfx arcane/blink-out, slowly: at no health left she bows her head, spreads her arms, the halo flares and she comes apart in a dither (40 f)",
  {"w0": R(lean=1, hy=0.4, y=-4, halo=0.4), "w1": R(lean=-1, hy=-0.2, y=-6, halo=1.0, fx=-17, fy=-28, bx=17, by=-28),
   "w2": R(lean=-2, y=-8, halo=1.0, fx=-19, fy=-31, bx=19, by=-31, fade=0.4), "w3": R(lean=-2, y=-10, halo=0.8, fx=-19, fy=-31, bx=19, by=-31, fade=0.8),
   "w4": R(fade=1.0, y=-10, halo=0.0)},
  [["w0", 10], ["w1", 10], ["w2", 8], ["w3", 6], ["w4", 6]])

w("catch", "own, for the opening fall cutscene (contact sheet only): both arms out and a little down, palms up, as if to catch someone falling; the head tilts",
  {"c0": R(lean=3, y=-4, fx=18, fy=-21, fz=5, bx=19, by=-19, bz=4, turn=0.75, hipTurn=0.85, headTurn=0.85, hy=0.25, halo=0.35, sl=1.2)},
  [["c0", 30]])
