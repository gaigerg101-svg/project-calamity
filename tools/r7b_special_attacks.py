#!/usr/bin/env python3
"""r7b_special_attacks: Run 07 lane B (B2). Writes data/attacks/special/*.tres: the full-body TWINS of the skill-tree specials (the right-click alternates of data/attacks/alt/, lane C's) and the
moves a held special releases into.

    python -I tools/r7b_special_attacks.py

A twin `<alt id>_pl.tres` is the alternate with its pixelfx look (data/alt_fx_r6b.json, lane B's Run 06 overlay) and the Run 07 body: `sprite_anim` = `body_clip` = the clip, `body_holds` =
the clip's holds, `layer` full. HeroCombat resolves an alternate to its twin while the PixelLab body is on (HeroCombat.resolve, Run 05 contract), so the old alternates in data/attacks/alt/
keep playing on the pixelfx rig body. This file is the ONLY source of the specials' frame data; tick = frame + 1.

Sword specials (tick table in docs/reports/run07/B-s2.md):
  Spin Slash      blow tick 5, active 4 (both sides), 22 ticks, cancel from tick 8
  Reaper          blow tick 6, active 3, 22 ticks, cancel from tick 9; long reach, pulls what it hits toward him
  Charged Cleave  hold the right button: 26 ticks to full; released: blow on tick 3, active 3, 22 ticks (tap = light chop, full charge = heavy chop with the shock sheet)
"""
from __future__ import annotations

import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ALT = ROOT / "data" / "attacks" / "alt"
OUT = ROOT / "data" / "attacks" / "special"
CLIPS = ROOT / "data" / "anim" / "hero_pl"
ALT_FX = json.loads((ROOT / "data" / "alt_fx_r6b.json").read_text(encoding="utf-8"))


def holds_of(clip: str) -> list[int]:
    return json.loads((CLIPS / f"{clip}.json").read_text(encoding="utf-8"))["holds"]


def arr(v: list[int]) -> str:
    return "PackedInt32Array(" + ", ".join(str(x) for x in v) + ")"


def sn(v: str) -> str:
    return f'&"{v}"'


def set_field(text: str, key: str, value: str) -> str:
    line = f"{key} = {value}"
    pat = re.compile(rf"^{re.escape(key)} = .*$", re.M)
    if pat.search(text):
        return pat.sub(lambda m: line, text, count=1)
    return text.rstrip("\n") + "\n" + line + "\n"


def rects(v: list[tuple[float, float, float, float]]) -> str:
    return "Array[Rect2]([" + ", ".join("Rect2(%g, %g, %g, %g)" % r for r in v) + "])"


def events(rows: list[tuple[int, str, bool]]) -> str:
    out = []
    for frame, sound, on_hit in rows:
        out.append('{\n"db": 0.0,\n"frame": %d,\n%s"sound": &"%s"\n}' % (frame, '"on_hit": true,\n' if on_hit else "", sound))
    return "Array[Dictionary]([" + ", ".join(out) + "])"


def fx_rows(alt_id: str) -> dict:
    return ALT_FX.get(alt_id, {})


# id (of the alternate or the new move) -> spec. base = the alt file the text starts from; clip = the body clip.
ROWS: dict[str, dict] = {
    "ferrum_spin_slash": dict(
        base="ferrum_spin_slash", clip="sword_spin", startup_f=4, active_f=4, recovery_f=14, dash_cancel_from_f=7, cancel_all=True,
        damage=3, hitstop_tier=2, impact_tier="medium", knockback="Vector2(240, -90)",
        rects=[(-62, -52, 124, 52)] * 4, fx_id="alt_spin_slash", fx_offset="Vector2(0, 0)", fx_spawn_f=0,
        events=[(3, "alt_spin_whoosh", False), (4, "alt_spin_hit", True)],
        note="Spin Slash: a full turn; the blade is in front on ticks 5-6 and behind on 7-8, the box covers both sides (radial knock-back). Blow tick 5, active 4, 22 ticks",
    ),
    "ferrum_reaper": dict(
        base="ferrum_reaper", clip="sword_reap", startup_f=5, active_f=3, recovery_f=14, dash_cancel_from_f=8, cancel_all=True,
        damage=5, hitstop_tier=2, impact_tier="medium", knockback="Vector2(-170, -50)",
        rects=[(-2, -54, 100, 58), (2, -56, 108, 60), (0, -52, 98, 56)], fx_id="alt_scythe_reap", fx_offset="Vector2(0, 0)", fx_spawn_f=3,
        events=[(4, "alt_reaper_whoosh", False), (5, "alt_reaper_hit", True)],
        note="Reaper: one long low sweep, 100 px of reach; what it hits is dragged toward him (negative knock-back). Blow tick 6, active 3, 22 ticks",
    ),
    # the charge: held on the last drawing while the right button is down; released it becomes the tap or the full chop
    "ferrum_charged_cleave": dict(
        base="ferrum_charged_cleave", clip="sword_cleave_charge", startup_f=26, active_f=1, recovery_f=3, dash_cancel_from_f=0, cancel_all=False,
        damage=0, rects=[], hold_f=25, hold_min_f=6, hold_quick_id="ferrum_cleave_tap", hold_full_id="ferrum_cleave_full",
        fx_id="", events=[(0, "alt_cleave_whoosh", False)],
        note="Charged Cleave, the charge: hold the right button (26 ticks to full, 6 at least). Released early it is the light chop, at full charge the heavy one",
    ),
    "ferrum_cleave_tap": dict(
        base="ferrum_charged_cleave", clip="sword_cleave_hit", startup_f=2, active_f=3, recovery_f=17, dash_cancel_from_f=5, cancel_all=True, new_id=True,
        damage=4, hitstop_tier=2, impact_tier="medium", knockback="Vector2(240, -90)",
        rects=[(8, -56, 78, 58), (10, -58, 84, 60), (8, -52, 74, 54)], fx_id="ferrum_arc_dash", fx_offset="Vector2(8, 0)", fx_spawn_f=0,
        events=[(1, "alt_cleave_whoosh", False), (2, "hit_ferrum_dash_slash", True)],
        note="Charged Cleave released early: a quick chop, blow on tick 3, active 3, 22 ticks",
    ),
    "ferrum_cleave_full": dict(
        base="ferrum_charged_cleave", clip="sword_cleave_hit", startup_f=2, active_f=3, recovery_f=17, dash_cancel_from_f=5, cancel_all=True, new_id=True,
        damage=9, hitstop_tier=3, impact_tier="heavy", knockback="Vector2(380, -140)",
        rects=[(8, -62, 100, 66), (10, -64, 108, 68), (8, -58, 96, 62)], fx_id="alt_heavy_cleave", fx_offset="Vector2(14, 0)", fx_spawn_f=0,
        events=[(1, "alt_cleave_whoosh", False), (2, "alt_cleave_slam", True)],
        note="Charged Cleave at full charge: the heavy chop with the shock sheet, blow on tick 3, active 3, 22 ticks",
    ),
}

# ---- magic specials: the cast clip + the effect timing of the pixelfx sheets (30 fps = 2 ticks per sheet frame) ----
NONE = (0, 0, 0, 0)  # a gap in the box list: the box goes off and comes on again, so every wave hits again (Hitbox.activate re-arms after a deactivate)
PILLAR = [(80 - (36 + 5 * i) / 2.0, -150, 36 + 5 * i, 156) for i in range(8)]
ROWS.update({
    "arcanum_rune_pillar": dict(
        base="arcanum_rune_pillar", clip="magic_pillar", startup_f=18, active_f=8, recovery_f=10, dash_cancel_from_f=26, cancel_all=False,
        damage=5, hitstop_tier=2, impact_tier="special", knockback="Vector2(30, -330)", rects=PILLAR, fx_id="alt_rune_pillar", fx_offset="Vector2(72, 26)", fx_spawn_f=2, radial=False,
        events=[(2, "alt_rune_circle", False), (18, "alt_rune_pillar", False)],
        note="Rune Pillar: he kneels and slams the palm down, a rune circle blooms under the cursor (up to 220 px away, 80 ahead without a mouse) and the pillar erupts on tick 19 for 8 ticks, throwing bodies up. 36 ticks",
    ),
    "arcanum_starfall": dict(
        base="arcanum_starfall", clip="magic_starfall", startup_f=12, active_f=17, recovery_f=7, dash_cancel_from_f=26, cancel_all=False,
        damage=3, hitstop_tier=2, impact_tier="special", knockback="Vector2(60, -150)",
        rects=[(10, -110, 120, 116)] * 3 + [NONE] * 3 + [(10, -110, 120, 116)] * 3 + [NONE] * 5 + [(10, -110, 120, 116)] * 3, fx_id="alt_starfall", fx_offset="Vector2(70, 26)", fx_spawn_f=0, radial=False,
        events=[(0, "alt_star_cast", False), (12, "alt_star_land", False), (18, "alt_star_land", False), (26, "alt_star_land", False)],
        note="Starfall: both arms to the sky; stars land on an area 70 px ahead on ticks 13, 19 and 27, each wave hits again. 36 ticks",
    ),
    "arcanum_void_orb": dict(
        base="arcanum_void_orb", clip="magic_void", startup_f=8, active_f=22, recovery_f=12, dash_cancel_from_f=30, cancel_all=False,
        damage=2, hitstop_tier=1, impact_tier="special", knockback="Vector2(-210, -40)",
        rects=[(14, -80, 92, 100)] * 2 + [NONE] * 4 + [(14, -80, 92, 100)] * 2 + [NONE] * 4 + [(14, -80, 92, 100)] * 2 + [NONE] * 4 + [(14, -80, 92, 100)] * 2 + [NONE] * 2,
        fx_id="alt_void_orb", fx_offset="Vector2(56, 62)", fx_spawn_f=6, radial=False,
        events=[(6, "alt_void_cast", False)],
        note="Void Orb: both hands push a slow dark orb out (it appears on tick 9); four pulls, each drags what is in it back toward him. 42 ticks",
    ),
})


def make(rid: str, r: dict, twin: bool) -> str:
    t = (ALT / f"{r['base']}.tres").read_text(encoding="utf-8")
    clip = r["clip"]
    holds = holds_of(clip)
    total = r["startup_f"] + r["active_f"] + r["recovery_f"]
    assert sum(holds) == total or r.get("hold_f") is not None and sum(holds) >= r["hold_f"], f"{rid}: clip {clip} holds {holds} = {sum(holds)} but the move is {total} ticks"
    if r.get("hold_f") is not None and sum(holds) < total:
        holds = holds[:-1] + [holds[-1] + total - sum(holds)]
    pid = f"{rid}_pl" if twin else rid
    for k in ("startup_f", "active_f", "recovery_f", "dash_cancel_from_f", "damage"):
        if k in r:
            t = set_field(t, k, str(r[k]))
    t = set_field(t, "cancel_from_f", "-1")
    t = set_field(t, "id", sn(pid))
    t = set_field(t, "source", '"Run 07 lane B (B2, tools/r7b_special_attacks.py): %s"' % r["note"].replace('"', "'"))
    if "hitstop_tier" in r:
        t = set_field(t, "hitstop_tier", str(r["hitstop_tier"]))
        t = set_field(t, "impact_tier", sn(r["impact_tier"]))
        t = set_field(t, "knockback_px_s", r["knockback"])
    if "rects" in r:
        t = set_field(t, "hit_rects", rects(r["rects"]))
    if "radial" in r:
        t = set_field(t, "radial", "true" if r["radial"] else "false")
        t = set_field(t, "push_px", "0")
    if r.get("new_id"):
        t = set_field(t, "alt_of", sn(""))
    t = set_field(t, "fx_id", sn(r["fx_id"]))
    t = set_field(t, "fx_socket", sn("chest"))
    if "fx_offset" in r:
        t = set_field(t, "fx_offset", r["fx_offset"])
        t = set_field(t, "fx_offset_note", '"the sheet\'s pivot sits on the chest; the offset puts it where the move was drawn"')
    if "fx_spawn_f" in r:
        t = set_field(t, "fx_spawn_f", str(r["fx_spawn_f"]))
    t = set_field(t, "events", events(r["events"]))
    t = set_field(t, "drawing_map", arr([0] * total))
    t = set_field(t, "fallback_anim", sn("idle"))
    if r.get("hold_f") is not None:
        t = set_field(t, "hold_f", str(r["hold_f"]))
        t = set_field(t, "hold_min_f", str(r["hold_min_f"]))
        t = set_field(t, "hold_quick_id", sn(r["hold_quick_id"]))
        t = set_field(t, "hold_full_id", sn(r["hold_full_id"]))
    if twin:
        t = set_field(t, "sprite_anim", sn(clip))
        t = set_field(t, "body_clip", sn(clip))
        t = set_field(t, "body_holds", arr(holds))
        t = set_field(t, "layer", sn("full"))
        t = set_field(t, "plant", "true" if r.get("plant") else "false")
        t = set_field(t, "cancel_all", "true" if r.get("cancel_all") else "false")
    return t


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for rid, r in ROWS.items():
        t = make(rid, r, True)
        (OUT / f"{rid}_pl.tres").write_bytes(t.encode("utf-8"))
        print(f"{rid}_pl: {r['clip']} {r['startup_f']}+{r['active_f']}+{r['recovery_f']} = {r['startup_f'] + r['active_f'] + r['recovery_f']} ticks")
        if r.get("new_id"):  # the base row of a move the held special releases into (the pixelfx rig body plays this one; HeroCombat loads it into `attacks`)
            b = make(rid, r, False)
            b = set_field(b, "sprite_anim", sn("dash_slash"))
            b = set_field(b, "fallback_anim", sn("land"))
            (OUT / f"{rid}.tres").write_bytes(b.encode("utf-8"))


if __name__ == "__main__":
    main()
