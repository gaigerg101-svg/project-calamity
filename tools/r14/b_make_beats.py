#!/usr/bin/env python3
"""Run 14 lane B: writes the camera-kit sampler beats and the finale's transition beats (FINALE.md 15.3) into data/beats/.

  python -I tools/r14/b_make_beats.py        (from the repo root; rewrites the files listed below, nothing else)

Short step spelling used here: [op, {args}].
"""
from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "data" / "beats"


def S(op: str, **kw: object) -> dict:
    d: dict = {"op": op}
    d.update(kw)
    return d


def W(f: int) -> dict:
    return S("wait", f=f)


def beat(id_: str, kind: str, label: str, desc: str, steps: list, **kw: object) -> None:
    d: dict = {"id": id_, "kind": kind, "label": label, "desc": desc, "cooldown": kw.pop("cooldown", 300)}
    d.update(kw)
    d["steps"] = steps
    (OUT / f"{id_}.json").write_text(json.dumps(d, indent=1) + "\n", encoding="utf-8", newline="\n")


def patch(id_: str, fn) -> None:
    p = OUT / f"{id_}.json"
    d = json.loads(p.read_text(encoding="utf-8"))
    fn(d)
    p.write_text(json.dumps(d, indent=1) + "\n", encoding="utf-8", newline="\n")


def main() -> None:
    # ------------------------------------------------------------ the camera kit, one sampler beat per piece (F2 BEATS rows "KIT: ...")
    beat("kit_shake_blow", "scene", "KIT: SHAKE, A BLOW FROM THE LEFT", "trauma shake: a blow from the left kicks the view right, then it rattles and dies",
         [S("freeze", f=3), S("trauma", profile="heavy", dir=[1, 0]), W(40)], cooldown=120)
    beat("kit_shake_quake", "scene", "KIT: SHAKE, THE GROUND BREAKS", "trauma shake at the cap, mostly up and down, a long decay",
         [S("trauma", profile="quake"), W(56)], cooldown=120)
    beat("kit_impact", "scene", "KIT: IMPACT FRAME", "3 ticks: bright shapes white, fighters solid with a dark outline, the scene kept",
         [S("freeze", f=4), S("impact", f=3), S("trauma", profile="light", dir=[1, 0]), W(24)], cooldown=120)
    beat("kit_letterbox", "scene", "KIT: LETTERBOX", "bars slide in over 12 ticks, hold, slide out",
         [S("letterbox", px=28, in_f=12), W(50), S("letterbox", px=0, in_f=12), W(12)], cooldown=120)
    beat("kit_pan_hold_cut", "scene", "KIT: PAN, HOLD, CUT, SNAP BACK", "an eased pan ahead of him, a held frame, a hard cut behind and up, the snap back",
         [S("letterbox", px=20, in_f=8), S("pan", target="hero", dx=170, dy=-30, f=36), W(36), W(24), S("cut", target="hero", dx=-150, dy=-50), W(24),
          S("snap"), S("letterbox", px=0, in_f=8), W(10)], cooldown=120)
    beat("kit_dual_frame", "scene", "KIT: TWO-TARGET FRAME", "the view holds him and the boss both on screen and keeps them there",
         [S("frame2", target="boss", f=90, in_f=20), W(90), S("pan", target="home", f=14), W(14)], cooldown=120)
    beat("kit_slow", "scene", "KIT: SLOW MOTION", "time at 0.35 for 24 ticks (the tick rate drops with it), then back",
         [S("vignette", f=40), S("slow", scale=0.35, f=24), W(24), W(16)], cooldown=120)
    beat("kit_smash", "scene", "KIT: INSTANT 2X", "an instant integer 2x on him, held 24, instant back",
         [S("smash", target="hero", dy=-24), W(24), S("unsmash"), W(12)], cooldown=120)
    beat("kit_ring", "scene", "KIT: SHOCKWAVE RING", "a ring that pushes the picture outward by whole pixels, with a burst of shake",
         [S("freeze", f=3), S("impact", f=2), W(2), S("ring", target="hero"), S("trauma", profile="burst", dir=[1, 0]), W(40)], cooldown=120)
    beat("kit_vignette", "scene", "KIT: VIGNETTE PULSE", "dithered ink closes on the edges at once and opens in 4 steps",
         [S("vignette", f=48), W(52)], cooldown=120)
    beat("kit_cloud", "scene", "KIT: CLOUD BANK CUT", "a pale cloud bank rises, covers the frame for 8 ticks (a cut hides in it), tears open",
         [S("cloud", rise=14, hold=8, open=18), W(40)], cooldown=120)

    # ------------------------------------------------------------ T1: entering the Chamber (fin_enter = finale_intro)
    beat("finale_intro", "scene", "FINALE: ENTERING THE CHAMBER", "the door seals, the hall darkens, the shaft of light travels to her, she turns",
         [S("control", on=False), S("letterbox", px=28, in_f=12), S("cue", id="cut"), W(12),
          S("hook", id="fin_door_seal"), S("trauma", profile="door", dir=[0, 1]), S("mark", name="door"), W(18),
          S("mark", name="dark"), S("vignette", f=110), S("dip", db=-12, f=110), W(40),
          S("hook", id="fin_shaft_open"), S("mark", name="shaft"), W(60),
          S("hook", id="fin_organ_low"), S("mark", name="on_her"), W(40),
          S("hook", id="fin_wings_open"), S("mark", name="turn"), S("smash", target="boss", dy=0, alone_ok=True), W(24),
          S("unsmash"), S("mark", name="light_up"), S("card", text="DESIRE", f=150), W(15),
          S("letterbox", px=0, in_f=12), W(12), S("cue", id="p1_calm"), S("control", on=True)],
         short=[S("control", on=False), S("letterbox", px=28, in_f=8), S("mark", name="door"), S("mark", name="dark"), S("mark", name="shaft"),
                S("mark", name="on_her"), W(24), S("mark", name="turn"), S("smash", target="boss", dy=0, alone_ok=True), W(24), S("unsmash"),
                S("mark", name="light_up"), S("letterbox", px=0, in_f=10), W(10), S("cue", id="p1_calm"), S("control", on=True)],
         later="short", cooldown=600)

    # ------------------------------------------------------------ T2: through the wall (fin_wall = finale_t1). Marks kept: thrown. New: crack, break, flood, wide.
    beat("finale_t1", "scene", "FINALE: THROUGH THE WALL", "the last parry: freeze, an impact frame, her face, she goes through the wall, cold light floods in, a held beat, a cut wider",
         [S("control", on=False), S("letterbox", px=28, in_f=6), S("freeze", f=8), S("rings", target="boss", dy=0, fx="beat_rings"), S("cue", id="cut"), W(8),
          S("hook", id="fin_wall_crack"), S("freeze", f=4), S("impact", f=4), S("mark", name="crack"), W(4),
          S("smash", target="boss", dy=0, with_hero=True), S("slow", scale=0.25, f=8), W(8),
          S("unsmash"), S("mark", name="thrown"), S("follow", target="boss", f=44, dy=-40, free=True), W(8),  # Run 15: she tumbles to the wall ...
          S("mark", name="wall"), S("trauma", profile="burst", toward="boss"), S("ring", target="boss", dy=-30), S("hook", id="fin_wall_burst"), W(8),  # ... it breaks on contact
          S("trauma", profile="light", toward="boss"), S("hook", id="fin_wind_in"), S("mark", name="flood"), W(10), S("ring", target="boss", dy=0), W(10),
          S("letterbox", px=0, in_f=12), S("cue", id="swell_1"), W(12),
          S("mark", name="wide"), S("control", on=True), S("pan", target="home", f=30, ease="out"), W(30)],
         ends_fight=True, cooldown=600)

    # ------------------------------------------------------------ T3: the Ledge revealed (new)
    beat("fin_ledge_reveal", "scene", "FINALE: THE LEDGE REVEALED", "the towers rise behind the balustrade, lightning in the clouds, she lands, the clouds part",
         [S("control", on=False), S("letterbox", px=28, in_f=10),
          S("mark", name="reveal"), S("pan", target="hero", dx=110, dy=-80, f=50, free=True), W(50),
          S("mark", name="lightning"), W(6), S("hook", id="fin_thunder_far"),
          S("mark", name="descend"), S("frame2", target="boss", f=64, in_f=30), W(34),
          S("trauma", profile="land", dir=[0, 1]), S("ring", target="boss", dy=0), S("hook", id="fin_land_heavy"), S("mark", name="landed"), W(14),
          S("cue", id="swell_1_open"), S("mark", name="clouds_part"), W(16),
          S("letterbox", px=0, in_f=12), S("pan", target="home", f=12), S("card", text="THE LEDGE", f=120), W(12), S("control", on=True)],
         later="none", ends_fight=True, cooldown=600)

    # ------------------------------------------------------------ T4: over the edge (fin_over = finale_t2). Marks kept: break, drop, black. New: tip.
    # Run 15: data/beats/finale_t2.json is hand-authored now (no rings, no cloud card, the cloud_in / cloud_out marks): do not regenerate T4 from here.
    beat("finale_t2", "scene", "FINALE: OVER THE EDGE", "the hook bites, her hand on the line, the wings break, the ledge goes, slow motion as the view drops past the edge, the cut hides in a cloud bank",
         [S("control", on=False), S("letterbox", px=32, in_f=6), S("freeze", f=6), S("rings", target="boss", dy=0, fx="beat_rings"), S("hook", id="fin_hook_bite"),
          S("cue", id="cut"), W(6),
          S("smash", target="boss", dy=0, with_hero=True), W(24),
          S("unsmash"), S("trauma", profile="heavy", toward="boss"), S("hook", id="fin_wings_break"), S("impact", f=2), W(14),
          S("mark", name="break"), S("trauma", profile="quake"), S("hook", id="fin_ledge_break"), W(26),
          S("mark", name="drop"), S("mark", name="tip"), S("slow", scale=0.35, f=30),
          S("follow", target="hero", f=30, dy=44), W(10),
          S("hook", id="fin_cloud_rush"), S("cloud", rise=6, hold=3, open=8), W(7),
          S("mark", name="black"), S("snap"), W(10),
          S("cue", id="fall_theme"), S("letterbox", px=0, in_f=8), W(8), S("control", on=True)],
         ends_fight=True, cooldown=600)

    # ------------------------------------------------------------ T5: the ground and the choice (fin_ground = fall_ground_close, fin_choice = finale_freeze)
    beat("fall_ground_close", "stinger", "THE GROUND IS CLOSE", "the wind cuts out in the last 300 m; the edges close a little",
         [S("dip", db=-30, f=300), S("mark", name="ground"), S("hook", id="fin_wind_out")], cooldown=900)
    beat("finale_freeze", "scene", "FINALE: THE CHOICE", "the dive connects: freeze, an impact frame, a ring, then everything stops: her eye, his hand, the 2x",
         [S("control", on=False), S("hook", id="fin_impact_final"), S("freeze", f=10), S("trauma", profile="heavy", toward="boss"), W(10),
          S("impact", f=3), S("ring", target="hero"), W(3),
          S("letterbox", px=40, in_f=6), S("cue", id="cut"), S("dip", db=-60, f=240), S("hook", id="fin_choice_tone"),
          S("panel", id="her_eye", f=22), W(22), S("panel", id="his_hand", f=22), W(22),
          S("smash", target="hero", dy=18), S("control", on=True)],
         keep=["letterbox", "smash"], leads_into=["finale_kill", "finale_spare"], ends_fight=True, cooldown=600)

    def kill(d: dict) -> None:
        out = []
        for s in d["steps"]:
            if s["op"] == "silhouette":
                out.append(S("impact", f=3))
            elif s["op"] == "shake":
                out += [S("trauma", profile="burst", toward="boss"), S("ring", target="hero"), S("hook", id="fin_last_blow")]
            else:
                out.append(s)
        d["steps"] = out
    patch("finale_kill", kill)

    def lightning(d: dict) -> None:
        # FINALE.md 15.3: lightning lights the sky layer only (lane A draws it on the mark); no white screen
        d["desc"] = "lightning inside the clouds: a mark for the sky layer, a far thunder hook; the screen never whitens"
        d["steps"] = [S("mark", name="lightning"), S("hook", id="fin_thunder_far")]
    patch("finale_lightning", lightning)

    (ROOT / "data" / "beat_aliases.json").write_text(json.dumps({
        "_doc": "Run 14 lane B: alias -> beat id (data/beats/<id>.json). The storyboards' names (FINALE.md 15.3); Beats answers with the name it was asked by.",
        "fin_enter": "finale_intro", "fin_wall": "finale_t1", "fin_over": "finale_t2", "fin_ground": "fall_ground_close", "fin_choice": "finale_freeze",
        "fin_kill": "finale_kill", "fin_spare": "finale_spare"}, indent=1) + "\n", encoding="utf-8", newline="\n")
    print("beats written")


if __name__ == "__main__":
    main()
