#!/usr/bin/env python3
"""Run 19 lane B, STEP0 (the form fix): Desire's three forms, tagged per clip.

GG (Run 18 playtest): "the tall form shows up again in the Cloister after the transformation". Each clip of the shared atlas
(assets/bosses/desire_r15/desire.json) gets one form tag in data/bosses/desire_forms.json:
  tall        the upright floating form of the Hall (p1_*) and look C's floating hovers (idle, drift, stalk, turn ...)
  transition  the transformation itself (p1_transform) and its crash out of the window (t_crash)
  monster     the Hunger after the transformation (the crawl, the crouch, its Cloister attacks, the landing, the rise, the edge)
  winged      the Fall (p3_*)
`tall_only` lists the drawings that belong to tall clips and to no monster / winged clip: DesireVisual never shows one of them while
its form lock is monster or winged (it shows the locked form's own drawing of that moment instead).
Also (idempotent): adds m_idle (the Hunger's crouch, breathing: its th_* drawings) and m_hurt (a flinch into the crouch), and ends
rise_hunger and lunge_recover on the crouch key instead of look C's floating hover (drawing 164).
No new pixels, no PixelLab.
"""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ATLAS = ROOT / "assets/bosses/desire_r15/desire.json"
OUT = ROOT / "data/bosses/desire_forms.json"

TALL_EXTRA = ["shed_windup", "shed_strike", "rain_windup", "rain_strike", "grasp_windup", "scythe_windup",  # Run 19: upright winged drawings (lane A's phase-2 casts)
              "idle", "drift", "calamity_idle", "fall_idle", "stalk", "turn", "turn_away", "intro_back_idle", "intro_turn", "talk",
              "veil_out", "veil_in", "hurt", "parried_reel", "tumble", "lance_point", "reach_windup", "reach_strike", "reach_recover",
              "fan_windup", "fan_release", "fan_recover", "pillar_windup", "pillar_release", "pillar_recover", "throw_windup",
              "throw_release", "slash_windup", "slash_cut", "gale_beat", "sun_windup", "shard_gather", "vanish", "appear", "tele", "fan",
              "pillars", "stop_in", "stop_hold", "stop_out", "withdraw", "calamity_throw", "calamity_slash", "three_gifts", "last_gift",
              "gift_lean_1", "gift_lean_2", "gift_lean_3", "last_gift_draw", "last_gift_strike", "embrace_windup", "last_gift_windup",
              "volley_windup", "volley_strike", "volley_recover", "lance_windup", "lance_strike", "lance_recover", "tempest_windup",
              "tempest_strike", "tempest_recover", "hurl_windup", "hurl_strike", "hurl_recover", "shards_windup", "shards_strike",
              "shards_recover", "grab_windup", "grab_strike", "grab_recover", "grab_coil", "grab_rush", "grab", "clash", "dive_bomb",
              "final_pose", "catch", "dive_hang", "dive_rise", "dive_stuck", "sweep_windup", "sweep_cut", "swoop_strike", "feast_windup"]
MONSTER = ["m_idle", "m_hurt", "m_windup", "m_strike", "crawl", "crawl_fast", "leap", "stalk_wall", "stalk_under", "rake_windup", "rake_strike", "rake_recover",
           "rake_back_windup", "rake_back_strike", "rake_back_recover", "scythe_strike", "scythe_recover",
           "scythe_back_windup", "grasp_strike", "grasp_recover", "stoop_windup", "stoop_strike", "stoop_recover",
           "rain_recover", "shed_recover", "clutch_windup", "clutch_strike",
           "clutch_recover", "clutch_hold", "lunge_windup", "lunge_strike", "lunge_recover", "lunge_feint_out", "stagger_open", "broken",
           "downed", "rise_hunger", "crash_skid", "feast_crash", "spent_edge", "drag_pull", "hand_close_line", "hooked_in", "hooked_drag",
           "c3_grab", "c3_haul", "evade_hop", "stage_break", "blown_back", "tumble_out", "spent_tumble", "fall_back", "swoop_coil",
           "swoop_coil_low", "swoop_coil_high"]
TRANSITION = ["p1_transform", "t_crash"]
UPRIGHT_IN_MONSTER = ["r16_tw_scycut8_3", "r16_tw_scyout8_4", "r16_tw_scyout8_5", "r16_tw_scyout8_6", "r16_fanrec2",
                      "r16_tw_stoopin_4", "r16_tw_stoopin_5", "r16_tw_stoopin_3", "r16_tw_stoopin_6"]
CROUCH = 753  # r16_th_key: the Hunger's crouch, arms to the floor (the transformation ends on it)


def main() -> None:
    d = json.loads(ATLAS.read_text(encoding="utf-8"))
    an = d["animations"]
    names = d["frame_names"]
    idx = {n: i for i, n in enumerate(names)}
    assert names[CROUCH] == "r16_th_key", names[CROUCH]
    th = [idx[n] for n in ("r16_th_key", "r16_th_keyb", "r16_th_r1", "r16_th_l1", "r16_th_r2")]
    # m_idle: the crouch breathing, 10 ticks a drawing, back and forth (no drawing over 12)
    seq = [th[0], th[1], th[2], th[1], th[0], th[3], th[4], th[3]]
    m = [f for f in seq for _ in range(10)]
    an["m_idle"] = {"first": th[0], "count": len(set(seq)), "tick_to_frame": m, "loop": True, "ticks": len(m),
                    "source": "R19 B (tools/r19b/forms.py): the Hunger's crouch breathing, from the transformation's th_* drawings", "r16": {}}
    # m_hurt: a flinch down into the stagger crouch and back up to the crouch key
    st = [idx["r16_tw_stagh_2"], idx["r16_tw_stagh_3"]]
    h = [st[0]] * 3 + [st[1]] * 4 + [th[1]] * 3 + [th[0]] * 4
    # m_windup / m_strike: the Hunger's own wind-up and release for lane A's phase-2 casts (their look C clips are upright winged drawings):
    # it rears on its crouch (the crouch key, then the unfold's last burst drawings: arms spread, head thrust), then strikes from the
    # unfold's reaching key. Lengths are loops / long holds: a MoveRunner asks for any tick and gets the drawing of that moment.
    tu = [idx[n] for n in ("r19_tu_3", "r19_tu_4", "r19_tu_5")] if "r19_tu_5" in idx else [th[1], th[2], th[3]]
    w = [th[0]] * 6 + [th[1]] * 6 + [tu[0]] * 6 + [tu[1]] * 6 + [tu[2]] * 8 + [tu[1]] * 6
    an["m_windup"] = {"first": th[0], "count": 5, "tick_to_frame": w, "loop": True, "ticks": len(w),
                      "source": "R19 B (tools/r19b/forms.py): the Hunger rears on its crouch (phase-2 casts)", "r16": {}}
    sk = [idx["r16_tu_key"]] * 8 + [tu[2]] * 6 + [idx["r16_tu_key"]] * 8 + [th[0]] * 8
    an["m_strike"] = {"first": sk[0], "count": 3, "tick_to_frame": sk, "loop": False, "ticks": len(sk),
                      "source": "R19 B (tools/r19b/forms.py): the Hunger's release from its crouch (phase-2 casts)", "r16": {}}
    an["m_hurt"] = {"first": st[0], "count": 4, "tick_to_frame": h, "loop": False, "ticks": len(h),
                    "source": "R19 B (tools/r19b/forms.py): the Hunger flinches into its stagger crouch", "r16": {}}
    for clip in ("rise_hunger", "lunge_recover"):
        t2f = an[clip]["tick_to_frame"]
        an[clip]["tick_to_frame"] = [CROUCH if f == 164 else f for f in t2f]
    ATLAS.write_bytes(json.dumps(d, indent=1).encode("utf-8"))

    forms = {}
    for k in an:
        if k in TRANSITION:
            forms[k] = "transition"
        elif k.startswith("p3_"):
            forms[k] = "winged"
        elif k.startswith("p1_") or k in TALL_EXTRA:
            forms[k] = "tall"
        elif k in MONSTER:
            forms[k] = "monster"
        else:
            forms[k] = "untagged"
    draw = lambda form: {f for k, v in an.items() if forms[k] == form for f in v["tick_to_frame"]}
    tall_only = sorted(draw("tall") - draw("monster") - draw("winged") - draw("transition"))
    # Run 19 B (the lead's final walk, e3b6ba5b spots overlap_02 / _05: in the Cloister it stood UPRIGHT with its wings up during the Scythe
    # and the Stoop): look C's upright drawings inside phase-2 clips are swapped under the monster lock like the tall-only ones
    upright = [idx[n] for n in UPRIGHT_IN_MONSTER if n in idx]
    tall_only = sorted(set(tall_only) | set(upright))
    untagged = sorted(k for k, v in forms.items() if v == "untagged")
    OUT.write_bytes(json.dumps({
        "_about": "Run 19 B: Desire's form per clip (tools/r19b/forms.py). After the transformation only monster (the Cloister) and winged "
                  "(the Fall) clips play; the tall form only in the Hall. tall_only: drawings never shown under a monster / winged lock.",
        "forms": forms, "tall_only": tall_only, "upright_in_monster": sorted(upright),
        "swap_monster": {"shed_windup": "m_windup", "rain_windup": "m_windup", "grasp_windup": "m_windup", "scythe_windup": "m_windup",
                         "shed_strike": "m_strike", "rain_strike": "m_strike", "idle": "m_idle", "drift": "m_idle", "calamity_idle": "m_idle", "fall_idle": "m_idle", "stalk": "crawl",
                         "turn": "m_idle", "turn_away": "m_idle", "hurt": "m_hurt", "parried_reel": "m_hurt", "p1_idle": "m_idle",
                         "p1_drift": "m_idle", "p1_hurt": "m_hurt", "p1_stagger": "stagger_open", "*": "m_idle"},
        "swap_winged": {"idle": "p3_glide", "drift": "p3_glide", "fall_idle": "p3_glide", "hurt": "p3_hurt", "parried_reel": "p3_hurt",
                        "p1_hurt": "p3_hurt", "p1_stagger": "p3_stagger", "*": "p3_glide"},
    }, indent=1).encode("utf-8"))
    print("forms:", {f: sum(1 for v in forms.values() if v == f) for f in set(forms.values())}, "tall_only drawings:", len(tall_only))
    print("untagged:", untagged)


if __name__ == "__main__":
    main()
