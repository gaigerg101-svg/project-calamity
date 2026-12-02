#!/usr/bin/env python3
"""Run 18 lane B: phase 1's TALL UPRIGHT FORM (lane A's contract: data/bosses/desire_moves.json > hall_r18 > poses), on look C.

  python -I tools/r18b/desire_r18.py            (then a Godot import)

It is Run 17's builder (tools/r17b/desire_r17.py, itself Run 16's) plus this run's p1_* clips on top, written into the same sheet the game
loads (assets/bosses/desire_r15/), so every other clip stays as it was.

The form is Run 17's upright falling key `fallku0` (GG likes how it flows in 09_fall_3000m.png). Its new keys came from PixelLab
create_image_pro with that key as the character reference and style image (Desire's own art; no mock-up), and their in-betweens from
animate_image chains pinned at both keys (docs/pixellab_log_r18.md; raw in assets/wip/desire_r18/raw/, facing LEFT like every raw).
Drawn by rule here (no generation): the drift (the idle drawings tipped 12 degrees into the travel, RotSprite), the blink's dissolve (an
ordered dither eats the wrapped drawing from its edges), the smears; the coil's cocked claw and the lunge's leading claw go on the GLOW layer (gold only while the parry tell is on).

Placement: every new key is placed so its body's mass centre sits where `fallku0`'s does (it floats: no floor rule), except the lunge,
whose mass centre moves LUNGE_DX px forward. In-betweens of a chain move between their keys' offsets (Run 16's rule).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r17b"))
sys.path.insert(0, str(ROOT / "tools" / "boss_art"))
import desire_r17 as r17  # noqa: E402
from rotsprite import rotsprite  # noqa: E402

m = r17.m
b = r17.b
RAW18 = ROOT / "assets" / "wip" / "desire_r18" / "raw"
LUNGE_DX = 20  # px: the lunge's mass centre ahead of the hover's (raw faces left: -x)
DRIFT_DEG = -12.0  # RotSprite degrees clockwise: the raw faces left, so leaning into the travel tips the top to the left

_src17 = m.src_path


def _src_path(name: str) -> Path:
    p = RAW18 / f"{name}.png"
    return p if p.exists() else _src17(name)


m.src_path = _src_path

# the picks (proofs/r18/b/keys_a.png .. keys_c.png): candidate index per key
KEYS18 = {"p1armup0": "mass", "p1wingfan1": "mass", "p1summon1": "mass", "p1sag1": "mass", "p1coil3": "mass", "p1lunge2": "lunge",
          "p1hurt1": "mass", "p1slack0": "mass", "p1wrap0": "mass"}
CHAINS18 = {"c_armup": ("fallku0", "p1armup0", 4), "c_armdown": ("p1armup0", "fallku0", 4), "c_fan": ("fallku0", "p1wingfan1", 4),
            "c_fanopen": ("p1wingfan1", "fallku0", 4), "c_summon": ("fallku0", "p1summon1", 4), "c_sagup": ("p1sag1", "fallku0", 4),
            "c_summonsag": ("p1summon1", "p1sag1", 4), "c_sagin": ("fallku0", "p1sag1", 4), "c_coil": ("fallku0", "p1coil3", 4),
            "c_coillunge": ("p1coil3", "p1lunge2", 4), "c_lungeback": ("p1lunge2", "fallku0", 4), "c_hurtback": ("p1hurt1", "fallku0", 4),
            "c_wrap": ("fallku0", "p1wrap0", 4), "c_slackin": ("p1hurt1", "p1slack0", 4), "c_slackup": ("p1slack0", "fallku0", 4),
            "c_slackbr": ("p1slack0", "p1slack0", 4), "c_summonbr": ("p1summon1", "p1summon1", 4)}


def _mass(im: Image.Image) -> tuple[float, float]:
    px = im.load()
    xs = ys = n = 0
    for y in range(im.height):
        for x in range(im.width):
            if px[x, y][3]:
                xs += x
                ys += y
                n += 1
    return (xs / max(n, 1), ys / max(n, 1))


def tip(im: Image.Image, deg: float) -> Image.Image:
    """RotSprite about the mass centre (so the body stays where it was), palette and 0/255 alpha kept."""
    cx, cy = _mass(im)
    pad = Image.new("RGBA", (im.width * 2, im.height * 2), (0, 0, 0, 0))
    ox, oy = int(round(im.width - cx)), int(round(im.height - cy))
    pad.alpha_composite(im, (ox, oy))
    r = rotsprite(pad, deg)
    out = r.crop((ox, oy, ox + im.width, oy + im.height))
    return out


BAYER4 = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]


def dissolve(im: Image.Image, frac: float) -> Image.Image:
    """The blink: the drawing comes apart from its outer edge inward and from the bottom up, through a 4x4 ordered dither (no alpha blend).
    frac 0 = whole, 1 = gone."""
    out = im.copy()
    px = out.load()
    bb = im.getbbox()
    cx, cy = _mass(im)
    rmax = max(1.0, max(abs(bb[0] - cx), abs(bb[2] - cx), abs(bb[1] - cy), abs(bb[3] - cy)))
    for y in range(bb[1], bb[3]):
        for x in range(bb[0], bb[2]):
            if not px[x, y][3]:
                continue
            edge = max(abs(x - cx), abs(y - cy)) / rmax  # 1 at the rim
            low = (y - bb[1]) / max(1, bb[3] - bb[1])  # 1 at the feet
            k = 0.65 * edge + 0.35 * low
            t = (BAYER4[(y % 4) * 4 + (x % 4)] + 0.5) / 16.0
            if k * 0.5 + t * 0.5 < frac:
                px[x, y] = (0, 0, 0, 0)
    return out


def gone(im: Image.Image) -> Image.Image:
    """The blink's end: nothing left but one of its darkest pixels at its middle (the chain needs a box; nothing visible is held)."""
    out = Image.new("RGBA", im.size, (0, 0, 0, 0))
    cx, cy = _mass(im)
    px = im.load()
    dark = min(((x, y) for y in range(im.height) for x in range(im.width) if px[x, y][3]),
               key=lambda q: (sum(px[q[0], q[1]][:3]), abs(q[0] - cx) + abs(q[1] - cy)))
    out.putpixel((int(round(cx)), int(round(cy))), px[dark[0], dark[1]])
    return out


# the halo ring's centre on each key (raw px, read off proofs/r18/b/raw_keys_grid.png): fix_halo finds the ring there and draws look C's arc
HALO18 = {"p1armup0": (30, 32), "p1wingfan1": (47, 29), "p1summon1": (61, 33), "p1sag1": (28, 30), "p1coil3": (30, 32), "p1lunge2": (30, 35),
          "p1hurt1": (43, 27), "p1slack0": (31, 31), "p1wrap0": (59, 7)}


def shift(im: Image.Image, dx: int, dy: int) -> Image.Image:
    """A 1-2 px shudder: the same drawing moved by whole pixels inside its canvas (a convulsion's jerk between real drawings)."""
    out = Image.new("RGBA", im.size, (0, 0, 0, 0))
    out.alpha_composite(im, (dx, dy))
    return out


def crack_halo(im: Image.Image, src: str, stage: int) -> Image.Image:
    """The halo cracks (the transformation): stage 1 a 2 px gap opens in the middle of the arc; stage 2 the two halves drop apart (the front
    half 1 px, the back half 3 px) and a crumb falls under the gap. The arc's pixels are the builder's own (ARCS of the source drawing)."""
    arc = sorted(m.ARCS.get(src, set()))
    out = im.copy()
    if not arc:
        return out
    px = out.load()
    src_px = im.load()
    xs = [x for x, _y in arc]
    mid = (min(xs) + max(xs)) // 2
    cols = {q: src_px[q] for q in arc}
    for q in arc:
        px[q] = (0, 0, 0, 0)
    for (x, y), c in cols.items():
        if abs(x - mid) <= 1:
            continue  # the gap
        dy = 0 if stage < 2 else (1 if x < mid else 3)
        if 0 <= y + dy < out.height and not src_px[x, y + dy][3] or stage < 2:
            px[x, y + dy] = c
    if stage >= 2:
        y0 = min(y for _x, y in arc) + 6
        if 0 <= y0 < out.height:
            px[mid, y0] = cols[arc[len(arc) // 2]]
    return out


def no_flash(im: Image.Image) -> Image.Image:
    """The burst in-between came back with a bright yellow flash blob on its arms (gold means parry; no flash): those pixels go."""
    out = im.copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            r, g, bb, a = px[x, y]
            if a and r > 200 and g > 160 and bb < 150:
                px[x, y] = (0, 0, 0, 0)
    return out


# the transformation (docs/design/TRANSFORMATION.md lines 1-6): its keys and chains; the Hunger's own drawings by their sheet names (@)
KEYS_T = {"t_convulse0": "mass", "t_fold1": "mass", "t_unfold1": "mass", "t_hunger3": "mass"}
HALO_T = {"t_convulse0": (36, 32), "t_fold1": (27, 57), "t_unfold1": (49, 36), "t_hunger3": (24, 40)}
CHAINS_T = {"tc_in": ("p1hurt1", "t_convulse0", 4), "tc_jerk": ("t_convulse0", "t_convulse0", 8), "tc_fold": ("t_convulse0", "t_fold1", 8),
            "tc_burst": ("t_fold1", "t_unfold1", 4), "tc_crouch": ("t_unfold1", "rest", 4),
            # the lead (B1): the unfold read as the TALL form crouching: through the Hunger's proportions first (arms to the floor, the head
            # low, the spine hunched), then up into its crouch
            "tc_long": ("t_unfold1", "t_hunger3", 4), "tc_rise": ("t_hunger3", "rest", 4)}


def transform_clip() -> None:
    KEYS18.update(KEYS_T)
    for k in KEYS_T:
        m.KEYS[k] = "rest"
    m.HALO_AT.update(HALO_T)
    m.CHAINS.update(CHAINS_T)
    CHAINS18.update({k: v for k, v in CHAINS_T.items() if v[1] != "rest"})
    D = m.DERIVE
    D["tj_r1"] = ("tc_jerk_2", shift, 1, 0)
    D["tj_l1"] = ("tc_jerk_4", shift, -1, -1)
    D["tj_r2"] = ("tc_jerk_6", shift, 2, 1)
    D["tj_crack1"] = ("tc_jerk_7", crack_halo, "tc_jerk_7", 1)
    D["tj_crack2"] = ("tc_jerk_7", crack_halo, "tc_jerk_7", 2)
    for i in range(1, 8):
        D[f"tf_{i}"] = (f"tc_fold_{i}", crack_halo, f"tc_fold_{i}", 2)
    D["tf_key"] = ("t_fold1", crack_halo, "t_fold1", 2)
    D["tf_keyb"] = ("tf_key", m.breathe, 1, 1)
    D["tu_key"] = ("t_unfold1", crack_halo, "t_unfold1", 2)
    for i in range(1, 4):
        D[f"tcr_{i}"] = (f"tc_crouch_{i}", crack_halo, f"tc_crouch_{i}", 2)
        D[f"tl_{i}"] = (f"tc_long_{i}", crack_halo, f"tc_long_{i}", 2)
        D[f"trs_{i}"] = (f"tc_rise_{i}", crack_halo, f"tc_rise_{i}", 2)
    D["th_key"] = ("t_hunger3", crack_halo, "t_hunger3", 2)
    D["th_keyb"] = ("th_key", m.breathe, 1, 1)
    D["th_r1"] = ("th_key", shift, 1, 0)
    D["th_l1"] = ("th_keyb", shift, -1, -1)
    D["th_r2"] = ("th_key", shift, 2, 1)
    D["tf_r1"] = ("tf_key", shift, 1, 0)
    D["tf_l1"] = ("tf_keyb", shift, -1, 1)
    m.SMEAR_OF["tu_sm"] = ("t_unfold1", 8, 0.7)  # the burst: the unfolded key smeared back toward the fold (the generated burst in-betweens
    D["tu_smc"] = ("tu_sm", crack_halo, "t_unfold1", 2)  # had a yellow flash blob on their arms: unused, see no_flash)
    m.CLIPS["p1_transform"] = {"seq": [
        ("p1hurt1", 6), ("tc_in_1", 4), ("tc_in_2", 4), ("tc_in_3", 4), ("t_convulse0", 6),             # 1-2: the parry's reel, it seizes up
        ("tc_jerk_1", 3), ("tj_r1", 3), ("tc_jerk_3", 3), ("tj_l1", 3), ("tc_jerk_5", 3), ("tj_r2", 3),  # 3: it convulses (real drawings and
        ("tc_jerk_7", 3), ("tc_jerk_5", 3), ("tj_l1", 3), ("tc_jerk_3", 3), ("tj_r1", 3), ("tc_jerk_1", 3),   # 1-2 px jerks between them)
        ("tj_crack1", 8), ("tj_r2", 3), ("tj_crack2", 8),                                                 # the halo cracks, the halves drop
        ("tf_1", 4), ("tf_2", 4), ("tf_3", 4), ("tf_4", 4), ("tf_5", 4), ("tf_6", 4), ("tf_7", 4),           # 4: it folds in on itself
        ("tf_key", 6), ("tf_keyb", 5), ("tf_r1", 4), ("tf_key", 5), ("tf_l1", 4), ("tf_keyb", 4),        # held small, breathing, twitching
        ("tu_smc", 4), ("tu_key", 10),                                                                   # 5: it bursts open, the arms punch out
        ("tl_1", 4), ("tl_2", 4), ("tl_3", 4), ("th_key", 6), ("th_keyb", 6),                            # the arms grow to the floor, it hunches
        # 6 (the lead, B1: the upright scream read as the tall form again): it roars IN the Hunger's hunch, shuddering, real drawings and
        # 1-2 px jerks, nothing held over 12 ticks
        ("th_r2", 4), ("th_key", 5), ("th_l1", 3), ("th_keyb", 6), ("tl_3", 4), ("th_key", 5), ("th_r1", 3), ("th_keyb", 6),
        ("th_l1", 3), ("th_key", 6), ("th_r2", 3), ("th_keyb", 6), ("th_key", 5)]}


# Lane A (phase 2, 17:20): the Hunger crawls over everything. Its stalk loop baked offline, lossless (whole 90 / 180 degree turns of the
# same drawings: no new pixels): `stalk_wall` climbing a wall it faces (its hands and feet on the wall at the anchor's column, the body
# to its left, head up), `stalk_under` hanging under a ceiling (its hands and feet on the ceiling, the body hanging below, its 'feet'
# socket = the contact point: the node goes STALK_UNDER_DROP px under the ceiling), `leap` (the tucked evade hop, 14 ticks).
STALK = ["tw_idle_16"] + [f"tw_stalkw_{i}" for i in range(1, 8)]
STALK_UNDER_TOP = 6  ## cell row of the hands/feet on the ceiling


def turn_cw(im: Image.Image) -> Image.Image:
    return im.transpose(Image.Transpose.ROTATE_270)  # raw faces left: a clockwise turn here is the climb up a wall in front, facing +x


def flip_v(im: Image.Image) -> Image.Image:
    return im.transpose(Image.Transpose.FLIP_TOP_BOTTOM)


def crawl_clips() -> None:
    for n in STALK:
        m.DERIVE[f"sw_{n}"] = (n, turn_cw)
        m.DERIVE[f"su_{n}"] = (n, flip_v)
    m.CLIPS["stalk_wall"] = {"loop": True, "seq": [(f"sw_{n}", 6) for n in STALK]}
    m.CLIPS["stalk_under"] = {"loop": True, "seq": [(f"su_{n}", 6) for n in STALK]}
    # Lane A (18:10): `crawl`, the Hunger walking on all fours on the deck (it played `broken`, a kneel): its own crouch key t_hunger3 and
    # 7 PixelLab in-betweens (animate_image pinned back to the key, seed 1902): 8 drawings x 6 ticks, its hands and feet on the anchor's row
    m.CHAINS["crawlloop"] = ("t_hunger3", "t_hunger3", 8)
    CHAINS18["crawlloop"] = ("t_hunger3", "t_hunger3", 8)
    m.DERIVE["cr_0"] = ("t_hunger3", shift, 0, 0)
    for i in range(1, 8):
        m.DERIVE[f"cr_{i}"] = (f"crawlloop_{i}", shift, 0, 0)
    m.CLIPS["crawl"] = {"loop": True, "seq": [(f"cr_{i}", 6) for i in range(8)]}
    # its planted foot travels about 16 px per 24 ticks in the cell: no slide at ~0.7 px/tick (crawl) or ~1.3 px/tick (crawl_fast, 3 a drawing)
    m.CLIPS["crawl_fast"] = {"loop": True, "seq": [(f"cr_{i}", 3) for i in range(8)]}
    # the leap leaves and lands through the crawl's own rise (tc_rise_1, _2: the hunch on all fours lifting into the flat flight, the
    # same colours), so it never pops from all fours to the hop (checked in lane A's Cloister, 18:40)
    m.CLIPS["leap"] = {"seq": [("tc_rise_1", 2), ("tc_rise_2", 2), ("@r16_tw_hop_4", 3), ("@r16_tw_hop_5", 3), ("tc_rise_2", 2), ("tc_rise_1", 2)]}


# PHASE 3 (the lead, 17:20, "P3 POSES"): few strong poses for the Fall, each key held >= 8 ticks and nothing over 12 (GG: "the attacks feel
# clunky and the animations are hard to read"; today's Fall wind-ups flicker through in-betweens, none held 8). New keys from the Fall's own
# winged drawings (spread1, fallk0 as references): the dive coil (wings high, tipped head-down), the stooping dive (wings folded, an arrow),
# the open cast (chest out, arms and wings widest), hungry eyes (hands cupped before its face). The lance and the curtain use its existing
# raised-arm and spread drawings; hurt and stagger are the tall form's (the same body in the Fall).
KEYS_P3 = {"p3coil0": "mass", "p3dive2": "mass", "p3open0": "mass", "p3eyes3": "mass"}
HALO_P3 = {"p3coil0": (28, 59), "p3dive2": (36, 63), "p3open0": (69, 26), "p3eyes3": (42, 24)}
CHAINS_P3 = {"c3_coil": ("fallku0", "p3coil0", 4), "c3_dive": ("p3coil0", "p3dive2", 4), "c3_diveback": ("p3dive2", "fallku0", 4),
             "c3_open": ("fallku0", "p3open0", 4), "c3_openback": ("p3open0", "fallku0", 4), "c3_eyes": ("fallku0", "p3eyes3", 4),
             "c3_eyesback": ("p3eyes3", "fallku0", 4)}
P3_TICKS = {"p3_glide": 48, "p3_cast_open": 40, "p3_cast_open_hold": 32, "p3_cast_open_recover": 24, "p3_plunge_windup": 44, "p3_plunge": 12,
            "p3_plunge_recover": 24, "p3_lance": 44, "p3_curtain": 40, "p3_eyes": 40, "p3_eyes_recover": 24, "p3_hurt": 10, "p3_stagger": 90}


def p3_clips() -> None:
    KEYS18.update(KEYS_P3)
    for k in KEYS_P3:
        m.KEYS[k] = "rest"
    m.HALO_AT.update(HALO_P3)
    m.CHAINS.update(CHAINS_P3)
    CHAINS18.update(CHAINS_P3)
    D = m.DERIVE
    D["p3_openb"] = ("p3open0", m.breathe, 1, 1)
    D["p3_coilb"] = ("p3coil0", m.breathe, 1, -1)
    D["p3_eyesb"] = ("p3eyes3", m.breathe, 1, 1)
    m.SMEAR_OF["p3_dive_sm"] = ("c3_dive_2", 8, 0.8)
    C = m.CLIPS
    # lane A's P3 CONTRACT (r18a 6618d53d, fall_r18): ticks and drawings as asked; every drawing FLIES (wings working, legs trailing)
    D["p3_open_r1"] = ("p3open0", shift, 1, -1)
    D["p3_open_l1"] = ("p3_openb", shift, -1, 0)
    C["p3_glide"] = {"loop": True, "seq": list(C["p1_drift"]["seq"])}  # the hover key tipped into the glide: 6 drawings, 48 ticks
    C["p3_cast_open"] = {"hold": [20, 40], "seq": [("fallku0", 4), ("c3_open_1", 4), ("c3_open_2", 5), ("c3_open_3", 7), ("p3open0", 10), ("p3_openb", 10)]}
    C["p3_cast_open_hold"] = {"loop": True, "seq": [("p3open0", 8), ("p3_openb", 8), ("p3_open_r1", 8), ("p3_open_l1", 8)]}
    C["p3_cast_open_recover"] = {"seq": [("c3_openback_1", 6), ("c3_openback_2", 6), ("c3_openback_3", 6), ("fallku0", 6)]}
    C["p3_plunge_windup"] = {"hold": [20, 44], "seq": [("fallku0", 4), ("c3_coil_1", 5), ("c3_coil_2", 5), ("c3_coil_3", 6), ("p3coil0", 12), ("p3_coilb", 12)]}
    C["p3_plunge"] = {"seq": [("p3_dive_sm", 3), ("c3_dive_3", 3), ("p3dive2", 6)]}
    C["p3_plunge_recover"] = {"seq": [("c3_diveback_1", 6), ("c3_diveback_2", 6), ("c3_diveback_3", 6), ("fallku0", 6)]}
    C["p3_lance"] = {"hold": [8, 44], "seq": [("@r16_tw_rear_4", 4), ("@r16_tw_rear_5", 4), ("@r16_lance0", 12), ("@r16_lance0_h1", 12), ("@r16_lance0_h2", 12)]}
    C["p3_curtain"] = {"hold": [12, 40], "seq": [("fallku0", 4), ("c3_open_1", 4), ("c3_open_2", 4), ("@r16_spread1", 8), ("@r16_tw_spreadh_1", 10), ("@r16_tw_spreadh_2", 10)]}
    C["p3_eyes"] = {"hold": [20, 40], "seq": [("fallku0", 4), ("c3_eyes_1", 5), ("c3_eyes_2", 5), ("c3_eyes_3", 6), ("p3eyes3", 10), ("p3_eyesb", 10)]}
    C["p3_eyes_recover"] = {"seq": [("c3_eyesback_1", 6), ("c3_eyesback_2", 6), ("c3_eyesback_3", 6), ("fallku0", 6)]}
    C["p3_hurt"] = {"seq": list(C["p1_hurt"]["seq"])}
    C["p3_stagger"] = {"seq": list(C["p1_stagger"]["seq"])}


# The entrance (C1): the tall form waits at the lectern with its back to him and turns to him (the old intro used the Hunger's back and
# turn: phase 1 is the tall form now). Back = its own drawings mirrored (the scene's flip shows them facing away); the turn goes through
# the narrow wrap (side-on to front), the open-cast key held as its front-facing beat, then its open recover into the hover.
BACK = ["fallku0"] + [f"tw_fallu_{i}" for i in range(1, 8)]


def entrance_clips() -> None:
    for n in BACK + ["c_wrap_1"]:
        m.MIRROR[f"mb_{n}"] = n
    m.CLIPS["p1_back_idle"] = {"loop": True, "seq": [(f"mb_{n}", 8) for n in BACK]}
    m.CLIPS["p1_turn"] = {"seq": [("mb_fallku0", 6), ("mb_c_wrap_1", 6), ("c_wrap_2", 6), ("p3open0", 24), ("c3_openback_1", 6), ("c3_openback_3", 6), ("fallku0", 6)]}


def p1_clips() -> None:
    crawl_clips()
    entrance_clips()
    m.HALO_AT.update(HALO18)
    transform_clip()
    # line 7: the Hunger crashes out head first at the east wall (its own flight drawings, the launch smear first); loops while it flies
    # C3 without a hook (GG: no hooks in phase 2): it lunges, its claw closes on HIM, and it hauls him backward over the Edge, claw flexing
    m.CLIPS["c3_grab"] = {"seq": [("@r16_flightb2", 3), ("@r16_fl_reach", 4), ("@r16_fl_close1", 3), ("@r16_fl_close2", 8)]}
    m.CLIPS["c3_haul"] = {"loop": True, "seq": [("@r16_fl_close2", 8), ("@r16_fl_close1", 4), ("@r16_fl_close2", 8), ("@r16_fl_reach", 3), ("@r16_fl_close1", 3)]}
    m.CLIPS["t_crash"] = {"loop": True, "seq": [("@r16_launch", 3), ("@r16_flightb2", 4), ("@r16_tw_flyb_1", 4), ("@r16_tw_flyb_2", 4),
                                                ("@r16_tw_flyb_3", 4), ("@r16_flightb2", 4)]}
    for k, rule in KEYS18.items():
        m.KEYS[k] = "rest"  # placed by p1_place() below, after offsets() ran
    m.CHAINS.update(CHAINS18)
    S = m.SMEAR_OF
    S["p1_armdn_sm"] = ("c_armdown_1", 4, 0.6)
    S["p1_fanop_sm"] = ("c_fanopen_1", 4, 0.7)
    S["p1_lunge_sm"] = ("c_coillunge_2", 6, 0.7)
    D = m.DERIVE
    for i in range(1, 8):
        D[f"p1_dr_{i}"] = (f"tw_fallu_{i}", tip, DRIFT_DEG)
    D["p1_dr_0"] = ("fallku0", tip, DRIFT_DEG)
    D["p1_wrap_d1"] = ("p1wrap0", dissolve, 0.42)
    D["p1_wrap_d2"] = ("p1wrap0", dissolve, 0.72)
    D["p1_wrap_gone"] = ("p1wrap0", gone)
    D["p1_coil_gb"] = ("p1coil3", m.breathe, 1, 1)
    D["p1_armup_b"] = ("p1armup0", m.breathe, 1, 1)  # the held cast keys breathe (nothing held over 12 ticks)
    D["p1_fan_b"] = ("p1wingfan1", m.breathe, 1, -1)
    D["p1_summon_b"] = ("p1summon1", m.breathe, 1, 1)
    C = m.CLIPS
    C["p1_idle"] = {"loop": True, "seq": [("fallku0", 8)] + [(f"tw_fallu_{i}", 8) for i in range(1, 8)]}
    C["p1_drift"] = {"loop": True, "seq": [(f"p1_dr_{i}", 8) for i in (0, 1, 3, 4, 5, 7)]}
    C["p1_cast_a"] = {"hold": [18, 40], "seq": [("fallku0", 4), ("c_armup_1", 4), ("c_armup_2", 4), ("c_armup_3", 6), ("p1armup0", 11), ("p1_armup_b", 11)]}
    C["p1_cast_a_release"] = {"seq": [("p1_armdn_sm", 4), ("c_armdown_2", 6)]}
    C["p1_cast_b"] = {"hold": [18, 40], "seq": [("fallku0", 4), ("c_fan_1", 4), ("c_fan_2", 4), ("c_fan_3", 6), ("p1wingfan1", 11), ("p1_fan_b", 11)]}
    C["p1_cast_b_release"] = {"seq": [("p1_fanop_sm", 4), ("c_fanopen_2", 6)]}
    C["p1_cast_c"] = {"hold": [20, 44], "seq": [("fallku0", 4), ("c_summon_1", 5), ("c_summon_2", 5), ("c_summon_3", 6), ("p1summon1", 12), ("p1_summon_b", 12)]}
    C["p1_cast_c_hold"] = {"loop": True, "seq": [("p1summon1", 8), ("c_summonbr_1", 8), ("c_summonbr_2", 8), ("c_summonbr_3", 8)]}  # extra: the Rose Dance's long hold, breathing
    C["p1_cast_c_release"] = {"seq": [("c_summonsag_1", 5), ("c_summonsag_2", 5)]}  # extra: summon -> the recover's sag without a pop
    C["p1_cast_recover"] = {"seq": [("c_sagin_2", 6), ("p1sag1", 10), ("c_sagup_1", 7), ("c_sagup_3", 7)]}
    C["p1_lunge_windup"] = {"hold": [32, 44], "seq": [("fallku0", 4), ("c_coil_1", 5), ("c_coil_2", 5), ("c_coil_3", 6), ("p1coil3", 12), ("p1_coil_gb", 12)]}
    C["p1_lunge"] = {"seq": [("p1_lunge_sm", 3), ("c_coillunge_3", 3), ("p1lunge2", 6)]}
    C["p1_lunge_recover"] = {"seq": [("c_lungeback_1", 9), ("c_lungeback_2", 9), ("c_lungeback_3", 9), ("fallku0", 9)]}
    C["p1_hurt"] = {"seq": [("p1hurt1", 4), ("c_hurtback_2", 3), ("c_hurtback_3", 3)]}
    C["p1_blink_out"] = {"seq": [("c_wrap_1", 2), ("c_wrap_2", 2), ("c_wrap_3", 3), ("p1wrap0", 3), ("p1_wrap_d1", 3), ("p1_wrap_d2", 2), ("p1_wrap_gone", 1)]}
    # (lane A holds the blink's last drawing while it is away, ~20 ticks in play: that drawing is empty, so nothing visible is held)
    C["p1_blink_in"] = {"seq": [("p1_wrap_d2", 2), ("p1_wrap_d1", 2), ("p1wrap0", 2), ("c_wrap_3", 3), ("c_wrap_2", 2), ("c_wrap_1", 3)]}
    C["p1_stagger"] = {"seq": [("p1hurt1", 6), ("c_slackin_1", 6), ("c_slackin_2", 6), ("c_slackin_3", 6), ("p1slack0", 11), ("c_slackbr_1", 11),
                               ("c_slackbr_2", 11), ("c_slackbr_3", 11), ("p1slack0", 12), ("c_slackup_1", 3), ("c_slackup_2", 3), ("c_slackup_3", 4)]}
    p3_clips()


P1_TICKS = {"p1_idle": 64, "p1_drift": 48, "p1_cast_a": 40, "p1_cast_a_release": 10, "p1_cast_b": 40, "p1_cast_b_release": 10, "p1_cast_c": 44,
            "p1_cast_recover": 30, "p1_lunge_windup": 44, "p1_lunge": 12, "p1_lunge_recover": 36, "p1_hurt": 10, "p1_blink_out": 16,
            "p1_blink_in": 14, "p1_stagger": 90}


def check_p1() -> list[str]:
    bad = []
    try:
        poses = json.loads((ROOT / "data" / "bosses" / "desire_moves.json").read_text(encoding="utf-8"))["hall_r18"]["poses"]
    except (KeyError, OSError):
        poses = {}
    for clip, want in P1_TICKS.items():
        spec = m.CLIPS.get(clip)
        if spec is None:
            bad.append(f"{clip}: missing")
            continue
        got = sum(t for _s, t in spec["seq"])
        want = int(poses.get(clip, {}).get("ticks", want))
        if got != want:
            bad.append(f"{clip}: {got} ticks, contract {want}")
        n = len({s for s, _t in spec["seq"]})
        need = int(poses.get(clip, {}).get("drawings", 1))
        if n < need:
            bad.append(f"{clip}: {n} drawings, contract {need}")
    return bad


_offsets = m.offsets


def _offsets18(pal: list):
    off, ims = _offsets(pal)
    fx, fy = _mass(ims["fallku0"])
    base = off["fallku0"]
    for k, rule in KEYS18.items():
        if k not in ims:
            continue
        kx, ky = _mass(ims[k])
        dx = -LUNGE_DX if rule == "lunge" else 0
        off[k] = (int(round(base[0] + fx - kx + dx)), int(round(base[1] + fy - ky)))
    # the chains between them again, with the keys' new offsets (offsets() placed them from the "rest" placeholders)
    for chain, (ka, kb, n) in CHAINS18.items():
        for i in range(1, n):
            name = f"{chain}_{i}"
            if name in ims:
                a, c = off[ka], off[kb]
                off[name] = (int(round(a[0] + (c[0] - a[0]) * i / n)), int(round(a[1] + (c[1] - a[1]) * i / n)))
    for name, (src, _n, _share) in m.SMEAR_OF.items():
        if name.startswith(("p1_", "p3_", "tu_")):
            off[name] = off[src]
    for name, spec in m.DERIVE.items():
        if name.startswith(("p1_", "p3_", "t", "sw_", "su_")) and spec[0] in off:
            off[name] = off[spec[0]]
    # the crawl's turned drawings: the wall climb's contact (its raw left edge, the cell's right after the flip) on the anchor's column, its
    # lowest pixel on the anchor's row; the ceiling crawl's contact (its top) on STALK_UNDER_TOP, its x as the stalk drawing's
    for n in STALK:
        for pre in ("sw_", "su_"):
            nm = pre + n
            if nm not in ims:
                continue
            bb = ims[nm].getbbox()
            if pre == "sw_":
                off[nm] = (b.CELL[0] - 1 - b.ANCHOR[0] - bb[0], b.ANCHOR[1] - bb[3])
            else:
                src_bb = ims[n].getbbox()
                off[nm] = (off[n][0], STALK_UNDER_TOP - bb[1])
    # the crawl: one x for all 8 (no slide inside the cell); each drawing's lowest pixel (its planted claw or foot) on the anchor's row,
    # so a limb always touches the deck (the body dips 1-2 px as a limb lifts: its weight)
    cr = [f"cr_{i}" for i in range(8) if f"cr_{i}" in ims]
    if cr and "t_hunger3" in off:
        for n in cr:
            off[n] = (off["t_hunger3"][0], b.ANCHOR[1] - ims[n].getbbox()[3])
    for name, src in m.MIRROR.items():
        if name.startswith("mb_") and name in ims and src in off:
            off[name] = (2 * b.ANCHOR[0] + 1 - ims[src].width - off[src][0], off[src][1])
    # nothing may stick out of the cell: clamp each p1 drawing's offset so its box stays inside 160 x 128
    for name in list(off):
        if not (name.startswith(("p1", "c_", "sw_", "su_", "p3", "c3_", "mb_"))) or name not in ims:
            continue
        bb = ims[name].getbbox()
        if bb is None:  # an empty drawing (the blink's gone)
            continue
        ox, oy = off[name]
        ox = max(-bb[0], min(ox, b.CELL[0] - bb[2]))
        oy = max(-bb[1], min(oy, b.CELL[1] - bb[3]))
        off[name] = (ox, oy)
    return off, ims


m.offsets = _offsets18
_r17_hall = r17.r17_hall


def _hall_and_p1() -> None:
    _r17_hall()
    p1_clips()


r17.r17_hall = _hall_and_p1


# Gold means parry, and the base art has none (Run 16: every gold pixel is made bone; the game tints the GLOW layer gold for a parry tell,
# DesireVisual.set_tell). So the coil's cocked claw and the lunge's leading claw go onto the glow layer (their own bone pixels): they turn gold
# exactly while lane A's tell is on, like the halo arc. Cell px boxes (facing +x), found on proofs/r18/b/coil_grid.png.
GLOW_CLAW: dict[str, tuple[int, int, int, int] | str] = {"r16_c_coil_3": (36, 57, 52, 67), "r16_p1coil3": (36, 57, 52, 67), "r16_p1_coil_gb": (36, 57, 52, 67),
                                                     "r16_p1_lunge_sm": "front", "r16_c_coillunge_3": "front", "r16_p1lunge2": "front",
                                                     # the Fall's plunge (lane A: claws gold from the wind-up's tick 14): coil and dive
                                                     "r16_p3coil0": (44, 74, 66, 92), "r16_p3_coilb": (44, 74, 66, 92),  # its drawn-back claw
                                                     "r16_p3_dive_sm": "front", "r16_c3_dive_3": "front", "r16_p3dive2": "front"}


def glow_claws(meta: dict) -> int:
    sheet = Image.open(b.OUT / "desire.png").convert("RGBA")
    glow = Image.open(b.OUT / "desire_glow.png").convert("RGBA")
    sp, gp = sheet.load(), glow.load()
    idx = {f["filename"]: i for i, f in enumerate(meta["frames"])}
    n = 0
    for name, box in GLOW_CLAW.items():
        if name not in idx:
            continue
        fr = meta["frames"][idx[name]]["frame"]
        if box == "front":  # the leading claw: the front-most 14 px of the drawing, rows round the hand
            hx, hy = meta["sockets"][name]["hand_r"]
            box = (hx - 14, hy - 10, hx + 1, hy + 11)
        x0, y0, x1, y1 = box
        for y in range(max(0, y0), min(fr["h"], y1)):
            for x in range(max(0, x0), min(fr["w"], x1)):
                c = sp[fr["x"] + x, fr["y"] + y]
                lum = 0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2]
                if c[3] and lum > 120:  # the bone of the fingers and claws, not the dark nails' ink
                    gp[fr["x"] + x, fr["y"] + y] = c
                    n += 1
    glow.save(b.OUT / "desire_glow.png")
    return n


# Lead (B1 look): the fan's wings came back in a BROWN ramp, a palette pop against the crimson/cream drawings round them. Every tall-form
# drawing is held to the idle's ramp: the brown goes to the wing's wine, the peach skin light to bone (it reads orange under the Hall's light).
RAMP_FIX = {(59, 34, 31): (78, 16, 48), (239, 184, 147): (217, 203, 176), (143, 128, 240): (118, 108, 152)}
# (the muted desire_gold tan of the wing bones, (176, 141, 87), is the idle's own colour: kept, so nothing pops into the hover key)


def ramp_fix(meta: dict) -> int:
    sheet = Image.open(b.OUT / "desire.png").convert("RGBA")
    sp = sheet.load()
    n = 0
    for f in meta["frames"]:
        if not f["filename"].startswith(("r16_p1", "r16_c_", "r16_t_", "r16_tc_", "r16_tj_", "r16_tf_", "r16_tb_", "r16_tu_", "r16_tcr_", "r16_tl_", "r16_th_", "r16_trs_", "r16_p3", "r16_c3_")):
            continue
        fr = f["frame"]
        for y in range(fr["y"], fr["y"] + fr["h"]):
            for x in range(fr["x"], fr["x"] + fr["w"]):
                c = sp[x, y]
                if c[3] and c[:3] in RAMP_FIX:
                    sp[x, y] = RAMP_FIX[c[:3]] + (255,)
                    n += 1
    sheet.save(b.OUT / "desire.png")
    return n


def p1_sockets(meta: dict) -> int:
    """The builder's sockets are guessed from the outline (a head at the top-most pixel): on the tall form's poses that put the head on a
    raised hand. Here: halo = the middle of the arc (the glow layer's own pixels round the old guess), head = 7 px under it, hand_r = the
    raised hand's top (arm-up and summoning poses) or the front-most pixel at hand height (the rest), wrist 6 px behind it."""
    sheet = Image.open(b.OUT / "desire.png").convert("RGBA")
    glow = Image.open(b.OUT / "desire_glow.png").convert("RGBA")
    sp, gp = sheet.load(), glow.load()
    names = {s for c, spec in m.CLIPS.items() if c.startswith("p1_") for s, _t in spec["seq"]}
    idx = {f["filename"]: i for i, f in enumerate(meta["frames"])}
    done = 0
    for raw in names:
        name = "r16_" + raw if "r16_" + raw in idx else raw
        if name not in idx:
            continue
        fr = meta["frames"][idx[name]]["frame"]
        ox, oy, w, h = fr["x"], fr["y"], fr["w"], fr["h"]
        gl = [(x, y) for y in range(h) for x in range(w) if gp[ox + x, oy + y][3] and y < h * 0.6]
        body = [(x, y) for y in range(h) for x in range(w) if sp[ox + x, oy + y][3]]
        if not body:
            continue
        s = meta["sockets"][name]
        if gl:
            gx = sum(p[0] for p in gl) / len(gl)
            gy = sum(p[1] for p in gl) / len(gl)
            s["halo"] = [int(round(gx)), int(round(gy))]
            s["head"] = [int(round(gx)), int(round(gy)) + 7]
        up = raw.startswith(("p1armup", "c_armup_3", "p1summon", "c_summon_3", "c_summonbr", "p1_armdn")) or raw == "c_armdown_1"
        if up:
            top = min(body, key=lambda p: (p[1], -p[0]))
            hand = top
        else:
            hy0 = int(s.get("chest", [80, 60])[1])
            low = [p for p in body if p[1] >= hy0]
            hand = max(low or body, key=lambda p: (p[0], -p[1]))
        s["hand_r"] = [hand[0], hand[1]]
        s["palm"] = [hand[0], hand[1]]
        s["wrist_r"] = [hand[0] - 6, hand[1] + (4 if up else 0)]
        done += 1
    return done


def main() -> int:
    rc = r17.main()
    bad = check_p1()
    if bad:
        print("P1 CONTRACT MISMATCH:")
        for line in bad:
            print("  ", line)
        return 3
    meta_path = b.OUT / "desire.json"
    meta = json.loads(meta_path.read_text())
    for f in meta["frames"]:
        n = f["filename"]
        if n.startswith("r16_sw_"):
            meta["sockets"][n]["feet"] = [b.ANCHOR[0], b.ANCHOR[1] - 40]  # on the wall, about its middle
        elif n.startswith("r16_su_"):
            meta["sockets"][n]["feet"] = [b.ANCHOR[0], STALK_UNDER_TOP]  # on the ceiling
        elif n.startswith("r16_cr_"):
            meta["sockets"][n]["feet"] = [b.ANCHOR[0], b.ANCHOR[1]]  # on the deck
    print("tall-form pixels held to the idle's ramp:", ramp_fix(meta))
    print("p1 sockets set:", p1_sockets(meta))
    print("claw pixels on the glow layer (gold only with the parry tell):", glow_claws(meta))
    for clip in m.CLIPS:
        if clip.startswith(("p1_", "p3_")) or clip in ("stalk_wall", "stalk_under", "leap", "crawl", "crawl_fast", "t_crash", "c3_grab", "c3_haul"):
            meta["animations"][clip]["source"] = "R18 B (tools/r18b/desire_r18.py): the tall form, drawn to data/bosses/desire_moves.json > hall_r18"
    meta_path.write_text(json.dumps(meta, indent=1))
    for clip, want in P3_TICKS.items():
        got = sum(t for _s, t in m.CLIPS[clip]["seq"])
        if got != want:
            print("P3 MISMATCH", clip, got, want)
    print("p3 clips:", {c: sum(t for _s, t in m.CLIPS[c]["seq"]) for c in P3_TICKS})
    print("p1 clips:", {c: sum(t for _s, t in m.CLIPS[c]["seq"]) for c in m.CLIPS if c.startswith("p1_")})
    return rc


if __name__ == "__main__":
    raise SystemExit(main())
