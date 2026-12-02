#!/usr/bin/env python3
"""r7_timing: Run 07 lane A rule 3 (fast first) written into the sword AttackData files.

    python -I tools/pixellab/r7_timing.py        # idempotent. Order after a rebuild: make_attacks.py, make_twin.py, set_layers.py, sword_socket.py, r7_timing.py

Reads the clip JSON (holds = the Run 07 timing of tools/pixellab/recipes/r7_sword_plan.json, written by sword_socket.py) and sets, on the `_pl` twin of each Ferrum
melee move: startup_f / active_f / recovery_f, drawing_map + body_holds, cancel_from_f = dash_cancel_from_f = startup_f + 3 (contact + 3 ticks), cancel_all (the jump and
the parry also cancel from there), the sound events (whoosh on the smear frame = startup_f - 1, hit on the contact frame = startup_f), arc_f (the smear), run_speed_mult
0.7, arc_follow. Hit 3 is the heavy steel hit: no thorns finisher, the crit impact, its held string repeats from the cancel frame. The base (rig body) rows are NOT touched (lane B owns the thorns switch). Tick 1 = frame 0, so the blow lands on tick startup_f + 1.
"""
from __future__ import annotations

import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
ATT = ROOT / "data" / "attacks"
CLIPS = ROOT / "data" / "anim" / "hero_pl"
PLAN = ROOT / "tools" / "pixellab" / "recipes" / "r7_sword_plan.json"

# attack id (the _pl twin), the clip, the base (rig) move, what else
ROWS = {
    "ferrum_slash_1_pl": dict(clip="sword_hit1", base="ferrum_slash_1", cancel_next=True),
    "ferrum_slash_2_pl": dict(clip="sword_hit2", base="ferrum_slash_2", cancel_next=True),
    "ferrum_slash_3_pl": dict(clip="sword_hit3", base="ferrum_slash_3", heavy=True),
    "ferrum_air_slash_pl": dict(clip="sword_air", base="ferrum_air_slash"),
    "ferrum_up_slash_pl": dict(clip="sword_up", base="ferrum_up_slash"),
}


def set_field(text: str, key: str, literal: str) -> str:
    line = f"{key} = {literal}"
    pat = re.compile(rf"^{re.escape(key)} = .*$", re.M)
    if pat.search(text):
        return pat.sub(lambda _m: line, text, count=1)
    return text.rstrip("\n") + "\n" + line + "\n"


def get_int(text: str, key: str, default: int = -1) -> int:
    m = re.search(rf"^{re.escape(key)} = (-?\d+)$", text, re.M)
    return int(m.group(1)) if m else default


def set_events(text: str, whoosh_f: int, hit_f: int) -> str:
    m = re.search(r"^events = Array\[Dictionary\]\(\[(.*)\]\)$", text, re.M | re.S)
    if not m:
        return text
    body = m.group(1)
    frames = iter([whoosh_f, hit_f])
    new = re.sub(r'"frame": \d+', lambda _m: f'"frame": {next(frames)}', body, count=2)
    return text[:m.start(1)] + new + text[m.end(1):]


def packed(vals: list[int]) -> str:
    return "PackedInt32Array(" + ", ".join(str(v) for v in vals) + ")"


def retime(aid: str, row: dict, plan: dict) -> None:
    path = ATT / f"{aid}.tres"
    t = path.read_text(encoding="utf-8")
    info = json.loads((CLIPS / f"{row['clip']}.json").read_text(encoding="utf-8"))
    holds = info["holds"]
    startup, active = int(plan["startup"]), int(plan["active"])
    total = sum(holds)
    recovery = total - startup - active
    assert recovery > 0, aid
    dmap = [i for i, h in enumerate(holds) for _ in range(h)]
    cancel = startup + 3
    t = set_field(t, "startup_f", str(startup))
    t = set_field(t, "active_f", str(active))
    t = set_field(t, "recovery_f", str(recovery))
    t = set_field(t, "cancel_from_f", str(cancel))
    t = set_field(t, "dash_cancel_from_f", str(cancel))
    t = set_field(t, "cancel_all", "true")
    t = set_field(t, "run_speed_mult", "0.7")
    t = set_field(t, "drawing_map", packed(dmap))
    t = set_field(t, "body_holds", packed(holds))
    t = set_field(t, "arc_f", str(startup - 1))
    t = set_events(t, startup - 1, startup)
    if row.get("heavy"):
        t = set_field(t, "finisher_fx", '&""')
        t = set_field(t, "crit", "true")
        t = set_field(t, "repeat_from_f", str(cancel))
    # the hit boxes follow the arc's pixels on the active frames (HeroCombat); the placeholder rects must cover `active` frames
    m = re.search(r"^hit_rects = Array\[Rect2\]\(\[(.*)\]\)$", t, re.M)
    if m:
        rects = re.findall(r"Rect2\([^)]*\)", m.group(1))
        if rects:
            rects = (rects * active)[:active]
            t = set_field(t, "hit_rects", "Array[Rect2]([" + ", ".join(rects) + "])")
    src = re.search(r'^source = "(.*)"$', t, re.M)
    if src and "Run 07 A" not in src.group(1):
        t = set_field(t, "source", '"' + src.group(1) + f' | Run 07 A rule 3: {startup}/{active}/{recovery} = {total} f, the blow lands on tick {startup + 1}, cancels from f{cancel}"')
    path.write_text(t, encoding="utf-8", newline="\n")
    print(f"{aid}: startup {startup} (contact tick {startup + 1}), active {active}, recovery {recovery}, cancel f{cancel}, {total} f")


def base_row(row: dict, plan: dict) -> None:
    path = ATT / f"{row['base']}.tres"
    if not path.exists():
        return
    t = path.read_text(encoding="utf-8")
    startup = get_int(t, "startup_f", 3)
    cancel = startup + 3
    t = set_field(t, "cancel_from_f", str(cancel))  # cancel_all needs the window; a move with no next_id has no chain, only the cancels
    t = set_field(t, "dash_cancel_from_f", str(cancel))
    t = set_field(t, "cancel_all", "true")
    if row.get("heavy"):
        t = set_field(t, "finisher_fx", '&""')
        t = set_field(t, "crit", "true")
        t = set_field(t, "repeat_from_f", str(cancel))
    path.write_text(t, encoding="utf-8", newline="\n")


def main() -> int:
    plan = json.loads(PLAN.read_text(encoding="utf-8"))["clips"]
    for aid, row in ROWS.items():
        retime(aid, row, plan[row["clip"]])
        # the base (rig body) rows are left as they were: the rig is the OLD body (F2 BODY > HERO BODY NEW off) and GG plays the PixelLab twins. base_row() is kept for a later pass.
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
