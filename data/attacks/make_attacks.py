#!/usr/bin/env python3
"""Writes the AttackData .tres files in this folder (one source of numbers, edit here, re-run).
    python data/attacks/make_attacks.py
Frame data, hit rects (local to the feet, facing right) and effect ids live in MOVES below. Every field
name is an AttackData export (game/combat/attack_data.gd) and tools/motion_check.py reads the same files.
"""
from __future__ import annotations

import math
from pathlib import Path

HERE = Path(__file__).resolve().parent


def sn(v: str) -> str:
    return f'&"{v}"'


NAMES = ("id", "type", "input_kind", "situation", "next_id", "move_mode", "sprite_anim", "fallback_anim", "swing_kind",
         "tip_socket", "grip_mode", "fx_id", "fx_socket", "impact_fx_id", "spark_fx_id", "projectile_id", "parry_fx_id", "parry_sfx", "parry_catch_id",
         "projectile_socket", "sfx", "sfx_hit", "fizzle_id", "hold_quick_id", "hold_full_id", "impact_tier", "hit_recipe", "arc_fx", "finisher_fx")


def fmt(key: str, v) -> str:
    if isinstance(v, bool):
        return "true" if v else "false"
    if key in ("knockback_px_s", "fx_offset"):
        return f"Vector2({v[0]}, {v[1]})"
    if key in ("hit_rects", "legacy_hit_rects"):
        return "Array[Rect2]([" + ", ".join("Rect2(" + ", ".join(str(x) for x in r) + ")" for r in v) + "])"
    if key == "events":
        return "Array[Dictionary]([" + ", ".join(
            "{\n\"db\": %s,\n\"frame\": %d,\n\"sound\": &\"%s\"\n}" % (float(e.get("db", 0.0)), e["frame"], e["sound"]) for e in v) + "])"
    if key in ("drawing_map", "fx_hit_f", "fx_event_frames"):
        return "PackedInt32Array(" + ", ".join(str(x) for x in v) + ")"
    if key in ("fx_event_ids", "fx_event_sockets"):
        return "PackedStringArray(" + ", ".join(f'"{x}"' for x in v) + ")"
    if key == "fx_event_angles":
        return "PackedFloat32Array(" + ", ".join(str(float(x)) for x in v) + ")"
    if key in NAMES:
        return sn(v)
    if isinstance(v, str):
        return '"' + v.replace('"', '\\"') + '"'
    return str(v)


ORDER = ["id", "source", "type", "input_kind", "situation", "next_id", "chain_entry", "startup_f", "active_f", "recovery_f", "cancel_from_f",
         "dash_cancel_from_f", "damage", "hitstop_tier", "impact_tier", "knockback_px_s", "hit_rects", "pogo", "parryable", "crit", "push_px", "radial",
         "move_mode", "move_speed_px_s", "move_from_f", "move_to_f", "move_blend_f", "hop_px_s", "air_gravity_mult", "sprite_anim", "fallback_anim", "drawing_map",
         "swing_kind", "swing_dir", "tip_socket", "grip_mode", "fx_id", "fx_socket", "fx_angle_deg", "fx_offset", "fx_offset_note", "fx_spawn_f", "fx_lead_f",
         "fx_windup_f", "fx_hit_f", "fx_freeze_f", "fx_recovery_f", "fx_event_ids", "fx_event_sockets", "fx_event_frames",
         "fx_event_angles", "impact_fx_id", "spark_fx_id", "release_f", "projectile_id", "projectile_socket", "projectile_speed_px_f",
         "projectile_gravity", "projectile_angle_deg", "projectile_pierce", "projectile_half", "projectile_life_f", "beam_len_px", "close_range_px",
         "close_mult", "recoil_px_s", "blink_px", "blink_f", "invuln_from_f", "invuln_to_f", "mana_cost", "fizzle_id", "hold_f", "hold_min_f", "hold_quick_id", "hold_full_id", "sfx",
         "sfx_f", "sfx_hit", "hit_recipe", "parry_riposte_f", "riposte_mult", "parry_fx_id", "parry_sfx", "parry_hitstop_f", "parry_perfect_f", "guard_up_f", "parry_catch_id", "combo_grace_f",
         "repeat", "repeat_from_f", "events", "arc_fx", "arc_f", "finisher_fx", "legacy_hit_rects"]

import json

CATALOG = json.loads((HERE.parent / "fx_catalog.json").read_text(encoding="utf-8"))


def act(fx_id: str) -> dict:
    """The pixelfx act timing of a catalog effect as 60 Hz frames (the same numbers tools/fx_import.gd writes)."""
    a = CATALOG[fx_id].get("act") or {}
    r = lambda s: int(float(s) * 60 + 0.5)  # noqa: E731  (roundf, like fx_import.gd)
    out = {}
    if "windup" in a:
        out["fx_windup_f"] = r(a["windup"])
    if a.get("hits"):
        out["fx_hit_f"] = [r(h) for h in a["hits"]]
    if "freeze" in a:
        out["fx_freeze_f"] = r(a["freeze"])
    if "recovery" in a:
        out["fx_recovery_f"] = r(a["recovery"])
    return out


ACT = act("ferrum_slash_arc")

# Why an effect sits off its socket (AttackData.fx_offset_note; tools/motion_check.py accepts <= 16 px with a reason).
ARC_NOTE = ("the slash arc sheet is a half circle centred on its pivot: pushed forward so the crescent lies in front of the "
            "hero and not through his back (measured with tools/motion_check.py)")
PIVOT_NOTE = ("the sheet pivot is the actor's feet but the art is drawn above it: the offset puts the cut at chest height "
              "(the real fix is a re-pivoted sheet)")
POGO_NOTE = "the down arc is centred on the pivot: pushed under the feet so it does not cut through the legs"


def fit(move: str, startup: int) -> dict:
    """Day 01: the per-move arc fitted to this move's blade path (tools/pixelfx/calamity-recipes.json ferrum_arc_<move>): centred on
    the chest socket with no offset, the 0 deg row only, spawned 2 ticks (one sheet frame at 30 fps) before the strike drawing so sheet
    frame 1 lands on it (docs/day01/research_pixelfx.md 4)."""
    return dict(fx_id=f"ferrum_arc_{move}", fx_socket="chest", fx_angle_deg=0.0, fx_spawn_f=startup - 2)


def fallback_map(total: int, startup: int, active: int, windup_idx: int = 0, strike_idx: int = 1) -> list[int]:
    return [windup_idx] * startup + [strike_idx] * active + [windup_idx] * (total - startup - active)


# strip names builder 1 should use: slash_1, slash_2, slash_3, air_slash, up_slash, pogo_slash, dash_slash, parry_ferrum
def slash(id_, src, startup, active, recovery, rects, **kw):
    total = startup + active + recovery
    m = dict(id=id_, source=src, type="ferrum", input_kind="attack", situation="ground", startup_f=startup, active_f=active,
             recovery_f=recovery, hit_rects=rects, swing_kind="slash", grip_mode="one_hand", sprite_anim=id_.replace("ferrum_", ""),
             fallback_anim="land", drawing_map=fallback_map(total, startup, active), fx_id="ferrum_slash_arc", fx_socket="chest",
             sfx="sfx_swing_light_01", sfx_hit="sfx_hit_light_01", move_mode="free", **ACT)
    m.update(kw)
    if m["fx_id"] != "ferrum_slash_arc":
        for k in ("fx_windup_f", "fx_hit_f", "fx_freeze_f", "fx_recovery_f"):
            m.pop(k, None)
        m.update(act(m["fx_id"]))
    return m


# Day 01: where the blade sweeps, measured from the chest socket of the Ferrum strips (docs/day01/research_pixelfx.md 4):
# start and end angle (0 = straight ahead, + = clockwise on screen, facing right) and the tip radius in px.
CHEST_Y = -31.0  # the chest socket of the hero_v2 Ferrum drawings is 31 px above the feet (measured, 80 px cell)
HEAD_Y = -44  # a hit rect may reach behind the hero only above this line (an overhead swing starts behind and above the head)
KNEE_Y = -26  # ... or below this one (a rising cut starts behind the heels, along the floor)
# One source: the arc recipes (tools/pixelfx/calamity-recipes.json ferrum_arc_*), fitted to the strips by
# `python tools/move_proof.py assets/approved/hero/hero_v2.json --fit-arcs --write`; the hit rects follow the same arc.
_REC = json.loads((HERE.parents[1] / "tools" / "pixelfx" / "calamity-recipes.json").read_text(encoding="utf-8"))
SWEEP = {mid: (float(_REC[rid]["opts"]["a0"]), float(_REC[rid]["opts"]["a1"]), float(_REC[rid]["opts"]["radius"]))
         for mid, rid in (("ferrum_slash_1", "ferrum_arc_s1"), ("ferrum_slash_2", "ferrum_arc_s2"), ("ferrum_slash_3", "ferrum_arc_s3"),
                          ("ferrum_air_slash", "ferrum_arc_air"), ("ferrum_up_slash", "ferrum_arc_up"), ("ferrum_pogo", "ferrum_arc_pogo"))}


_HERO = HERE.parents[1] / "assets" / "approved" / "hero" / "hero_v2.json"


def spawn_chest(strip: str, tick: int) -> tuple[float, float]:
    """The chest socket of the drawing the strip shows on `tick` (where the move's arc effect spawns), from the approved hero JSON.
    Falls back to (0, CHEST_Y) when the strip or the socket is missing."""
    try:
        a = json.loads(_HERO.read_text(encoding="utf-8"))["animations"][strip]
        i = a["tick_to_frame"][min(tick, len(a["tick_to_frame"]) - 1)]
        c = next(d for d in a["drawings"] if d.get("i", -1) == i)["sockets"]["chest"]
        return float(c[0]), float(c[1])
    except (OSError, KeyError, IndexError, StopIteration, ValueError):
        return 0.0, CHEST_Y


def sweep_rects(a0: float, a1: float, r: float, active: int, parts: int = 3, inner: float = 10.0, pad: float = 5.0,
                lead: float = 0.34, centre: tuple[float, float] | None = None) -> list:
    """One hit rect per active frame: the arc a0 -> a1 is cut into `parts` equal pieces (3: e.g. behind and above, front, low
    front), each piece is the bounding box of the blade between `inner` px and the tip + `pad` px around the chest, and the
    active frames are shared out in order (9 frames = 3/3/3, 10 = 3/3/4). Nothing reaches below the floor (+2) and nothing
    behind the hero's body: behind only above the head (HEAD_Y) or along the floor below the knees (KNEE_Y)."""
    out = []
    for k in range(parts):
        b0 = a0 + (a1 - a0) * k / parts
        b1 = a0 + (a1 - a0) * min(parts, k + 1 + lead) / parts  # reaches `lead` of the next piece: the smear's head leads the blade
        xs, ys = [], []
        cx, cy = centre if centre is not None else (0.0, CHEST_Y)
        for i in range(25):
            a = math.radians(b0 + (b1 - b0) * i / 24)
            for rad in (inner, r + pad):
                xs.append(cx + rad * math.cos(a))
                ys.append(cy + rad * math.sin(a))
        x0, x1 = math.floor(min(xs)), math.ceil(max(xs))
        y0, y1 = math.floor(min(ys)), min(2, math.ceil(max(ys)))
        behind = math.cos(math.radians((b0 + b1) / 2)) < 0.0
        if x0 < -2 and y1 > HEAD_Y and y0 < KNEE_Y:
            if behind and y0 < HEAD_Y - 8:
                y1 = HEAD_Y  # a piece that is mostly behind and high: keep it behind, above the head
            elif behind and y1 > KNEE_Y + 8:
                y0 = KNEE_Y  # mostly behind and low: keep it behind, along the floor
            else:
                x0 = -2  # a piece that is mostly in front: nothing behind the body
        out.append((x0, y0, x1 - x0, y1 - y0))
    n = [active // parts + (1 if k >= parts - active % parts else 0) for k in range(parts)]
    return [out[k] for k in range(parts) for _ in range(n[k])]


# The pogo: the bounce needs the box under the feet (Night 01: -18,-12,38,46); Day 01 adds the front-down sweep its blade draws
# (-40 -> 72 deg around the chest, r 37), so the hit area is the box around both (the effect is the fitted ferrum_arc_pogo).
_PA = sweep_rects(*SWEEP["ferrum_pogo"], 3, parts=1, centre=spawn_chest("pogo_slash", 1))[0]
POGO_RECT = (min(-18, _PA[0]), min(-12, _PA[1]), max(20, _PA[0] + _PA[2]) - min(-18, _PA[0]), max(34, _PA[1] + _PA[3]) - min(-12, _PA[1]))

PARRY_PERFECT_F, PARRY_LATE_F, PARRY_WHIFF = 6, 8, 14
PARRY_ACTIVE = PARRY_PERFECT_F + PARRY_LATE_F
PARRY_ART = ("ferrum", "arcanum", "sagitta", "umbra")  # types with their own parry drawings in the rig sheet (A4 added the bow and the daggers)
PARRY_FIT: dict = {"arcanum": dict(fx_event_ids=["arcanum_ward"], fx_event_sockets=["ward"], fx_event_frames=[1], fx_event_angles=[0.0])}


def parry_map(t: str) -> list[int]:
    """Drawing per tick of the guard move: guard-up 0, 0, 1; the hold 2; the lowering 5. (Without art: the old land drawings.)"""
    if t not in PARRY_ART:
        return [1] * PARRY_ACTIVE + [0] * PARRY_WHIFF
    return [0, 0, 1] + [2] * (PARRY_ACTIVE - 3) + [5] * (PARRY_WHIFF // 2) + [6] * (PARRY_WHIFF - PARRY_WHIFF // 2)


def catch_map(t: str) -> list[int]:
    if t not in PARRY_ART:
        return [1] * 4 + [0] * 16
    return [3] * 4 + [4] * 10 + [5] * 3 + [6] * 3


MOVES: list[dict] = [
    # Day 01 (V3_DAY_01.md 2): 20 / 22 / 28 f, a 3 f wind-up, the blade live 9-10 f over 3 hit rects that follow the blade
    # (SWEEP), chain on the last frame so a held or pressed button starts the next swing on the next frame (0-frame gap),
    # move_mode free (the sword never moves the hero), dash cancel from the first recovery frame.
    # Day 01 11:15 (main): damage 3/3/4 (was 3/4/5). The hero no longer freezes on his own ground hits (GG: no attack stops his
    # momentum), which made the held chain 23% faster (9.90 DPS in the balance test vs about 8); 10 damage per 70 f brings it back.
    slash("ferrum_slash_1", "Day 01: slash 1 is 3/9/8 = 20 f (overhead: behind and above, front, low front); chain on f19", 3, 9, 8,
          sweep_rects(*SWEEP["ferrum_slash_1"], 9, centre=spawn_chest("slash_1", 1)), damage=3, hitstop_tier=2, knockback_px_s=(140, -50),
          next_id="ferrum_slash_2", cancel_from_f=19, dash_cancel_from_f=12, swing_dir=1, **fit("s1", 3)),
    slash("ferrum_slash_2", "Day 01: slash 2 is 3/10/9 = 22 f (back-hand rising cut: low front, front, high front); chain on f21", 3, 10, 9,
          sweep_rects(*SWEEP["ferrum_slash_2"], 10, centre=spawn_chest("slash_2", 1)), damage=3, hitstop_tier=2, knockback_px_s=(140, -70),
          next_id="ferrum_slash_3", cancel_from_f=21, dash_cancel_from_f=13, swing_dir=-1, **fit("s2", 3)),
    slash("ferrum_slash_3", "Day 01: slash 3 is 3/10/15 = 28 f, no lunge (the finisher's weight is in the follow-through); "
          "a held button starts slash 1 on the next frame", 3, 10, 15,
          sweep_rects(*SWEEP["ferrum_slash_3"], 10, centre=spawn_chest("slash_3", 1)), damage=3, hitstop_tier=3,  # Run 05: 3 + the thorns' 1 = the old 4 (DPS parity, combat_balance_test)
          knockback_px_s=(260, -120), dash_cancel_from_f=13, swing_dir=1, **fit("s3", 3),
          sfx="sfx_swing_heavy_01", sfx_hit="sfx_hit_medium_01", spark_fx_id="hit_spark"),
    slash("ferrum_air_slash", "Night 01: fast small arc in front, 5/3/12. Day 01: the rects follow the blade (-106 -> 50 deg)", 5, 3, 12,
          sweep_rects(*SWEEP["ferrum_air_slash"], 3, inner=22.0, centre=spawn_chest("air_slash", 3)), situation="air", damage=2, hitstop_tier=2,
          knockback_px_s=(110, -40), dash_cancel_from_f=8, swing_dir=1, **fit("air", 5)),
    slash("ferrum_up_slash", "Night 01: up + attack anti-air arc, 6/4/14, ground or air. Day 01: the rects follow the blade (63 -> -53 deg)", 6, 4, 14,
          sweep_rects(*SWEEP["ferrum_up_slash"], 4, centre=spawn_chest("up_slash", 4)), situation="any",
          input_kind="up_attack", damage=3, hitstop_tier=2, knockback_px_s=(30, -260), dash_cancel_from_f=10,
          swing_dir=-1, **fit("up", 6)),
    dict(id="ferrum_pogo", source="New in Demo 3 (kickoff 5.1: pogo is a base move). 3/8/6; bounce height = TuningData.pogo_height_bodies. Night 01: it is the Ferrum pogo slash (combat.try_start wins over the legacy hero pogo).",
         type="ferrum", input_kind="down_attack", situation="air", startup_f=3, active_f=8, recovery_f=6, damage=2,
         hitstop_tier=1, knockback_px_s=(0, 60), hit_rects=[POGO_RECT] * 8, pogo=True, sprite_anim="pogo_slash",
         fallback_anim="fall", drawing_map=[0] * 17, swing_kind="slash", swing_dir=1, grip_mode="one_hand",
         sfx="sfx_swing_light_02", sfx_hit="sfx_hit_light_02", **fit("pogo", 3), **act("ferrum_arc_pogo")),
    slash("ferrum_dash_slash", "Night 01: attack during a dash, 4/4/14. Day 01: adds no speed of its own (the dash it came out of runs "
          "out its own frames, then normal control: HeroCombat._dash_carry); a fresh press only", 4, 4, 14,
          [(0, -42, 58, 36), (4, -42, 62, 36), (4, -42, 62, 36), (2, -40, 56, 34)], situation="dash", input_kind="dash_attack",
          damage=3, hitstop_tier=2, knockback_px_s=(200, -60), swing_kind="slash", swing_dir=1, sfx="sfx_swing_heavy_02", sfx_hit="sfx_hit_medium_02",
          # Night 02 A4: the look and the timing come from the pixelfx move moves/dash-strike: its poses (data/anim/hero_ferrum_dash.json: cock, cut,
          # down) and its effect (melee/sword-slash = the fitted overhead arc, plus impacts/crit-hit on the target)
          # (crit-hit is 116 px wide, too big for a 48 px hero: the hit spark plays instead). The dash carries him about 14 px a frame, so the arc,
          # spawned 2 frames before the cut, is pushed ahead to where he stands when the cut is live.
          # Night 02 A5: the validator allows a 16 px fx_offset at most, so the 28 px of the dash carry sit in the sheet's pivot instead:
          # ferrum_arc_dash is ferrum_arc_s1 with its pivot 28 px back (data/fx_catalog.json); 8 px more come from the offset (36 in all, as before)
          spark_fx_id="hit_spark", dash_cancel_from_f=10, repeat=False, fx_offset=(8, 0),
          fx_offset_note="the dash carries him about 14 px a frame: the arc spawns 2 frames before the cut and he is about 36 px further on when it lands (28 px in the sheet's pivot, 8 px here)",
          **{**fit("s1", 4), "fx_id": "ferrum_arc_dash"}),
    # Night 02 A3 (parry v2, GG note 6): ONE guard of PARRY_PERFECT_F + PARRY_LATE_F frames (6 + 8). The first 6 are the perfect window
    # (full freeze, reflect, a counter window), the next 8 the late one (half damage, no counter), then the whiff recovery (14 f)
    # that keeps it from being spammed. HeroCombat rebuilds the move from the F2 rows (tab PARRY) at each press; these are the
    # baseline. Drawings (rig sheet "parry_<type>", tools/hero_art/parry_anims.mjs, pose table data/anim/hero_parry_<type>.json):
    # 0,1 guard-up (3 ticks), 2 hold, 3 catch (contact), 4 riposte-ready, 5 and 6 lowering. Night 02 A4: all four weapons have their own.
    *[dict(id=f"{t}_parry", source="Night 02 A3: guard 6 perfect + 8 late frames, whiff recovery 14 f; a perfect parry runs the catch move and opens the counter window (F2 tab PARRY).",
           type=t, input_kind="parry", situation="any", startup_f=0, active_f=PARRY_ACTIVE, recovery_f=PARRY_WHIFF, damage=0, hit_rects=[],
           fallback_anim=f"parry_{t}" if t in PARRY_ART else "land", drawing_map=parry_map(t), swing_kind="none", grip_mode=g,
           move_mode="free", parry_riposte_f=24, riposte_mult=2.0, dash_cancel_from_f=PARRY_ACTIVE + 4, repeat=False,
           parry_perfect_f=PARRY_PERFECT_F, guard_up_f=3, parry_catch_id=f"{t}_parry_catch", **PARRY_FIT.get(t, {}))
      for t, g in (("ferrum", "one_hand"), ("sagitta", "bow"), ("arcanum", "none"), ("umbra", "daggers"))],
    # The catch: runs when a perfect parry lands. Frame 0 is the contact drawing (it holds through the freeze), then the riposte-ready
    # follow-through; an attack press from frame 4 starts the next move (repeat_from_f), which deals the riposte damage.
    *[dict(id=f"{t}_parry_catch", source="Night 02 A3: the follow-through of a perfect parry, 4 contact + 10 riposte-ready + 6 lowering = 20 f; a press from frame 4 starts the counter.",
           type=t, input_kind="parry_catch", situation="any", startup_f=0, active_f=1, recovery_f=19, damage=0, hit_rects=[],
           fallback_anim=f"parry_{t}" if t in PARRY_ART else "land", drawing_map=catch_map(t), swing_kind="none", grip_mode=g,
           move_mode="free", dash_cancel_from_f=6, repeat=False, repeat_from_f=4)
      for t, g in (("ferrum", "one_hand"), ("sagitta", "bow"), ("arcanum", "none"), ("umbra", "daggers"))],
]

# ---------------------------------------------------------------------------------------------------------------------------------
# Night 01 block D1. SAGITTA (bow) and ARCANUM (bare-hand magic). Numbers and reasons: docs/design/TYPES_BALANCE.md.
# Strip names for builder 1 (sprite_anim; until a strip exists the fallback drawing shows):
#   sagitta: draw, quick_shot, heavy_shot, air_draw, air_quick, air_heavy, down_shot, backstep_shot, parry_sagitta
#   arcanum: bolt_l, bolt_r, air_bolt_l, air_bolt_r, sigil_burst, down_bolt, fizzle, parry_arcanum
# The bow: tap = quick shot (a 5 f draw, little damage), hold = full draw (18 f, the runner waits on the last draw frame while the
# button is held, never restarts) and a fast heavy arrow. Released shots are input_kind "shot" (never an entry move).
# ---------------------------------------------------------------------------------------------------------------------------------
SAG_FX = dict(impact_fx_id="hit_impact_sagitta", swing_kind="shoot", grip_mode="bow", projectile_socket="bow_string", fx_socket="bow_string")
ARC_FX = dict(impact_fx_id="hit_impact_arcanum", swing_kind="cast", grip_mode="none")
DRAW_F = 18  # a full draw
QUICK_MIN_F = 5  # a tap still pays this much draw
# damage points (TYPES_BALANCE.md): quick 2, heavy 5 (pierce 1); both x0.5 inside CLOSE_PX of where the arrow left (the weakness)
CLOSE_PX = 56.0
CLOSE_MULT = 0.5


def draw(id_, anim, situation, quick, full, **kw):
    air = situation == "air"
    m = dict(id=id_, source="Night 01 D1: the bow draw. startup = the draw, the runner waits on its last frame (hold_f) while the button is held; "
                            "a release before it fires the quick shot (after at least hold_min_f), at it the full-draw arrow.",
             type="sagitta", input_kind="attack", situation=situation, startup_f=DRAW_F, active_f=1, recovery_f=3, damage=0,
             hold_f=DRAW_F - 1, hold_min_f=QUICK_MIN_F, hold_quick_id=quick, hold_full_id=full, sprite_anim=anim,
             fallback_anim="idle", drawing_map=[0] * (DRAW_F + 4), move_mode="hang" if air else "free", dash_cancel_from_f=0,
             fx_id="sagitta_charge", fx_spawn_f=0, fx_event_ids=["sagitta_full_draw"], fx_event_sockets=["bow_string"],
             fx_event_frames=[DRAW_F - 1], fx_event_angles=[0.0], **SAG_FX)
    if air:
        m.update(move_from_f=0, move_to_f=DRAW_F + 1, air_gravity_mult=0.2)
    m.update(kw)
    return m


def shot(id_, anim, situation, dmg, speed, life, gravity, pierce, tier, kb, arrow, sfx, **kw):
    air = situation == "air"
    m = dict(id=id_, source="Night 01 D1: the released bow shot, the arrow leaves on frame 1 (the release drawing).",
             type="sagitta", input_kind="shot", situation=situation, startup_f=1, active_f=1, recovery_f=12, damage=dmg,
             hitstop_tier=tier, knockback_px_s=kb, sprite_anim=anim, fallback_anim="idle", drawing_map=[0] * 14,
             move_mode="hang" if air else "free", release_f=1, projectile_id=arrow, projectile_speed_px_f=speed,
             projectile_gravity=gravity, projectile_angle_deg=0.0, projectile_pierce=pierce, projectile_half=3.0,
             projectile_life_f=life, close_range_px=CLOSE_PX, close_mult=CLOSE_MULT, sfx=sfx, sfx_f=1,
             sfx_hit="sfx_hit_light_01" if tier < 3 else "sfx_hit_medium_01", dash_cancel_from_f=6, **SAG_FX)
    if air:
        m.update(move_from_f=0, move_to_f=5, air_gravity_mult=0.35)
    m.update(kw)
    return m


MOVES += [
    draw("sagitta_draw", "bow_draw", "ground", "sagitta_quick", "sagitta_heavy", chain_entry=True),
    draw("sagitta_draw_air", "bow_draw", "air", "sagitta_quick_air", "sagitta_heavy_air"),
    shot("sagitta_quick", "bow_loose", "ground", 3, 9.0, 60, 0.02, 0, 1, (90, -20), "sagitta_arrow", "sfx_swing_light_02",
         recovery_f=18, next_id="sagitta_draw", cancel_from_f=13),  # Day 01: held = a quick shot every 20 f (6 f draw + 14 f shot)
    shot("sagitta_heavy", "bow_loose", "ground", 5, 14.0, 48, 0.0, 1, 3, (200, -40), "sagitta_arrow_heavy", "sfx_swing_heavy_02",
         recovery_f=15, next_id="sagitta_draw", cancel_from_f=10),
    shot("sagitta_quick_air", "bow_loose", "air", 3, 9.0, 60, 0.02, 0, 1, (90, -20), "sagitta_arrow", "sfx_swing_light_02", recovery_f=18),
    shot("sagitta_heavy_air", "bow_loose", "air", 5, 14.0, 48, 0.0, 1, 3, (200, -40), "sagitta_arrow_heavy", "sfx_swing_heavy_02",
         recovery_f=15),
    # down + attack in the air: the arrow flies 45 degrees down (Day 01 GG: no attack stops the hero's momentum, so no recoil kick)
    dict(id="sagitta_down", source="Night 01 D1: down-air shot, arrow 45 deg down + a small upward recoil (its pogo), once per airtime.",
         type="sagitta", input_kind="down_attack", situation="air", startup_f=5, active_f=1, recovery_f=9, damage=2, hitstop_tier=1,
         knockback_px_s=(60, 80), sprite_anim="bow_loose", fallback_anim="fall", drawing_map=[0] * 15, move_mode="hang",
         move_from_f=0, move_to_f=8, air_gravity_mult=0.5, release_f=5, projectile_id="sagitta_arrow", projectile_speed_px_f=8.0 * math.sqrt(2.0),
         projectile_angle_deg=45.0, projectile_gravity=0.0, projectile_half=3.0, projectile_life_f=40, close_range_px=CLOSE_PX,
         close_mult=CLOSE_MULT, recoil_px_s=0.0, sfx="sfx_swing_light_02", sfx_f=5, sfx_hit="sfx_hit_light_02",
         dash_cancel_from_f=9, **SAG_FX),
    # down + attack on the ground: a low shot in place (Day 01, GG 10:50: no attack moves the hero backwards or stops him;
    # it was a 220 px/s hop back at 3 px/f for 10 f). The id and the strip name stay so the tapes and the drawings still match.
    dict(id="sagitta_backstep", source="Night 01 D1 backstep shot; Day 01 GG: no attack moves the hero backwards, so it fires in place (free).",
         type="sagitta", input_kind="down_attack", situation="ground", startup_f=6, active_f=1, recovery_f=12, damage=2,
         hitstop_tier=1, knockback_px_s=(90, -20), sprite_anim="bow_loose", fallback_anim="idle", drawing_map=[0] * 19,
         move_mode="free", release_f=6,
         projectile_id="sagitta_arrow", projectile_speed_px_f=9.0, projectile_angle_deg=0.0, projectile_gravity=0.02,
         projectile_half=3.0, projectile_life_f=60, close_range_px=CLOSE_PX, close_mult=CLOSE_MULT, sfx="sfx_swing_light_02",
         sfx_f=6, sfx_hit="sfx_hit_light_01", dash_cancel_from_f=10, **SAG_FX),
]

# ARCANUM ------------------------------------------------------------------------------------------------------------------------
BOLT_COST = 5
# Night 02 A4: the bolt is pixelfx projectiles/laser-bolt in the Arcanum ramp (catalog arcanum_laser). A2 measured the magic at 15.5 DPS held against about 8
# for the sword (5 damage every 15 f); 3 damage on the same cadence is about 9.3 (1.12x the sword), inside the 1.3x the night brief asks for.
BOLT_FX = "arcanum_laser"
BOLT_DAMAGE = 3
HAND_GRACE_F = 60  # the other hand answers a tap up to 60 f after the bolt ends, so the sustainable 38-40 f cadence alternates
BURST_COST = 30
# The sigil-burst sheet (assets/approved/fx/arcanum_sigil_burst, 30 fps = 2 ticks per frame, spawned on tick 8): the ring's half-width
# in px per sheet frame 0..8, measured from the PNG alpha (largest distance from the pivot to the drawn edge). Frames 9-10 stay at 52
# and fade, 11-12 are sparks. tests/combat_arcanum_test.gd re-measures the PNG and fails when these numbers drift from the art.
SIGIL_RING_HALF = (15, 18, 23, 28, 35, 39, 44, 48, 51)
SIGIL_LEAD = 3  # the rect may lead the ring by this many px (the review allows 4): one tick of phase slack, never a lag
BURST_RECTS = [(-(h + SIGIL_LEAD), -84, 2 * (h + SIGIL_LEAD), 90) for h in SIGIL_RING_HALF for _ in range(2)]
DOWN_COST = 8


def cast(id_, anim, situation, hand, next_id, **kw):
    air = situation == "air"
    m = dict(id=id_, source=f"Night 01 D1: Arcanum bolt from the {'left' if hand == 'l' else 'right'} hand (hands alternate with a body twist).",
             type="arcanum", input_kind="attack", situation=situation, next_id=next_id, startup_f=5, active_f=1, recovery_f=9,
             cancel_from_f=14, damage=BOLT_DAMAGE, hitstop_tier=2, knockback_px_s=(120, -30), sprite_anim=anim, fallback_anim="idle",
             drawing_map=[0] * 15, move_mode="hang" if air else "free", release_f=5, projectile_id=BOLT_FX,
             projectile_socket=f"cast_{hand}", projectile_speed_px_f=6.0, projectile_angle_deg=0.0, projectile_gravity=0.0,
             projectile_half=3.0, projectile_life_f=48, mana_cost=BOLT_COST, fizzle_id="arcanum_fizzle", fx_id="arcanum_palm_rune",
             fx_socket=f"cast_{hand}", fx_spawn_f=0, sfx="sfx_swing_light_01", sfx_f=5, sfx_hit="sfx_hit_light_01",
             dash_cancel_from_f=8, combo_grace_f=HAND_GRACE_F, repeat_from_f=14, **ARC_FX)
    # Day 01: held = a bolt every 15 f. Review fix (C1 item 7): a press chains on f14 too (it was f9: mashing gave a bolt every 10 f,
    # 1.5x the held cadence); mash = hold, as for Ferrum.
    if air:
        m.update(move_from_f=0, move_to_f=12, air_gravity_mult=0.15)
    m.update(kw)
    return m


MOVES += [
    cast("arcanum_bolt_l", "bolt_l", "ground", "l", "arcanum_bolt_r", chain_entry=True),
    cast("arcanum_bolt_r", "bolt_r", "ground", "r", "arcanum_bolt_l"),
    cast("arcanum_air_l", "air_bolt_l", "air", "l", "arcanum_air_r", chain_entry=True),
    cast("arcanum_air_r", "air_bolt_r", "air", "r", "arcanum_air_l"),
    # a spell with no mana behind it: a tiny spark that dies after 18 px and a puff at the palm
    dict(id="arcanum_fizzle", source="Night 01 D1: the empty-pool cast, a weak fizzle (1 damage, 18 px) with a puff at the palm.",
         type="arcanum", input_kind="fizzle", situation="any", startup_f=3, active_f=1, recovery_f=8, damage=1, hitstop_tier=1,
         knockback_px_s=(20, 0), sprite_anim="fizzle", fallback_anim="idle", drawing_map=[0] * 12, move_mode="free", release_f=3, repeat=False,
         projectile_id=BOLT_FX, projectile_socket="cast_r", projectile_speed_px_f=3.0, projectile_half=3.0,
         projectile_life_f=6, fx_id="arcanum_fizzle", fx_socket="cast_r", fx_spawn_f=3, sfx="sfx_swing_light_01", sfx_f=3,
         dash_cancel_from_f=6, **ARC_FX),
    # up + attack: a sigil burst around the caster, pushes close bodies away (the area and control of the school).
    # Review round 2: the damage rect follows the ring. One rect per active tick, half-width = the ring half-width on that tick's
    # effect frame + SIGIL_LEAD px (BURST_RECTS), so a body is hit when the ring reaches it, once (multi_hit is off).
    dict(id="arcanum_burst", source="Night 01 D1: up + attack, a sigil burst around you that pushes close enemies away (radial knockback). "
                                    "The hit box grows with the ring (18 ticks, 18 px to 54 px each side), so a body is hit when the ring reaches it: a 54 px reach.",
         type="arcanum", input_kind="up_attack", situation="any", startup_f=8, active_f=len(BURST_RECTS), recovery_f=10, damage=4, hitstop_tier=2,
         knockback_px_s=(260, -90), radial=True, push_px=18, hit_rects=BURST_RECTS,
         sprite_anim="sigil_burst", fallback_anim="idle", drawing_map=[0] * (8 + len(BURST_RECTS) + 10), move_mode="free", mana_cost=BURST_COST,
         fizzle_id="arcanum_fizzle", fx_id="arcanum_sigil_burst", fx_socket="chest", fx_spawn_f=8,
         fx_event_ids=["arcanum_palm_rune"], fx_event_sockets=["ward"], fx_event_frames=[0], fx_event_angles=[0.0],
         sfx="sfx_swing_heavy_01", sfx_f=8, sfx_hit="sfx_hit_medium_01", dash_cancel_from_f=8 + len(BURST_RECTS), **ARC_FX),
    # down + attack in the air: a bolt straight down (Day 01 GG: no attack stops the hero's momentum, so no recoil kick)
    dict(id="arcanum_down", source="Night 01 D1: down-air bolt straight down with a small upward recoil (its pogo).",
         type="arcanum", input_kind="down_attack", situation="air", startup_f=5, active_f=1, recovery_f=9, damage=4, hitstop_tier=2,
         knockback_px_s=(0, 80), sprite_anim="down_bolt", fallback_anim="fall", drawing_map=[0] * 15, move_mode="hang",
         move_from_f=0, move_to_f=8, air_gravity_mult=0.4, release_f=5, projectile_id=BOLT_FX, projectile_socket="cast_r",
         projectile_speed_px_f=8.0, projectile_angle_deg=90.0, projectile_half=3.0, projectile_life_f=30, recoil_px_s=0.0,
         mana_cost=DOWN_COST, fizzle_id="arcanum_fizzle", fx_id="arcanum_palm_rune", fx_socket="cast_r", fx_spawn_f=0,
         sfx="sfx_swing_light_01", sfx_f=5, sfx_hit="sfx_hit_light_02", dash_cancel_from_f=9, **ARC_FX),
]


# UMBRA (twin daggers) ---------------------------------------------------------------------------------------------------------
# Day 01 C2 (night doc 8, Umbra row). Strength: speed and mobility (the fastest cadence of the four types, 11 f a stab, and a
# dash-through strike); weakness: range (point blank only: every rect ends UMBRA_REACH px in front of the feet line).
# Strip names for builder 1 (sprite_anim; until a strip exists the fallback drawing shows): flurry_l, flurry_r, air_flurry_l,
# air_flurry_r, up_daggers, dive_stab, dash_through, parry_umbra. Sockets dagger_l / dagger_r on every drawing; the strike drawing
# (tick 2 of a stab) tagged "strike". Effects: umbra_cut_* (tools/pixelfx/src/fx/calamity/umbra-cut.js, one dagger-flurry cut fitted
# to each move) spawn 2 ticks before the strike drawing so sheet frame 1 lands on it; umbra_dash_strike (the thrust, Umbra ramp).
DASH_BACK = 30  # px behind the hero's centre the dash-through cut still reaches (tools/motion_check.py DASH_BEHIND_PX)
UMBRA_REACH = 27  # px in front of the hero's centre: the cut radius 22 + 5 (Ferrum reaches about 42, the bow and magic fly)
UMB = dict(type="umbra", grip_mode="daggers", impact_fx_id="hit_impact_umbra", fallback_anim="land", move_mode="free",
           sfx="sfx_swing_light_02", sfx_hit="sfx_hit_light_01")
STAB = (2, 3, 6)  # 11 f a stab: 2 f wind-up, 3 f live, 6 f; a held button starts the other hand's stab on the last frame
# Day 01 review fixes (C2 items 11, 15): without the hero's own hit-stop on the ground (GG 10:50) a 2-damage stab every 11 f was
# 10.9 DPS (+33%), so the left hand cuts 2 and the right 1 (3 per 22 f, about 8.2 DPS) and the 11 f cadence stays. The stab's push is
# 10 px/s (was 70): at a 27 px reach a real push would carry the target out of reach after 1-2 stabs of a held flurry.


def stab(id_, anim, situation, hand, next_id, rect, **kw):
    s, a, r = STAB
    air = situation == "air"
    m = dict(id=id_, source=f"Day 01 C2: Umbra flurry, the {'left' if hand == 'l' else 'right'}-hand stab ({s}/{a}/{r} = {s + a + r} f, "
                            "hands alternate on a held button; point blank only).",
             input_kind="attack", situation=situation, next_id=next_id, startup_f=s, active_f=a, recovery_f=r,
             cancel_from_f=s + a + r - 1, dash_cancel_from_f=s + a, damage=2 if hand == "l" else 1, hitstop_tier=1,
             knockback_px_s=(10, -20),
             hit_rects=rect, sprite_anim=anim, drawing_map=fallback_map(s + a + r, s, a), swing_kind="thrust",
             swing_dir=1 if hand == "l" else -1, tip_socket=f"dagger_{hand}", fx_id=f"umbra_cut_{hand}", fx_socket="chest",
             fx_angle_deg=0.0, fx_spawn_f=s - 2, combo_grace_f=30, **UMB, **act(f"umbra_cut_{hand}"))
    if air:
        m.update(move_mode="hang", move_from_f=0, move_to_f=s + a + r, air_gravity_mult=0.3)
    m.update(kw)
    return m


# One source, like Ferrum: the rects follow the cut each effect draws (tools/pixelfx/calamity-recipes.json umbra_cut_*: a0 -> a1
# around the chest, radius), one rect per active frame; the reach is the cut's radius + 5 px (UMBRA_REACH).
def _cut(rid: str) -> tuple[float, float, float]:
    o = _REC[rid]["opts"]
    return float(o["a0"]), float(o["a1"]), float(o["radius"])


STAB_L = sweep_rects(*_cut("umbra_cut_l"), STAB[1], inner=6.0)
STAB_R = sweep_rects(*_cut("umbra_cut_r"), STAB[1], inner=6.0, lead=1.0)  # the rising cut shows its head early: each rect reaches the next piece
UP_RECTS = sweep_rects(*_cut("umbra_cut_up"), 4, inner=6.0)
# Night 02 A4: a tap is a 3-hit string (left stab, right stab, the cross cut); a hold repeats it. 11 + 11 + 22 = 44 f for 2 + 1 + 3 = 6 damage
# (8.2 DPS, the same as the old 2-hit loop), the finisher is the heavy one.
FIN = (4, 4, 14)
FIN_RECTS = sweep_rects(*_cut("umbra_cut_3"), FIN[1], inner=6.0)


def finisher(id_, situation, next_id, **kw):
    s_, a_, r_ = FIN
    air = situation == "air"
    m = dict(id=id_, source=f"Night 02 A4: the cross cut that ends the dagger string ({s_}/{a_}/{r_} = {s_ + a_ + r_} f, pixelfx dagger-flurry's big finishing cut); a held button starts the string again.",
             input_kind="attack", situation=situation, next_id=next_id, startup_f=s_, active_f=a_, recovery_f=r_, cancel_from_f=s_ + a_ + r_ - 1,
             dash_cancel_from_f=s_ + a_, damage=3, hitstop_tier=2, knockback_px_s=(200, -70), hit_rects=FIN_RECTS, sprite_anim="dag_finish",
             drawing_map=fallback_map(s_ + a_ + r_, s_, a_), swing_kind="slash", swing_dir=1, tip_socket="dagger_r", fx_id="umbra_cut_3", fx_socket="chest",
             fx_angle_deg=0.0, fx_spawn_f=s_ - 2, combo_grace_f=30, **UMB, **act("umbra_cut_3"))
    m["sfx"] = "sfx_swing_heavy_01"
    m["sfx_hit"] = "sfx_hit_medium_01"
    if air:
        m.update(move_mode="hang", move_from_f=0, move_to_f=s_ + a_ + r_, air_gravity_mult=0.3)
    m.update(kw)
    return m


MOVES += [
    stab("umbra_flurry_l", "dag_stab_l", "ground", "l", "umbra_flurry_r", STAB_L, chain_entry=True),
    stab("umbra_flurry_r", "dag_stab_r", "ground", "r", "umbra_flurry_3", STAB_R),
    finisher("umbra_flurry_3", "ground", "umbra_flurry_l"),
    stab("umbra_air_l", "dag_stab_l", "air", "l", "umbra_air_r", STAB_L, chain_entry=True),
    stab("umbra_air_r", "dag_stab_r", "air", "r", "umbra_air_3", STAB_R),
    finisher("umbra_air_3", "air", "umbra_air_l"),
    # up + attack: both daggers cross over the head (anti-air), ground or air
    dict(id="umbra_up", source="Day 01 C2: Umbra up attack, both daggers cross over the head (3/4/8 = 15 f), ground or air.",
         input_kind="up_attack", situation="any", startup_f=3, active_f=4, recovery_f=8, cancel_from_f=14, dash_cancel_from_f=7,
         damage=3, hitstop_tier=1, knockback_px_s=(40, -220), hit_rects=UP_RECTS, sprite_anim="up_daggers",
         drawing_map=fallback_map(15, 3, 4), swing_kind="slash", swing_dir=-1, tip_socket="dagger_r", fx_id="umbra_cut_up",
         fx_socket="chest", fx_angle_deg=0.0, fx_spawn_f=1, **UMB, **act("umbra_cut_up")),
    # down + attack in the air: the dive stab under the feet, its pogo (the bounce is TuningData.pogo_*, like the sword's)
    dict(id="umbra_dive", source="Day 01 C2: Umbra dive stab, down + attack in the air: both daggers under the feet (3/8/6), a hit bounces (its pogo).",
         input_kind="down_attack", situation="air", startup_f=3, active_f=8, recovery_f=6, damage=2, hitstop_tier=1,
         knockback_px_s=(0, 60), hit_rects=[(-26, -12, 52, 36)] * 8, pogo=True, sprite_anim="dive_stab", drawing_map=[0] * 17,
         swing_kind="thrust", swing_dir=1, tip_socket="dagger_r", fx_id="umbra_cut_down", fx_socket="feet", fx_angle_deg=0.0,
         fx_spawn_f=1, **{**UMB, "fallback_anim": "fall"}, **act("umbra_cut_down")),
    # attack during a dash: the dash goes on (HeroCombat._dash_carry runs out the dash's own frames, the hero passes through bodies
    # for TuningData.dash_ghost_f), the daggers cut whatever he passes through, once (a hitbox hits a body once per move)
    # Review fix (C2 item 9): the cut is live from move frame 2 for 8 frames (2/8/8, was 4/6/8: at 14 px/f the hero passed a body
    # 16-34 px ahead before the old 4 f startup ended) and the rect's back edge is DASH_BACK px behind the centre (the dash travel
    # before the cut is live), so a body from point blank to about 150 px ahead at the press is cut exactly once. The strike sheet
    # spawns on frame 0 so its frame 1 (30 fps) shows on the first live frame (the validator's fitted-spawn rule).
    dict(id="umbra_dash", source="Day 01 C2: Umbra dash-through strike, attack during a dash: the dash carries on through the target "
                                 "(dash_ghost_f), the daggers cut it once on the way (2/8/8 = 18 f); a fresh press only; "
                                 "the hero never freezes on its hit (HeroCombat._self_freeze).",
         input_kind="dash_attack", situation="dash", startup_f=2, active_f=8, recovery_f=8, dash_cancel_from_f=10, damage=4,
         hitstop_tier=2, knockback_px_s=(-90, -60), hit_rects=[(-DASH_BACK, -42, DASH_BACK + 54, 40)] * 8, sprite_anim="dash_through",
         drawing_map=fallback_map(18, 2, 8), fx_spawn_f=0, swing_kind="thrust", swing_dir=1, tip_socket="dagger_r", fx_id="umbra_dash_strike",
         fx_socket="feet", fx_angle_deg=0.0, repeat=False, **act("umbra_dash_strike"),
         **{**UMB, "sfx": "sfx_swing_heavy_02", "sfx_hit": "sfx_hit_medium_02"}),
]


# ---------------------------------------------------------------------------------------------------------------------------------
# Night 02 A4: the RIGHT-CLICK SPECIALS of the bow, the magic and the daggers (data/skills.json names them). The charged ones (plasma shot, beam) are HOLD
# moves: the runner waits on the last charge frame while the right button is held, a release fires the shot (a short charge = the small one, the full
# charge = the big one). The 25 mana is paid when the right click starts (HeroCombat._start_special).
# ---------------------------------------------------------------------------------------------------------------------------------
CHARGE_F = 26  # a full charge (0.43 s); a release from HOLD_MIN_F on fires the small shot
HOLD_MIN_F = 8
BEAM = dict(type="arcanum", impact_fx_id="hit_impact_arcanum", swing_kind="cast", grip_mode="none")


def charge(id_, anim, situation, small, big, fx, sock, **kw):
    air = situation == "air"
    bow = "sagitta" in id_
    m = dict(id=id_, source="Night 02 A4: the charged special. Hold the right button: the runner waits on the last charge frame; a release fires `small` "
                            "(held less than a full charge) or `big` (a full charge).",
             input_kind="special", situation=situation, startup_f=CHARGE_F, active_f=1, recovery_f=3, damage=0, hold_f=CHARGE_F - 1, hold_min_f=HOLD_MIN_F,
             hold_quick_id=small, hold_full_id=big, sprite_anim=anim, fallback_anim="idle", drawing_map=[0] * (CHARGE_F + 4),
             move_mode="hang" if air else "free", dash_cancel_from_f=0, repeat=False, fx_id=fx, fx_socket=sock, fx_spawn_f=0,
             fx_event_ids=["sagitta_full_draw"] if bow else [], fx_event_sockets=[sock] if bow else [],
             fx_event_frames=[CHARGE_F - 1] if bow else [], fx_event_angles=[0.0] if bow else [])
    if air:
        m.update(move_from_f=0, move_to_f=CHARGE_F + 1, air_gravity_mult=0.2)
    m.update(kw)
    return m


def beam_shot(id_, situation, dmg, length, recov, tier, **kw):
    air = situation == "air"
    m = dict(id=id_, source=f"Night 02 A4: the Arcanum beam leaves the palm on frame 2 along the latched aim ({length} px of pre-rendered ray segments, one instant "
                            "sweep that hits every body on the line once).",
             input_kind="shot", situation=situation, startup_f=2, active_f=1, recovery_f=recov, damage=dmg, hitstop_tier=tier, knockback_px_s=(240, -70),
             sprite_anim="beam_fire", fallback_anim="idle", drawing_map=[0] * (3 + recov), move_mode="hang" if air else "free", release_f=2, repeat=False,
             projectile_id="arcanum_ray", projectile_socket="cast_r", projectile_speed_px_f=float(length) / 2.0, projectile_pierce=99, projectile_half=6.0,
             projectile_life_f=3, beam_len_px=float(length), sfx="sfx_swing_heavy_01", sfx_f=2, sfx_hit="sfx_hit_medium_01", dash_cancel_from_f=8, **BEAM)
    if air:
        m.update(move_from_f=0, move_to_f=8, air_gravity_mult=0.3)
    m.update(kw)
    return m


MOVES += [
    charge("arcanum_beam_charge", "beam_charge", "ground", "arcanum_beam_small", "arcanum_beam", "arcanum_charge", "cast_r", **BEAM),
    charge("arcanum_beam_charge_air", "beam_charge", "air", "arcanum_beam_small_air", "arcanum_beam_air", "arcanum_charge", "cast_r", **BEAM),
    beam_shot("arcanum_beam", "ground", 8, 200, 22, 3),
    beam_shot("arcanum_beam_small", "ground", 4, 130, 14, 2),
    beam_shot("arcanum_beam_air", "air", 8, 200, 22, 3),
    beam_shot("arcanum_beam_small_air", "air", 4, 130, 14, 2),
    # the bow: hold the right button to draw, release = a plasma shot that pierces (a green-teal pixelfx projectiles/plasma-shot in the Sagitta ramp)
    charge("sagitta_charge", "bow_draw", "ground", "sagitta_plasma", "sagitta_laser", "sagitta_charge", "bow_string", type="sagitta", **SAG_FX),
    charge("sagitta_charge_air", "bow_draw", "air", "sagitta_plasma_air", "sagitta_laser_air", "sagitta_charge", "bow_string", type="sagitta", **SAG_FX),
    shot("sagitta_plasma", "bow_loose", "ground", 7, 11.0, 70, 0.0, 3, 3, (260, -50), "sagitta_plasma", "sfx_swing_heavy_02", recovery_f=18, repeat=False,
         projectile_half=5.0, close_range_px=0.0, close_mult=1.0),
    shot("sagitta_plasma_small", "bow_loose", "ground", 4, 10.0, 60, 0.0, 1, 2, (150, -30), "sagitta_plasma", "sfx_swing_light_02", recovery_f=14, repeat=False,
         projectile_half=4.0, close_range_px=0.0, close_mult=1.0),
    shot("sagitta_plasma_air", "bow_loose", "air", 7, 11.0, 70, 0.0, 3, 3, (260, -50), "sagitta_plasma", "sfx_swing_heavy_02", recovery_f=18, repeat=False,
         projectile_half=5.0, close_range_px=0.0, close_mult=1.0),
    shot("sagitta_plasma_small_air", "bow_loose", "air", 4, 10.0, 60, 0.0, 1, 2, (150, -30), "sagitta_plasma", "sfx_swing_light_02", recovery_f=14, repeat=False,
         projectile_half=4.0, close_range_px=0.0, close_mult=1.0),
    # Run 10 C1 (GG: "if you fully charge it the shot needs to turn into a laser beam"): a partial charge fires the plasma arrow, a full one the laser
    # (game/combat/beam.gd; beam_len_px 999 = to the first wall or the screen edge; the look is data/beams.json "bow_laser")
    shot("sagitta_laser", "bow_loose", "ground", 12, 100.0, 3, 0.0, 99, 4, (260, -50), "bow_laser_a", "sfx_swing_heavy_02", recovery_f=18, repeat=False,
         projectile_half=4.0, close_range_px=0.0, close_mult=1.0, beam_len_px=999.0),
    shot("sagitta_laser_air", "bow_loose", "air", 12, 100.0, 3, 0.0, 99, 4, (260, -50), "bow_laser_a", "sfx_swing_heavy_02", recovery_f=18, repeat=False,
         projectile_half=4.0, close_range_px=0.0, close_mult=1.0, beam_len_px=999.0),
]

# the dagger blink strike (right click): gather (3 f), the light of the blink hides him for the jump (frames 3 and 4), he lands up to BLINK_PX px along the
# aim (never into a wall), cuts at once (active 6-9) and is invulnerable from frame 2 to 14.
BLINK_PX = 96.0
MOVES += [
    dict(id="umbra_blink", source="Night 02 A4: blink strike (pixelfx arcane/blink-out + blink-in light, melee/dagger-flurry cut): 6/4/16 = 26 f; he jumps on frame 4, "
                                  "at most blink_px along the aim (to the pointer when it is nearer, never into a wall), i-frames 2-14.",
         input_kind="special", situation="any", startup_f=6, active_f=4, recovery_f=16, damage=4, hitstop_tier=2, knockback_px_s=(220, -80),
         hit_rects=[(-26, -46, 60, 50)] * 4, sprite_anim="dag_blink", drawing_map=[0] * 26, move_from_f=0, move_to_f=14,
         air_gravity_mult=0.1, swing_kind="slash", swing_dir=1, tip_socket="dagger_r", fx_id="umbra_blink_out", fx_socket="feet", fx_spawn_f=0,
         fx_event_ids=["umbra_cut_3"], fx_event_sockets=["chest"], fx_event_frames=[5], fx_event_angles=[0.0],
         blink_px=BLINK_PX, blink_f=4, invuln_from_f=2, invuln_to_f=14, dash_cancel_from_f=14, repeat=False,
         **{**UMB, "sfx": "sfx_swing_heavy_02", "sfx_hit": "sfx_hit_medium_02", "move_mode": "hang", "fallback_anim": "land"}),
]


# Run 04B B1: the impact tier and the hit sound recipe of every attack (V3_NEXT_COMBAT_FEEL.md). The tier sets the hit-stop both sides take, the stun,
# the shake and the sound slot (game/combat/impact.gd, numbers in F2 COMBAT > IMPACT). Specials are the right-click moves and what they fire;
# ferrum_dash_slash is also the plain attack-during-a-dash move, so it is "medium" here and HeroCombat promotes it to "special" when the right click
# started it. The recipe is a SoundCues event (today's sounds fill every slot; session B-s3 swaps the layers).
IMPACT: dict[str, tuple[str, str]] = {
    "ferrum_slash_1": ("light", "ferrum_hit_1"), "ferrum_slash_2": ("medium", "ferrum_hit_2"),
    "ferrum_slash_3": ("finisher", "ferrum_hit_3_finisher"), "ferrum_air_slash": ("light", "ferrum_hit_1"),
    "ferrum_up_slash": ("medium", "ferrum_hit_2"), "ferrum_pogo": ("light", "ferrum_hit_1"),
    "ferrum_dash_slash": ("medium", "ferrum_hit_2"),
    "umbra_flurry_l": ("light", "dagger_hit"), "umbra_flurry_r": ("light", "dagger_hit"), "umbra_flurry_3": ("finisher", "dagger_hit_3"),
    "umbra_air_l": ("light", "dagger_hit"), "umbra_air_r": ("light", "dagger_hit"), "umbra_air_3": ("finisher", "dagger_hit_3"),
    "umbra_up": ("medium", "dagger_hit"), "umbra_dive": ("light", "dagger_hit"), "umbra_dash": ("medium", "dagger_hit"),
    "umbra_blink": ("special", "umbra_blink_hit"),
    "arcanum_bolt_l": ("light", "arcanum_impact"), "arcanum_bolt_r": ("light", "arcanum_impact"),
    "arcanum_air_l": ("light", "arcanum_impact"), "arcanum_air_r": ("light", "arcanum_impact"),
    "arcanum_down": ("light", "arcanum_impact"), "arcanum_fizzle": ("light", "arcanum_impact"),
    "arcanum_burst": ("special", "arcanum_sigil_burst"),
    "arcanum_beam": ("special", "arcanum_beam_hit"), "arcanum_beam_air": ("special", "arcanum_beam_hit"),
    "arcanum_beam_small": ("special", "arcanum_beam_hit"), "arcanum_beam_small_air": ("special", "arcanum_beam_hit"),
    "arcanum_beam_charge": ("special", "arcanum_beam_hit"), "arcanum_beam_charge_air": ("special", "arcanum_beam_hit"),
    "sagitta_quick": ("light", "bow_hit"), "sagitta_quick_air": ("light", "bow_hit"), "sagitta_heavy": ("medium", "bow_hit"),
    "sagitta_heavy_air": ("medium", "bow_hit"), "sagitta_down": ("light", "bow_hit"), "sagitta_backstep": ("light", "bow_hit"),
    "sagitta_draw": ("light", "bow_hit"), "sagitta_draw_air": ("light", "bow_hit"),
    "sagitta_plasma": ("special", "bow_plasma_charged"), "sagitta_plasma_air": ("special", "bow_plasma_charged"),
    "sagitta_plasma_small": ("special", "bow_plasma_charged"), "sagitta_plasma_small_air": ("special", "bow_plasma_charged"),
    "sagitta_laser": ("special", "bow_plasma_charged"), "sagitta_laser_air": ("special", "bow_plasma_charged"),
    "sagitta_charge": ("special", "bow_plasma_charged"), "sagitta_charge_air": ("special", "bow_plasma_charged"),
}
PARRY_IMPACT = ("parry", "parry_perfect")

# ---------------------------------------------------------------------------------------------------------------------------------
# Run 05 lane B: the three layers (V3_RUN_05.md rule 11). Arc = a pixelfx sheet in data/fx_catalog_arcs.json (the visible reach); the hit rects are
# the sheet's own opaque pixels on the active frames, grown 25% (data/arc_rects.json, written by tools/arcs/arc_rects.py); finisher = a nature
# sheet fired on the contact frame when the hero stands on the ground (M1); events = the sound table (B4): whoosh on the smear frame, hit on the
# contact frame (it plays when the blow connects).
ARCS = {"ferrum_slash_1": "arc_sword_slash", "ferrum_slash_2": "arc_sword_double", "ferrum_slash_3": "arc_sword_slash",
        "ferrum_air_slash": "arc_sword_slash", "ferrum_up_slash": "arc_sword_uppercut", "ferrum_pogo": "arc_sword_down"}
FINISHERS = {"ferrum_slash_3": "fin_thorns", "umbra_flurry_3": "fin_vine_whip"}  # B3: the ground finisher of the string (M1: only on the ground)
SOUND_ATTACKS = ("ferrum_slash_1", "ferrum_slash_2", "ferrum_slash_3", "ferrum_air_slash", "ferrum_up_slash", "ferrum_pogo", "ferrum_dash_slash")
# B4 (session 2): any attack the sound registry (data/attack_sounds.json, built by tools/sound/build_picks_s2.py) has ids for gets its event table:
# melee = whoosh_<id> on the smear frame + hit_<id> on the contact frame; a projectile / beam = cast_<id> on the release frame (its impact is the
# projectile's own proj_impact_<kind>). One rule, so a new pick never needs a code change.
_SND_P = HERE.parent / "attack_sounds.json"
SND_IDS = set(json.loads(_SND_P.read_text(encoding="utf-8")).get("sounds", {}).keys()) if _SND_P.exists() else set()
GROW = 0.25
_ARCS_CAT_P = HERE.parent / "fx_catalog_arcs.json"
_RECTS_P = HERE.parent / "arc_rects.json"
ARC_CAT = json.loads(_ARCS_CAT_P.read_text(encoding="utf-8")) if _ARCS_CAT_P.exists() else {}
ARC_RECTS = json.loads(_RECTS_P.read_text(encoding="utf-8")) if _RECTS_P.exists() else {}
STRIP = {"ferrum_slash_1": "slash_1", "ferrum_slash_2": "slash_2", "ferrum_slash_3": "slash_3", "ferrum_air_slash": "air_slash",
         "ferrum_up_slash": "up_slash", "ferrum_pogo": "pogo_slash"}


def arc_hit_rects(arc: str, arc_f: int, startup: int, active: int, origin: tuple[float, float], angle: float = 0.0) -> list | None:
    """One rect per active frame: the arc sheet's opaque-pixel box of the sheet frame shown on that tick (30 fps sheet on 60 Hz ticks), grown GROW,
    moved from the sheet pivot to the hero origin. An empty frame repeats the last good box. None when the sheet has no data yet."""
    e = ARC_RECTS.get(arc)
    if not e:
        return None
    angles = [float(a) for a in e["angles"]]
    row = min(angles, key=lambda a: abs(a - angle))
    key = str(int(row)) if float(row).is_integer() else str(row)
    boxes = (e.get("rects_front") or e["rects"]).get(key)  # the part of the arc in front of the hero (tools/arcs/arc_rects.py)
    if boxes is None:
        return None
    raw = []
    for i in range(active):
        sf = max(0, int((startup + i - arc_f) * float(e["fps"]) / 60.0))
        raw.append(boxes[sf] if sf < len(boxes) else None)
    first = next((b for b in raw if b), None)
    if first is None:
        return None
    out, last = [], first
    for b in raw:
        last = b or last
        x, y, w, h = last
        cx, cy = x + w / 2.0, y + h / 2.0
        gw, gh = math.ceil(w * (1 + GROW)), math.ceil(h * (1 + GROW))
        x0, y0 = round(cx - gw / 2.0 + origin[0]), round(cy - gh / 2.0 + origin[1])
        x1, y1 = x0 + gw, min(y0 + gh, 2)  # growing never reaches behind his body (x >= -4) or below the floor (y <= 2)
        x0 = max(x0, -4)
        out.append((x0, y0, x1 - x0, y1 - y0))
    return out


def layers(m: dict) -> None:
    """Adds the Run 05 layers to a sword move: arc_fx + arc_f + arc-derived hit rects (when the sheet and its data exist), finisher_fx, events."""
    mid = m["id"]
    arc = ARCS.get(mid, "")
    if arc and arc in ARC_CAT:
        m["arc_fx"] = arc
        e = ARC_RECTS.get(arc)
        if e:
            fps = float(e["fps"])
            hits = e.get("hit_frames") or [0]
            lead = int(round(hits[0] * 60.0 / fps))  # game frames from the arc's first frame to its strike
            m["arc_f"] = max(0, m["startup_f"] - lead)
            origin = spawn_chest(STRIP[mid], m["arc_f"]) if mid in STRIP else (0.0, CHEST_Y)
            rects = arc_hit_rects(arc, m["arc_f"], m["startup_f"], m["active_f"], origin)
            if rects:
                m["legacy_hit_rects"] = list(m["hit_rects"])  # ARCS OFF brings the old blade-sweep boxes back with the old slash sheet
                m["hit_rects"] = rects
                if mid == "ferrum_pogo":  # the bounce needs the box under the feet as well as the arc in front of them
                    m["hit_rects"] = [(min(-18, r[0]), min(-12, r[1]), max(r[0] + r[2], 20) - min(-18, r[0]), max(r[1] + r[3], 34) - min(-12, r[1])) for r in rects]
    if mid in FINISHERS:
        m["finisher_fx"] = FINISHERS[mid]
    if f"whoosh_{mid}" in SND_IDS and f"hit_{mid}" in SND_IDS:
        m["events"] = [{"frame": max(0, m["startup_f"] - 1), "sound": f"whoosh_{mid}", "db": 0.0},
                       {"frame": m["startup_f"], "sound": f"hit_{mid}", "db": 0.0}]
    elif f"cast_{mid}" in SND_IDS and int(m.get("release_f", -1)) >= 0:
        m["events"] = [{"frame": int(m["release_f"]), "sound": f"cast_{mid}", "db": 0.0}]


def impact(m: dict) -> None:
    if m["id"] in IMPACT:
        m["impact_tier"], m["hit_recipe"] = IMPACT[m["id"]]
    else:
        assert m.get("input_kind") in ("parry", "parry_catch"), f"{m['id']}: no impact tier in IMPACT"
        m["impact_tier"], m["hit_recipe"] = PARRY_IMPACT


def write(m: dict) -> None:
    lines = ['[gd_resource type="Resource" script_class="AttackData" load_steps=2 format=3]', "",
             '[ext_resource type="Script" path="res://game/combat/attack_data.gd" id="1_attack"]', "", "[resource]",
             'script = ExtResource("1_attack")']
    unknown = set(m) - set(ORDER)
    assert not unknown, unknown
    for k in ORDER:
        if k in m:
            lines.append(f"{k} = {fmt(k, m[k])}")
    (HERE / f"{m['id']}.tres").write_bytes(("\n".join(lines) + "\n").encode("utf-8"))


def momentum_rule(m: dict) -> None:
    """Day 01, GG 10:50: no attack moves the hero backwards or stops his momentum. The only motion modes left are "free"
    (the player's own run, air and jump control) and "hang" (the small air stall of the first 2 air attacks per jump, which
    GG likes); no lunge, no stop, no hop, no recoil kick."""
    mode = m.get("move_mode", "free")
    assert mode in ("free", "hang"), (m["id"], mode)
    for k in ("move_speed_px_s", "hop_px_s", "recoil_px_s"):
        assert float(m.get(k, 0.0)) == 0.0, (m["id"], k, m[k])


if __name__ == "__main__":
    for mv in MOVES:
        momentum_rule(mv)
        impact(mv)
        layers(mv)
        write(mv)
        print("wrote", mv["id"])
