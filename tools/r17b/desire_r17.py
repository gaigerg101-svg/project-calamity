#!/usr/bin/env python3
"""Run 17 lane B: Desire's Hall moves redrawn to lane A's Run 17 contract (data/bosses/desire_moves.json > hall_r17), on look C.

  python -I tools/r17b/desire_r17.py            (then a Godot import)

It is Run 16's builder (tools/r16b/desire_r16.py: every clip, key, chain and hand edit it knows) plus this run's changes on top:
  - new PixelLab in-between chains (raw in assets/wip/desire_r17/raw/, logged in docs/pixellab_log_r17_b.md) where a strike popped from one
    drawing to a very different one: the Snatch's BITE, the Rake's SWEEP, the Grasp's SLAM, the Volley's BEAT;
  - lane A's Run 17 ticks (the Rake's wind-up 36 -> 40);
  - a downward smear for the Grasp's slam (Run 16 only had sideways ones).
Same output as Run 16 (assets/bosses/desire_r15/, the sheet the game loads), so every other clip stays exactly as it was.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r16b"))
import desire_r16 as m  # noqa: E402

b = m.b
RAW17 = ROOT / "assets" / "wip" / "desire_r17" / "raw"

# lane A's Run 17 Hall contract (r17a 1c08eb0b, hall_r17): clip -> (ticks, starts). Read from the json when it has the block (after the merge).
HALL: dict[str, tuple[int, list[int]]] = {
    "lunge_windup": (44, [0, 5, 10, 18, 32, 38]), "lunge_strike": (10, [0, 2, 8]), "lunge_recover": (46, [0, 6, 12, 30, 36, 41]),
    "rake_windup": (40, [0, 5, 11, 30, 35]), "rake_strike": (8, [0, 2, 6]), "rake_recover": (36, [0, 6, 12, 26, 31]),
    "grasp_windup": (44, [0, 6, 14, 34, 40]), "grasp_strike": (6, [0, 2]), "grasp_recover": (58, [0, 8, 42, 48, 53]),
    "volley_windup": (46, [0, 6, 12, 30, 36]), "volley_strike": (24, [0, 3, 6, 9, 12, 16]), "volley_recover": (34, [0, 6, 24, 29]),
    "last_gift_windup": (70, [0, 8, 16, 26, 58, 64]), "idle": (72, []),
    # lane A's CLOISTER MOVES (r17a 1da014eb, cloister_r17)
    "stoop_windup": (46, [0, 4, 9, 14, 30, 40]), "stoop_strike": (10, [0, 2, 8]), "stoop_recover": (56, [0, 6, 40, 46, 51]),
    "scythe_windup": (40, [0, 6, 12, 30, 36]), "scythe_strike": (14, [0, 2, 11]), "scythe_recover": (40, [0, 6, 30, 35]),
    "rain_windup": (40, [0, 6, 12, 30, 36]), "rain_strike": (40, [0, 3, 5, 7]), "rain_recover": (36, [0, 6, 26, 31]),
    # lane A's FALL MOVES (r17a 64e99716, fall_r17)
    "shards_windup": (48, [0, 8, 16, 38, 44]), "shards_strike": (54, []), "shards_recover": (40, [0, 6, 30, 35]),
    "lance_windup": (60, [0, 10, 20, 54]), "lance_strike": (14, [0, 3]), "lance_recover": (44, [0, 6, 34, 39]),
}


def _src_path(name: str) -> Path:
    for d in (RAW17, m.RAW, b.RAW):
        p = d / f"{name}.png"
        if p.exists():
            return p
    return b.RAW / f"{name}.png"


m.src_path = _src_path

# lead (B1 notes): no gold-ish colour in the base art. The BLAST drawings came back with tan-bronze wings: those go to the wing's wine.
BRONZE_TO_WINE = {(156, 106, 66): (90, 30, 46), (176, 141, 87): (78, 16, 48), (138, 68, 16): (78, 16, 48)}
_prepare = m.prepare


def _prepare17(name: str, pal: list, hint: tuple[int, int], smear_by: tuple[int, float] | None = None, out: str = "") -> Image.Image:
    im = _prepare(name, pal, hint, smear_by, out)
    if name.startswith(("blast", "tw_blast")):
        px = im.load()
        for y in range(im.height):
            for x in range(im.width):
                c = px[x, y]
                if c[3] and c[:3] in BRONZE_TO_WINE:
                    px[x, y] = BRONZE_TO_WINE[c[:3]] + (255,)
        im.save(m.READY / f"{out or name}.png")
    return im


m.prepare = _prepare17
m.ARC_OVER_HEAD.update({"tw_yankin", "lancedn0", "tw_lancedn"})  # session 3: the Lance edits lost the arc in the hair: over the head  # PixelLab drew one ring well in front of its face: the arc goes over the head instead


WARM = {(224, 138, 20), (255, 201, 52), (255, 240, 138), (242, 169, 59), (138, 68, 16), (156, 106, 66), (176, 141, 87)}  # halo / drip colours


def down_smear(im: Image.Image, n: int, skip: set | None = None) -> Image.Image:
    """A drawn smear for a blow that moves DOWN (the Grasp's slam): every top edge of the body is pulled up `n` px in the colour just under the
    edge, its upper half thinned with a checker dither (alpha stays 0 or 255). Only where the drawing is empty."""
    src = im.load()
    out = im.copy()
    dst = out.load()
    bb = im.getbbox()
    for x in range(bb[0], bb[2]):
        for y in range(bb[1], bb[3]):
            if not src[x, y][3] or (y - 1 >= 0 and src[x, y - 1][3]):
                continue
            if skip and (x, y) in skip or src[x, y][:3] in WARM:
                continue  # lead (B1 notes): never smear the halo arc (it made an orange bar over its head)
            col = src[x, y + 1] if y + 1 < im.height and src[x, y + 1][3] else src[x, y]
            if col[:3] in WARM:
                continue
            for j in range(1, n + 1):
                yy = y - j
                if yy < 0 or src[x, yy][3]:
                    break
                if j > n // 2 and (x + yy) % 2:
                    continue
                dst[x, yy] = col
    return out


def _arc_zone(name: str) -> set:
    """The halo arc's pixels on a prepared drawing and a 2 px margin round them (nothing is smeared out of them)."""
    arc = m.ARCS.get(name, set())
    return {(x + dx, y + dy) for (x, y) in arc for dx in range(-2, 3) for dy in range(-2, 3)}


def blade_arc(im: Image.Image, reach: int, height: int) -> Image.Image:
    """Lead (session 2): the Scythe's blade must read (it was a 1-2 px line). The wing-blade is thickened to 3 px along its front `reach`
    px (ivory core, bone edges, only where empty), and the same quarter-moon crescent as the Rake's is drawn above it: the path the wing
    swept down from over its back to the blade line (`height` px tall), so the cut reads from the body first."""
    out = rake_arc(im, reach, height, base_y=_tip_row(im))
    px = out.load()
    src = im.load()
    bb = im.getbbox()
    y0 = _tip_row(im)
    for x in range(bb[0], min(im.width, bb[0] + int(reach * 0.75))):
        col = [y for y in range(max(0, y0 - 3), min(im.height, y0 + 4)) if src[x, y][3]]
        if not col:
            continue
        yc = int(round(sum(col) / len(col)))
        for dy, c in ((-1, (184, 165, 138)), (0, (244, 238, 224)), (1, (184, 165, 138))):
            y = yc + dy
            if 0 <= y < im.height and (not src[x, y][3] or dy == 0):
                px[x, y] = c + (255,)
    return out


def _tip_row(im: Image.Image) -> int:
    """The row of the drawing's front-most (left-most) pixel: the blade's tip."""
    px = im.load()
    bb = im.getbbox()
    ys = [y for y in range(im.height) if px[bb[0], y][3]]
    return ys[len(ys) // 2]


def rake_arc(im: Image.Image, reach: int, height: int, base_y: int | None = None) -> Image.Image:
    """Lead (B1 notes): the Rake's contact read as the Snatch's sprawl. A drawn crescent (a quarter moon): the path the raking claws swept, from
    `height` px over the floor above the shoulder, curving down and forward to the claw tips on the floor (the raw drawings face -x), `reach` px
    long. Thick (6 px) at the floor end, thinning to 1 at the top; ivory at the front, bone behind, its top third a checker dither, with an ink
    edge on its outer rim so it reads over the body. Never above `height` over the floor (he must jump the blow: the hitbox is 30 px tall)."""
    out = im.copy()
    px = out.load()
    bb = im.getbbox()
    floor = bb[3] - 1 if base_y is None else base_y
    cx, cy = bb[0] + reach, floor  # the ellipse's centre: behind the claws, on the floor (or on the blade line)
    for y in range(max(0, floor - height - 1), floor + 1):
        for x in range(max(0, bb[0] - 1), min(im.width, cx + 1)):
            dx, dy = (cx - x) / float(reach), (cy - y) / float(height)
            r_out = dx * dx + dy * dy
            t = (cy - y) / float(height)  # 0 at the floor, 1 at the top
            thick = 0.13 * (1.0 - t) + 0.03  # in ellipse units: thick at the floor, thin at the top (pass 2: 0.30 was a white slab)
            inner = (1.0 - thick) ** 2
            if r_out > 1.0 or r_out < inner:
                continue
            if t > 0.66 and (x + y) % 2:
                continue
            edge = r_out > 0.93
            px[x, y] = ((11, 9, 18) if edge else ((244, 238, 224) if x < bb[0] + reach * 0.45 else (184, 165, 138))) + (255,)
    return out


CLAW_FX = ROOT / "assets" / "wip" / "fx" / "r17b_claw" / "melee" / "claw-swipe" / "claw-swipe.png"  # pixelfx melee/claw-swipe, crimson ramp
CRIMSON = [(78, 16, 48), (154, 29, 60), (224, 49, 74), (255, 122, 102), (248, 242, 224)]  # ferrum_1..4 + the warm white core


def claw_smear(im: Image.Image, k: int) -> Image.Image:
    """Build 1 critic (the Snatch scored 3: "the smear is horizontal speed lines, not mock-up 08's grasping hand"): frame `k` of pixelfx's
    claw-swipe (recoloured to the crimson danger ramp, white core; rendered by tools/pixelfx, picked in data/fx_picks.json) turned 90 degrees
    (a lossless quarter turn, so the three talon marks rake FORWARD, at him), snapped to the palette with hard alpha, and drawn over the
    front of the drawing at the height of its claws: a grasping hand of three crimson talons closing ahead of its own hand."""
    sheet = Image.open(CLAW_FX).convert("RGBA")
    fx = sheet.crop(((k % 5) * 128, (k // 5) * 96, (k % 5) * 128 + 128, (k // 5) * 96 + 96))
    fx = fx.crop(fx.getbbox()).transpose(Image.Transpose.ROTATE_270)  # raking down -> raking toward -x (the raw drawings face -x)
    fp = fx.load()
    for y in range(fx.height):
        for x in range(fx.width):
            r, g, bl, a = fp[x, y]
            if a < 230 or r < 150:  # the talons only: the soft glow round them (alpha 0-230) would snap to a solid slab
                fp[x, y] = (0, 0, 0, 0)
                continue
            fp[x, y] = min(CRIMSON, key=lambda q: (q[0] - r) ** 2 + (q[1] - g) ** 2 + (q[2] - bl) ** 2) + (255,)
    out = im.copy()
    px = im.load()
    bb = im.getbbox()
    front = [y for y in range(bb[1], bb[3]) if any(px[x, y][3] for x in range(bb[0], bb[0] + 6))]
    cy = (min(front) + max(front)) // 2
    out.alpha_composite(fx, (max(0, bb[0] - fx.width // 3), max(0, cy - fx.height // 2)))
    return out


def r17_hall() -> None:
    """Run 17: the Hall's four attacks to lane A's contract, with the new chains through their strikes."""
    # new keys: floor-aligned copies of two Run 16 keys (the chain generator needs both ends in the same canvas space); placed by the same rules
    m.KEYS.update({"flightb2s": "flight", "rakeflat2s": "front:80"})
    m.CHAINS.update({"tw_bite8": ("flightb2s", "skid3", 8), "tw_rakesw8": ("rakewub2", "rakeflat2s", 8),
                     "tw_gslam8": ("pilwu2", "graspdn0", 8)})

    # THE SNATCH: the flight no longer holds one drawing then pops up to a tall plant; it dives into the bite through 7 drawn in-betweens
    # session 3 (Build 1 critic): the grasping-hand smear (pixelfx claw-swipe, crimson) on the flight drawings
    m.DERIVE["sn_claw1"] = ("flightb2", claw_smear, 3)
    m.DERIVE["sn_claw2"] = ("fl_reach", claw_smear, 4)
    m.DERIVE["sn_claw3"] = ("fl_close1", claw_smear, 6)
    m.CLIPS["lunge_strike"] = {"starts": [0, 2, 8], "contact": [2, 8], "seq": [
        ("launch", 2),                                                                # LAUNCH smear
        ("sn_claw1", 1), ("sn_claw2", 1), ("sn_claw3", 1),                            # FLIGHT: the grasping talons close on him (crimson)
        ("tw_bite8_1", 1), ("fl_close2", 1), ("tw_flyb_1", 1),                        # its hands close
        ("tw_bite8_2", 1), ("tw_bite8_3", 1)]}                                        # BITE: it pitches down, the claws hit the floor
    rec = m.CLIPS["lunge_recover"]["seq"]
    m.CLIPS["lunge_recover"]["seq"] = [("tw_bite8_4", 1), ("tw_bite8_5", 1), ("tw_bite8_6", 1), ("tw_bite8_7", 1), ("skid3", 2)] + rec[4:]

    # THE RAKE: lane A's wind-up of 40 (starts 0, 5, 11, 30, 35; COCKED held 11-29), the sweep drawn through the new chain
    m.CLIPS["rake_windup"] = {"starts": [0, 5, 11, 30, 35], "hold": [11, 30], "seq": [
        ("tw_rakein2_1", 2), ("tw_rakein2_2", 1), ("tw_rakein2_3", 2),               # TURN side-on, the near hand plants
        ("tw_rakein2_4", 2), ("tw_rakein2_6", 2), ("tw_rakein2_7", 2),               # REACH BACK
        ("rakewub2", 5), ("tw_rakeh2_1", 5), ("tw_rakeh2_2", 5), ("tw_rakeh2_3", 4), # COCKED, held: tall at the shoulder, the arm flat behind
        ("tw_rakesw8_3", 3), ("tw_rakesw8_4", 2),                                    # the shoulder dips, the planted hand grips
        ("rk8_a", 3), ("rk8_b", 2)]}                                                  # the arm starts forward, 2 px smear
    m.SMEAR_OF["rk8_a"] = ("tw_rakesw8_5", 2, 1.0)
    m.SMEAR_OF["rk8_b"] = ("tw_rakesw8_6", 3, 1.0)
    m.CLIPS["rake_strike"] = {"starts": [0, 2, 6], "contact": [0, 6], "seq": [
        ("rk8_smear", 2),                                                             # the dive, smeared
        ("rk_c1", 2), ("rk_c2", 2),                                                   # CONTACT: flat on the floor, the claw smear along it
        ("rk_f1", 1), ("tw_rakeover3_2", 1)]}                                         # follow-through
    m.SMEAR_OF["rk8_smear"] = ("tw_rakesw8_7", 6, 0.6)
    # lead (B1 notes): a drawn crescent on the contact drawings, so the blow reads as a rake (a sweep), not a second Snatch
    m.DERIVE["rk8_c1"] = ("rk_c1", rake_arc, 72, 25)
    m.DERIVE["rk8_c2"] = ("rk_c2", rake_arc, 52, 18)
    m.CLIPS["rake_strike"]["seq"] = [("rk8_smear", 2), ("rk8_c1", 2), ("rk8_c2", 2), ("rk_f1", 1), ("tw_rakeover3_2", 1)]

    # THE GRASP: the slam drawn through the new chain, with a downward smear (it was one in-between, then the kneel)
    seq = m.CLIPS["grasp_windup"]["seq"]
    m.CLIPS["grasp_windup"]["seq"] = seq[:-2] + [("tw_gslam8_2", 2), ("tw_gslam8_3", 2)]  # the arms start down
    m.CLIPS["grasp_strike"] = {"starts": [0, 2], "seq": [("gs8_smear", 2), ("tw_gslam8_7", 2), ("graspdn0", 2)]}
    m.DERIVE["gs8_smear"] = ("tw_gslam8_6", lambda im, k: down_smear(im, k, _arc_zone("tw_gslam8_6")), 5)  # pass 2: the hop drawing (in-between 5) sat at the cell top; 8 px was a white slab
    volley_r17()
    last_snatch_r17()
    rake_getup_r17()
    cutscenes_r17()
    cloister_r17()
    fall_r17()


def fall_r17() -> None:
    """The Fall, pass 1 (before lane A's list): the Shard Ring's strike flickered every 1-2 ticks between two differently drawn bodies (the
    curl and the Clutch's miss) for 54 ticks. Now six jerks on ONE body: a chain from the curl back to itself (an empty hand whips out, the
    wings flinch, it snaps back), 9 ticks each, a shard on each."""
    m.CHAINS.update({"tw_jerk8": ("gather1", "gather1", 8)})
    jerk = [("tw_jerk8_2", 2), ("tw_jerk8_4", 2), ("tw_jerk8_5", 1), ("tw_jerk8_6", 2), ("tw_jerk8_7", 2)]
    m.CLIPS["shards_strike"] = {"seq": jerk * 6}
    wu = m.CLIPS["shards_windup"]["seq"]
    m.CLIPS["shards_windup"]["seq"] = wu[:-1] + [("tw_jerk8_1", 4)]                                 # the first flinch
    hands_empty_r17()
    hurt_r17()
    fall_moves_r17()
    session3_r17()


def session3_r17() -> None:
    """Session 3 (the lead's list after the Build 1 critic).
    One wing shape: the Rake's COCKED key in the idle's wing-cape and rags (call 39, a reference edit of rakewub2 with the rest key), reached
    from the idle through a new chain (call 42: the cape opens into the wing as it drops), held (43), swept (44).
    The Shard Ring: a bigger flinch (the curl jerks half open through the burst chain's first in-betweens: an arm and a wing fling out) and
    a recovery that sags from the spread into the hover through a new chain (call 45; it dropped to a hunch in one drawing at tick 30).
    The falling idle: an upright key (call 46) and its loop (call 47)."""
    m.KEYS.update({"rakewubw0": "floor"})
    m.CHAINS.update({"tw_rakeinw": ("rest", "rakewubw0", 8), "tw_rakehw": ("rakewubw0", "rakewubw0", 4), "tw_rakesww": ("rakewubw0", "rakeflat2s", 8)})
    m.CLIPS["rake_windup"] = {"starts": [0, 5, 11, 30, 35], "hold": [11, 30], "seq": [
        ("tw_rakeinw_1", 2), ("tw_rakeinw_2", 1), ("tw_rakeinw_3", 2),                               # TURN side-on, dropping
        ("tw_rakeinw_4", 2), ("tw_rakeinw_5", 2), ("tw_rakeinw_6", 1), ("tw_rakeinw_7", 1),         # the hand plants, the cape opens into the wing
        ("rakewubw0", 5), ("tw_rakehw_1", 5), ("tw_rakehw_2", 5), ("tw_rakehw_3", 4),               # COCKED, held
        ("tw_rakesww_3", 3), ("tw_rakesww_4", 2),                                                     # the shoulder dips
        ("rkw_a", 3), ("rkw_b", 2)]}                                                                  # the arm starts forward, smeared
    m.SMEAR_OF["rkw_a"] = ("tw_rakesww_5", 2, 1.0)
    m.SMEAR_OF["rkw_b"] = ("tw_rakesww_6", 3, 1.0)
    m.SMEAR_OF["rkw_smear"] = ("tw_rakesww_7", 6, 0.6)
    m.CLIPS["rake_strike"]["seq"] = [("rkw_smear", 2)] + m.CLIPS["rake_strike"]["seq"][1:]
    m.CHAINS.update({"tw_sag8": ("spread1", "rest", 8)})
    # session 4 (the lead's walkthrough pre8: it glided across the nave on a stalk whose 8 drawings barely differ: it read as SLIDING):
    # a new stalk loop (call 51: the arms pull through the air like a crawl, the legs kick, the cape lifts) with a 3 px bob, so the body
    # visibly works as it moves
    import math
    m.CHAINS.update({"tw_stalkw": ("rest", "rest", 8)})
    for i in range(1, 8):
        m.BOB[f"tw_stalkw_{i}"] = -int(round(1.5 * (1 - math.cos(2 * math.pi * i / 8))))
    # pre8 strip_09 (C3): drag_pull held near-identical drawings while it hauls his line: a hand-over-hand haul chain (call 52), same 25 ticks
    m.CHAINS.update({"tw_haul": ("dragpull2", "dragpull2", 8)})
    m.CLIPS["drag_pull"] = {"seq": [("tw_dragin_1", 3), ("tw_dragin_2", 3), ("tw_dragin_3", 3)] + [(n, 2) for n in (
        "dragpull2", "tw_haul_2", "tw_haul_3", "tw_haul_4", "tw_haul_5", "tw_haul_6", "tw_haul_7", "dragpull2")]}
    m.CLIPS["stalk"] = {"loop": True, "seq": [("tw_idle_16", 6)] + [(f"tw_stalkw_{i}", 6) for i in range(1, 8)]}
    # session 4 (the lead: the Stoop's plunge in-betweens read as near-handstands, its hands planted while upside down): a DIVE key (call 49:
    # head first along a diagonal, arms reaching ahead, the cape swept back, nothing touching the floor yet) and its chain into the kneel (50)
    m.KEYS.update({"stoopdv0": "floor"})
    m.HALO_AT["stoopdv0"] = (107, 112)  # pass 2: the ring under its hands (listed by colour; 78 was the hands)
    m.CHAINS.update({"tw_stoopdv": ("stoopdv0", "graspdn0", 4)})
    m.CLIPS["stoop_strike"] = {"starts": [0, 2, 8], "contact": [2, 8], "seq": [
        ("dhangb2", 2), ("stoopdv0", 2), ("sd_smear", 2),                                        # the plunge, head first, smeared
        ("tw_stoopdv_1", 2), ("tw_stoopdv_3", 2)]}                                               # the hands hit, it folds onto them (pass 2: in-between 2 turned round: out)
    m.DERIVE["sd_smear"] = ("stoopdv0", m.smear, 5, 1.0)  # pass 2: smeared after the halo fix (smearing first dragged the ring into a gold streak)
    rec = m.CLIPS["stoop_recover"]["seq"]
    m.CLIPS["stoop_recover"]["seq"] = [("graspdn0", 3)] + rec[1:]
    jerk = [("tw_jerk8_2", 2), ("tw_burst8_3", 1), ("tw_burst8_4", 2), ("tw_burst8_3", 2), ("tw_jerk8_7", 2)]  # peaks half open (pass 2)
    m.CLIPS["shards_strike"] = {"seq": jerk * 6}
    m.CLIPS["shards_recover"] = {"starts": [0, 6, 30, 35], "hold": [6, 30], "seq": [
        ("tw_burst8_2", 2), ("tw_burst8_4", 2), ("tw_burst8_5", 2),                                  # it bursts out of the curl
        ("tw_burst8_6", 3), ("tw_burst8_7", 3), ("spread1", 6), ("tw_spreadh_1", 6), ("tw_spreadh_2", 6),  # OPEN, held
        ("tw_sag8_2", 2), ("tw_sag8_3", 3),                                                           # it sags
        ("tw_sag8_5", 2), ("tw_sag8_7", 2), ("tw_idle_16", 1)]}                                      # into the hover
    if (RAW17 / "tw_fallu_1.png").exists():
        m.KEYS.update({"fallku0": "rest"})
        m.HALO_AT["fallku0"] = (30, 33)  # the ring beside its face (found by listing the gold pixels): it becomes the one plain arc
        m.CHAINS.update({"tw_fallu": ("fallku0", "fallku0", 8)})
        m.CLIPS["fall_idle"] = {"loop": True, "seq": [("fallku0", 4)] + [(f"tw_fallu_{i}", 4) for i in range(1, 8)]}


def fall_moves_r17() -> None:
    """Lane A's FALL MOVES (fall_r17): the Shard Ring's recovery bursts out of the curl through a new chain (call 34; it popped curl ->
    spread), the Sky Lance's recovery stays in its pointing pose for the punish and tips forward into the hover through a new chain (call
    36; it popped from upright to the bent rec0)."""
    m.CHAINS.update({"tw_burst8": ("gather1", "spread1", 8), "tw_lanceout": ("lance0", "rest", 8)})
    # the Fall's opening (lead: 4 s of steering, it falls beside him): `fall_idle`, a loop of the falling key (call 37: hair and cape blown
    # up) and its 7 in-betweens (call 38). New clip name: lane C / A play it in the opening
    m.KEYS.update({"fallk0": "rest"})
    m.CHAINS.update({"tw_fallk": ("fallk0", "fallk0", 8)})
    m.CLIPS["fall_idle"] = {"loop": True, "seq": [("fallk0", 4)] + [(f"tw_fallk_{i}", 4) for i in range(1, 8)]}
    m.CLIPS["shards_recover"] = {"starts": [0, 6, 30, 35], "hold": [6, 30], "seq": [
        ("tw_burst8_2", 2), ("tw_burst8_4", 2), ("tw_burst8_5", 2),                                  # it bursts out of the curl
        ("tw_burst8_6", 3), ("tw_burst8_7", 3), ("spread1", 6), ("tw_spreadh_1", 6), ("tw_spreadh_2", 6),  # OPEN, held: spread and slack
        ("tw_shedsag_1", 3), ("tw_shedsag_3", 2),                                                     # it sags
        ("tw_wingfold_2", 3), ("tw_idle_16", 2)]}
    m.CLIPS["lance_recover"] = {"starts": [0, 6, 34, 39], "hold": [6, 34], "seq": [
        ("ld_h2", 3), ("tw_lanceout_1", 3),                                                           # the arm still out
        ("ld_h1", 5), ("lancedn", 5), ("ld_h2", 5), ("ld_h1", 5), ("lancedn", 4), ("tw_lanceout_1", 4),  # OPEN, held: upright, pointing
        ("tw_lanceout_2", 2), ("tw_lanceout_3", 3),                                                   # the arm lowers
        ("tw_lanceout_5", 2), ("tw_lanceout_7", 2), ("tw_idle_16", 1)]}                              # it tips into the hover


def hurt_r17() -> None:
    """The hit reaction (played on every blow he lands): Run 16's was four near-identical drawings. Now a flinch key (call 32: head and
    shoulders snapped back, the arm jerked in, rags flaring; an edit of the rest key, so it sits where the rest does) and its chain."""
    m.KEYS.update({"hurtk0": "rest"})
    m.HALO_AT["hurtk0"] = (48, 26)  # the ring the edit drew over its thrown-back head (found by looking): it becomes the plain arc
    m.CHAINS.update({"tw_hurt4": ("rest", "hurtk0", 4)})
    m.CLIPS["hurt"] = {"seq": [("tw_hurt4_1", 2), ("tw_hurt4_2", 2), ("hurtk0", 3), ("tw_hurt4_2", 2), ("tw_hurt4_1", 1)]}


def _same_place(raw: str, like: str, hint: tuple[int, int] | None = None):
    """A DERIVE function: the PixelLab drawing `raw` (an edit of the source key on the same canvas), prepared like any other, put where the
    source key is (DERIVE gives it the source's offset)."""
    def f(_im: Image.Image) -> Image.Image:
        pal = b.palette()
        return m.prepare(raw, pal, hint or m.HALO_AT.get(like) or m.auto_hint(like, pal))  # the ring sits where the source key's did (an edit of it)
    return f


def hands_empty_r17() -> None:
    """The Fall: its hands are ALWAYS empty. Run 16 drew the Hurl's beckoning arm and the Sky Lance's snapping arm by hand as straight 2 px
    lines that read as a held stick and a held spear. Both are PixelLab edits of their keys now (calls 29-30): a long bony arm ending in an
    open, empty, clawed hand; the Lance's snap is a chain from the pointing-up key to it (call 31)."""
    m.DERIVE["beckn"] = ("wu2", _same_place("beckn0", "wu2"))
    for k in (1, 2, 3):
        m.DERIVE[f"beckn_h{k}"] = ("beckn", m.r15_hold, k)
    seq = m.CLIPS["hurl_windup"]["seq"]
    swap = {"beck": "beckn", "beck_h1": "beckn_h1", "beck_h2": "beckn_h2", "beck_h3": "beckn_h3"}
    m.CLIPS["hurl_windup"]["seq"] = [(swap.get(n, n), t) for n, t in seq]
    m.DERIVE["lancedn"] = ("lance0", _same_place("lancedn0", "lance0", (71, 20)))
    for i in (1, 2, 3):
        m.DERIVE[f"ld_{i}"] = ("lance0", _same_place(f"tw_lancedn_{i}", "lance0", (72, 31 - 4 * i)))
    m.DERIVE["ld_h1"] = ("lancedn", m.r15_hold, 1)
    m.DERIVE["ld_h2"] = ("lancedn", m.r15_hold, 2)
    m.DERIVE["ld_smear"] = ("ld_2", m.smear, 4, 1.0)
    wu = m.CLIPS["lance_windup"]["seq"]
    m.CLIPS["lance_windup"]["seq"] = wu[:-1] + [("ld_1", 6)]                                       # the finger drops an inch
    m.CLIPS["lance_strike"] = {"starts": [0, 3], "seq": [("ld_smear", 3), ("ld_3", 3), ("lancedn", 4), ("ld_h1", 4)]}  # SNAP, then pointing
    rec = m.CLIPS["lance_recover"]["seq"]
    m.CLIPS["lance_recover"]["seq"] = [("ld_h2", 3)] + rec[1:]


def cloister_r17() -> None:
    """The Cloister (pass 1, before lane A's list): the three strikes that popped in Run 16, redrawn through new 8-frame chains.
    The Stoop's plunge into the deck; the Scythe's cut (Run 16's blade was a pasted flat bar); the Shedding Rain's beat (it flickered between
    two differently drawn bodies every 3 ticks: now a wing quiver on one body, then one hard downbeat)."""
    m.CHAINS.update({"tw_stoophit8": ("dhangb2", "graspdn0", 8), "tw_scycut8": ("scythe2", "scycut2", 8), "tw_scyout8": ("scycut2", "fanrec2", 8),
                     "tw_rainbeat8": ("rain2", "fanrec2", 8)})
    m.CLIPS["stoop_strike"] = {"starts": [0, 2, 8], "contact": [2, 8], "seq": [
        ("dhangb2", 2), ("tw_stoophit8_2", 2), ("tw_stoophit8_3", 2), ("tw_stoophit8_4", 2),     # the plunge: hands first into the deck
        ("tw_stoophit8_5", 1), ("tw_stoophit8_6", 1)]}                                            # the body folds down over them
    rec = m.CLIPS["stoop_recover"]["seq"]
    m.CLIPS["stoop_recover"]["seq"] = [("tw_stoophit8_7", 3)] + rec[1:]
    wu = m.CLIPS["scythe_windup"]["seq"]
    m.CLIPS["scythe_windup"]["seq"] = wu[:-1] + [("tw_scycut8_2", 4)]                              # it starts forward
    m.CLIPS["scythe_strike"] = {"starts": [0, 2, 11], "contact": [2, 11], "seq": [
        ("tw_scycut8_3", 2), ("sc8_smear", 2),                                                     # the wing sweeps forward, smeared
        ("sc8_b5", 2), ("sc8_b6", 2), ("sc8_b7", 3),                                               # CUT: the wing straight out in front, the blade
        ("tw_scyout8_2", 3)]}                                                                      # follow-through
    m.SMEAR_OF["sc8_smear"] = ("tw_scycut8_4", 5, 1.0)
    # lead (session 2): the blade must read: thickened to 3 px, a crescent above it (long, shorter, a trace)
    m.DERIVE["sc8_b5"] = ("tw_scycut8_5", blade_arc, 64, 30)
    m.DERIVE["sc8_b6"] = ("tw_scycut8_6", blade_arc, 56, 22)
    m.DERIVE["sc8_b7"] = ("tw_scycut8_7", blade_arc, 40, 12)
    rec = m.CLIPS["scythe_recover"]["seq"]
    m.CLIPS["scythe_recover"]["seq"] = [("tw_scyout8_4", 2), ("tw_scyout8_5", 2), ("tw_scyout8_6", 2)] + rec[2:]  # session 3: through 5 (pop check)
    beat = [("tw_rainbeat8_1", 3), ("tw_rainbeat8_2", 2), ("tw_rainbeat8_3", 2), ("tw_rainbeat8_2", 1)]   # the raised wings quiver (8 ticks)
    m.CLIPS["rain_strike"] = {"starts": [0, 3, 5, 7], "seq": beat * 4 + [
        ("tw_rainbeat8_3", 1), ("tw_rainbeat8_4", 1), ("tw_rainbeat8_5", 2), ("tw_rainbeat8_6", 2), ("tw_rainbeat8_7", 2)]}  # one hard downbeat (session 3: through in-between 3, pop check)


def rake_getup_r17() -> None:
    """Lead (B1 notes): rake_recover popped from the small curled body to a much bigger standing one. Its first 12 ticks are now a new 8-frame
    get-up chain from the flat contact to the OPEN crouch (it pushes up, gathers its knees, rises), so the body unfolds."""
    m.CHAINS.update({"tw_rakeup8": ("rakeflat2s", "rakeopen2", 8)})
    rec = m.CLIPS["rake_recover"]["seq"]
    m.CLIPS["rake_recover"]["seq"] = [("tw_rakeup8_1", 2), ("tw_rakeup8_2", 2), ("tw_rakeup8_3", 2),
                                      ("tw_rakeup8_4", 2), ("tw_rakeup8_5", 2), ("tw_rakeup8_6", 1), ("tw_rakeup8_7", 1)] + rec[5:]


def cutscenes_r17() -> None:
    """Cutscene frames (brief: Desire animated through every cutscene, never sliding).
    C2 Hall to Cloister: `blown_back` (the loop it plays while it flies at the wall) was four near-identical drawings; now it is the BLAST
    key (folded back round the impact) and its chain to the stretched-out flight, played forward and back so the body keeps being battered.
    C3 Cloister to Fall (the brief: the hook to its chest, the drag): two new clips for lane C's beat, `hooked_in` (kneeling, spent, then
    yanked forward by the chest) and `hooked_drag` (loop: dragged on its knees, chest first, shuddering)."""
    m.KEYS.update({"blast1": "floor", "yank3": "floor"})
    m.CHAINS.update({"tw_blast": ("blast1", "blown2", 4), "tw_yankin": ("stag0", "yank3", 8), "tw_yankh": ("yank3", "yank3", 4)})
    m.CLIPS["blown_back"] = {"loop": True, "seq": [("blast1", 2), ("tw_blast_1", 2), ("tw_blast_2", 2), ("tw_blast_3", 2),
                                                    ("tw_blast_2", 2), ("tw_blast_1", 2)]}
    m.CLIPS["hooked_in"] = {"seq": [("tw_yankin_1", 3), ("tw_yankin_2", 3), ("tw_yankin_3", 3),       # spent, kneeling: the hook bites
                                    ("tw_yankin_4", 2), ("tw_yankin_5", 2),                             # the chest lurches forward
                                    ("tw_yankin_6", 2), ("tw_yankin_7", 2), ("yank3", 3)]}               # head back, arms flung behind
    m.CLIPS["hooked_drag"] = {"loop": True, "seq": [("yank3", 4), ("tw_yankh_1", 4), ("tw_yankh_2", 4), ("tw_yankh_3", 4)]}


def last_snatch_r17() -> None:
    """The Last Snatch (the Hall's phase end): the Snatch's wind-up, bigger. Its COIL is held 32 ticks with the wings raised wide and shaking
    (contract: "wings spread wide this time and shaking"; Run 16 held the plain coil), from a new key (edit of coil1) and three chains."""
    m.KEYS.update({"coilwide0": "floor"})
    m.CHAINS.update({"tw_wideup": ("coil1", "coilwide0", 4), "tw_wideh": ("coilwide0", "coilwide0", 8), "tw_widego": ("coilwide0", "flightb2s", 8)})
    m.CLIPS["last_gift_windup"] = {"starts": [0, 8, 16, 26, 58, 64], "hold": [26, 58], "seq": [
        ("tw_sink_1", 4), ("tw_sink_2", 4),                                                           # BRAKE
        ("tw_sink_3", 3), ("tw_sink_4", 3), ("tw_sink_6", 2),                                        # SINK
        ("coil2", 3), ("tw_coil_1", 2), ("tw_coil_2", 2), ("tw_coil_3", 1), ("coil1", 2),           # DRAW
        ("tw_wideup_1", 2), ("tw_wideup_2", 2), ("tw_wideup_3", 2), ("coilwide0", 3),               # COIL: the wings open wide
        ("tw_wideh_1", 3), ("tw_wideh_2", 3), ("tw_wideh_3", 3), ("tw_wideh_4", 3),                 # held: the wings shake
        ("tw_wideh_5", 3), ("tw_wideh_6", 3), ("tw_wideh_7", 3), ("coilwide0", 2),
        ("tw_widego_1", 3), ("tw_widego_2", 3),                                                       # TIP: the wings fold back
        ("tw_widego_3", 3), ("tw_widego_5", 3)]}                                                      # RELEASE: low along the floor (pass 2: in-between 4 stood up)


def volley_r17() -> None:
    """The Volley's strike: three beats drawn through the new BEAT chain (Run 16 flickered between two different bodies every tick)."""
    if not (RAW17 / "tw_beat8_1.png").exists():
        return
    m.CHAINS.update({"tw_beat8": ("fanwu2", "fanrel3", 8)})
    # session 2 (lead: the body swelled 2-3 px on each beat: the BEAT chain grows toward fanrel3, a larger drawing): the three snaps are a new
    # chain from the DRAWN key back to itself (tw_snap8: same body, same size), the wings swinging down and back up; only the last drop
    # leans into the larger hunch, once
    m.CHAINS.update({"tw_snap8": ("fanwu2", "fanwu2", 8)})
    m.CLIPS["volley_strike"] = {"starts": [0, 3, 6, 9, 12, 16], "seq": [
        ("tw_snap8_2", 1), ("tw_snap8_3", 1), ("vs8_smear", 1),                       # the wings snap down (feather 1)
        ("tw_snap8_5", 1), ("tw_snap8_6", 1), ("tw_snap8_7", 1),                      # back up
        ("tw_snap8_2", 1), ("tw_snap8_3", 1), ("vs8_smear", 1),                       # snap (feather 2)
        ("tw_snap8_5", 1), ("tw_snap8_6", 1), ("tw_snap8_7", 1),
        ("tw_snap8_2", 1), ("tw_snap8_3", 1), ("vs8_smear", 2),                       # the last, hardest snap (feather 3)
        ("tw_beat8_5", 3), ("tw_beat8_6", 2), ("tw_beat8_7", 3)]}                     # it leans into the low hunch, wings open
    m.SMEAR_OF["vs8_smear"] = ("tw_snap8_4", 4, 1.0)
    m.SMEAR_OF["vb8_smear"] = ("tw_beat8_7", 4, 1.0)


def check_hall() -> list[str]:
    hall = dict(HALL)
    doc = json.loads((ROOT / "data" / "bosses" / "desire_moves.json").read_text(encoding="utf-8"))
    for mv in doc.get("moves", []):
        if mv.get("id") in ("lunge", "rake", "grasp", "volley", "last_gift") and "hall_r17" in doc:
            for part in (mv.get("frames") or {}).values():
                if part.get("clip") and part.get("starts"):
                    hall[part["clip"]] = (int(part["ticks"]), list(part["starts"]))
    bad = []
    for clip, (ticks, starts) in hall.items():
        spec = m.CLIPS.get(clip)
        if spec is None:
            bad.append(f"{clip}: not drawn")
            continue
        t2 = [n for n, t in spec["seq"] for _k in range(t)]
        if len(t2) != ticks:
            bad.append(f"{clip}: {len(t2)} ticks here, the contract says {ticks}")
        for st in starts:
            if 0 < st < len(t2) and t2[st] == t2[st - 1]:
                bad.append(f"{clip}: no new drawing on start tick {st}")
        run, best = 1, 1
        for i in range(1, len(t2)):
            run = run + 1 if t2[i] == t2[i - 1] else 1
            best = max(best, run)
        if best > 12:
            bad.append(f"{clip}: a drawing held {best} ticks")
    return bad


def tone_wings() -> int:
    """Lead (session 2): one wing design. Every drawing on the sheet gets tools/r17b/wing_tone.py: the near-black membrane fills go to the
    cape's wine, so the attack poses' wings and the idle's wing-cape are one crimson wing (the shapes still differ: see ITERATIONS_b)."""
    sys.path.insert(0, str(ROOT / "tools" / "r17b"))
    from wing_tone import wine_wings
    meta = json.loads((b.OUT / "desire.json").read_text())
    sheet = Image.open(b.OUT / "desire.png").convert("RGBA")
    total = 0
    for fr in meta["frames"]:
        f = fr["frame"]
        box = (f["x"], f["y"], f["x"] + f["w"], f["y"] + f["h"])
        cell, n = wine_wings(sheet.crop(box))
        if n:
            sheet.paste(cell, box[:2])
            total += n
    sheet.save(b.OUT / "desire.png")
    return total


def main() -> int:
    pal = b.palette()
    m.lunge()
    m.last_gift()
    m.idle()
    m.rake()
    m.small_clips()
    m.stalk_hop()
    m.grasp_volley()
    m.feast_and_c2()
    m.c3_poses()
    m.cloister()
    m.fall()
    m.cutscene_c1_c4()
    r17_hall()
    bad = check_hall()
    old = [x for x in m.check_contract() if x.split(":")[0] not in HALL]
    if bad or old:
        print("CONTRACT MISMATCH:")
        for line in bad + old:
            print("  ", line)
        if bad and "--force" not in sys.argv:
            return 2
    off, ims = m.offsets(pal)
    extra_names: dict[str, str] = {}
    for name in ims:
        dn = f"r16_{name}"
        extra_names[name] = dn
        b.EXTRA.append((dn, str(m.READY / f"{name}.png"), off[name]))
    r15_turn, r15_turn_away = b.ANIMS["turn"], b.ANIMS["turn_away"]
    for clip, spec in m.CLIPS.items():
        seq = [((s[1:] if s.startswith("@") else m.R15_OF[s] if s in m.R15_OF else extra_names[s]), t) for s, t in spec["seq"]]
        b.ANIMS[clip] = (seq, bool(spec.get("loop", False)))
    if "intro_turn" not in m.CLIPS:
        b.ANIMS["intro_turn"] = r15_turn
        b.ANIMS["intro_back_idle"] = r15_turn_away
    b.OLD_ALIASES.pop("hurt", None)
    # GG, 12 Nov ("a lot of the animations don't work while in the sky"): once it breaks apart (transition 2: the Cloister and the whole Fall)
    # the game turns every `idle` and `drift` into `calamity_idle` (desire_finale.gd _play_loop), and that was Run 15's alias of a Run 14
    # name: ONE drawing (the rest key) held 32 ticks, looped. Between every move in the sky it froze. Now it is the breathing idle loop
    # (16 drawings). `tumble` (the fallback of the blown-out flight and the tumbles) was the same: one reel drawing; now spent_tumble's loop.
    for alias, real in (("calamity_idle", "idle"), ("tumble", "spent_tumble")):
        if real in b.ANIMS:
            b.OLD_ALIASES.pop(alias, None)
            b.ANIMS[alias] = (b.ANIMS[real][0], True)
    b.PROOF = ROOT / "proofs" / "r16b" / "build"
    rc = b.main()
    meta_path = b.OUT / "desire.json"
    meta = json.loads(meta_path.read_text())
    r17_clips = set(HALL) | {"volley_strike"}
    for clip, spec in m.CLIPS.items():
        a = meta["animations"][clip]
        src = "R17 B (tools/r17b/desire_r17.py)" if clip in r17_clips else "R16 B (tools/r16b/desire_r16.py)"
        a["source"] = src + ": drawn to data/bosses/desire_moves.json"
        a["r16"] = {k: spec[k] for k in ("starts", "hold", "contact") if k in spec}
    meta_path.write_text(json.dumps(meta, indent=1))
    print("arc pixels made plain:", m.plain_arcs(off, extra_names))
    print("wing pixels toned to the cape's wine:", tone_wings())
    print("drawings:", len(ims), "hall clips:", {c: sum(t for _s, t in m.CLIPS[c]["seq"]) for c in HALL})
    return rc


if __name__ == "__main__":
    raise SystemExit(main())
