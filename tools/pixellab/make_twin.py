#!/usr/bin/env python3
"""make_twin: write data/attacks/<base>_pl.tres, the PixelLab-body twin of a Ferrum ground hit (Run 05 contract), from the clip's holds.

    python -I tools/pixellab/make_twin.py [hit1|hit2|hit3 ...]    (default: all; also air, up, down)

Frame plan comes from data/anim/hero_pl/<clip>.json (holds in 60 Hz frames): startup = every frame before the contact drawing, active =
the contact + follow-through drawings, recovery = the rest. body_holds sum = startup + active + recovery. The arc (lane B's fx id) starts on the
smear drawing's first frame; the sound events use the BASE attack's ids (`whoosh_<base>` on the smear frame, -8 dB; `hit_<base>` on the contact
frame), like lane B's event tables. Hit boxes: the twin's own rects are a placeholder; with `arc_fx` set HeroCombat takes the arc sheet's own
pixels (ArcRects) for startup_f/active_f of THIS twin. Damage, hit-stop, knockback and recipe are copied from the base move (see HITS).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent

HITS: dict[str, dict] = {
    "hit1": dict(base="ferrum_slash_1", clip="sword_hit1", next_id="ferrum_slash_2", arc="arc_sword_slash", damage=3, hitstop=2, impact="light",
                 kb="Vector2(140, -50)", swing_dir=1, recipe="ferrum_hit_1", chain=True,
                 plan="9 anticipation, 2 smear (arc + whoosh), contact + 2 follow, 3 follow, 9 recovery easing out"),
    "hit2": dict(base="ferrum_slash_2", clip="sword_hit2", next_id="ferrum_slash_3", arc="arc_sword_double", damage=3, hitstop=2, impact="medium",
                 kb="Vector2(140, -70)", swing_dir=-1, recipe="ferrum_hit_2", chain=True,
                 plan="6 low anticipation, 2 smear (blade forward, arc + whoosh), contact with the blade raised, 3 follow, 9 recovery lowering the blade"),
    "hit3": dict(base="ferrum_slash_3", clip="sword_hit3", next_id="", arc="arc_sword_slash", damage=3, hitstop=3, impact="finisher",
                 kb="Vector2(260, -120)", swing_dir=1, recipe="ferrum_hit_3_finisher", chain=False, finisher="fin_thorns", spark="hit_spark",
                 plan="13 heavy anticipation (blade raised behind, held), 2 smear, contact in the crouch (thorns fire here), 8 follow, 10 recovery rising"),
    # A-s2, GG's order: air hit, up slash, down-air. Built from the same drawings as hits 1-3 (new clips with their own holds); the air ones float above the feet line.
    "air": dict(base="ferrum_air_slash", clip="sword_air", next_id="", arc="arc_sword_slash", damage=2, hitstop=2, impact="light", kb="Vector2(110, -40)", swing_dir=1,
                recipe="ferrum_hit_1", chain=False, situation="air", input_kind="attack", plan="hit 1 drawings floating 6 px: 5 anticipation, contact 2 + 1, 12 recovery"),
    "up": dict(base="ferrum_up_slash", clip="sword_up", next_id="", arc="arc_sword_uppercut", damage=3, hitstop=2, impact="medium", kb="Vector2(30, -260)", swing_dir=-1,
               recipe="ferrum_hit_2", chain=False, situation="any", input_kind="up_attack", plan="hit 2 drawings: 5 anticipation, smear 1, blade up 2 + 2, 14 recovery"),
    "down": dict(base="ferrum_pogo", clip="sword_down", next_id="", arc="arc_sword_down", damage=2, hitstop=1, impact="light", kb="Vector2(0, 60)", swing_dir=1,
                 recipe="ferrum_hit_1", chain=False, situation="air", input_kind="down_attack", pogo=True, fallback="fall", plan="hit 3 crouch drawings floating 8 px: 2 anticipation, smear 1, contact 4 + 4, 6 recovery"),
}


def build(key: str) -> str:
    h = HITS[key]
    info = json.loads((ROOT / "data/anim/hero_pl" / f"{h['clip']}.json").read_text(encoding="utf-8"))
    names = [d["name"] for d in info["drawings"]]
    holds = info["holds"]
    starts = [sum(holds[:i]) for i in range(len(holds))]
    i_smear, i_contact, i_rec = names.index("smear"), names.index("contact"), names.index("recover_a")
    startup = starts[i_contact]
    active = starts[i_rec] - startup
    recovery = sum(holds) - startup - active
    arc_f = starts[i_smear]
    dmap = [i for i, hh in enumerate(holds) for _ in range(hh)]
    total = startup + active + recovery
    assert total == sum(holds)
    rect = "Rect2(0, -64, 60, 42)"  # placeholder: the blade's reach at chest height; with arc_fx set the arc sheet's own pixels are used instead
    base = h["base"]
    lines = [
        '[gd_resource type="Resource" script_class="AttackData" load_steps=2 format=3]', "",
        '[ext_resource type="Script" path="res://game/combat/attack_data.gd" id="1_attack"]', "",
        "[resource]", 'script = ExtResource("1_attack")', f'id = &"{base}_pl"',
        f'source = "Run 05 lane A: the PixelLab-body twin of {base} (F2 BODY > HERO BODY NEW). {startup}/{active}/{recovery} = {total} f from the drawing holds {holds}: {h["plan"]}"',
        'type = &"ferrum"', f'input_kind = &"{h.get("input_kind", "attack")}"', f'situation = &"{h.get("situation", "ground")}"',
    ]
    if h["next_id"]:
        lines.append(f'next_id = &"{h["next_id"]}"')
    lines += [f"startup_f = {startup}", f"active_f = {active}", f"recovery_f = {recovery}"]
    if h["chain"]:
        lines += [f"cancel_from_f = {total - 5}"]
    if not h.get("pogo"):
        lines += [f"dash_cancel_from_f = {startup + active}"]
    lines += [f'damage = {h["damage"]}', f'hitstop_tier = {h["hitstop"]}', f'impact_tier = &"{h["impact"]}"',
              f'knockback_px_s = {h["kb"]}', f'hit_rects = Array[Rect2]([{", ".join([rect] * active)}])'] + ([] if h.get("pogo") else ['move_mode = &"free"']) + (['pogo = true'] if h.get("pogo") else [])
    lines += [f'sprite_anim = &"{h["clip"]}"', f'fallback_anim = &"{h.get("fallback", "land")}"', f'drawing_map = PackedInt32Array({", ".join(str(i) for i in dmap)})',
              'swing_kind = &"slash"', f'swing_dir = {h["swing_dir"]}', 'grip_mode = &"one_hand"', 'fx_socket = &"chest"']
    if h.get("spark"):
        lines.append(f'spark_fx_id = &"{h["spark"]}"')
    lines += [f'events = Array[Dictionary]([{{"frame": {arc_f}, "sound": &"whoosh_{base}", "db": -8.0}}, {{"frame": {startup}, "sound": &"hit_{base}"}}])',
              f'arc_fx = &"{h["arc"]}"', f"arc_f = {arc_f}"]
    if h.get("finisher"):
        lines.append(f'finisher_fx = &"{h["finisher"]}"')
    lines += [f'body_clip = &"{h["clip"]}"', f'body_holds = PackedInt32Array({", ".join(str(x) for x in holds)})', f'hit_recipe = &"{h["recipe"]}"', ""]
    (ROOT / f"data/attacks/{base}_pl.tres").write_text("\n".join(lines), encoding="utf-8")
    return f"{base}_pl.tres: startup {startup} active {active} recovery {recovery} total {total}; arc/whoosh at f{arc_f}, contact f{startup}"


if __name__ == "__main__":
    for k in (sys.argv[1:] or list(HITS)):
        print(build(k))
