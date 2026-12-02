#!/usr/bin/env python3
"""r7b_attacks: Run 07 lane B. Points the Arcanum attack rows at the full-body magic clips and re-times the casts (fast first).

    python -I tools/r7b_attacks.py

Writes data/attacks/arcanum_<id>_pl.tres: the full-body TWIN of each Arcanum row (the Run 05 contract: HeroCombat plays `<id>_pl` while the PixelLab body is on, F2 BODY > HERO BODY NEW;
the base row keeps its Run 06 numbers and its `sprite_anim` names for the pixelfx rig body and for ATTACK BODY OLD). A twin is the base row with `sprite_anim` = `body_clip` = the clip,
`body_holds` = the clip's holds and `layer` full (a re-run rewrites the twins only; the base rows are never touched).

Bolt (ground and air, both hands): the shot leaves on tick 5 (frame 4), 15 ticks in all (startup 4 + active 1 + recovery 10); the dash cancels from frame 7 (release + 3 ticks,
dash_cancel_from_f); the next bolt (a press or a held button) starts on frame 14, as before: Run 06's review rule "mashing is not faster than holding" (tests/combat_review_test)
and the 15 f cadence that the Arcanum DPS is balanced on (combat_arcanum_test) stay. To get the brief's "cancel from release + 3" for the next bolt, the jump and the parry too, set
cancel_from_f = 7 and cancel_all = true on the four bolt rows (and change those two tests): mashing is then a bolt every 8 ticks. The 8-tick press buffer is Feel.buffer_f.
body_holds = the clip's holds (they sum to the move).
"""
from __future__ import annotations

import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ATT = ROOT / "data" / "attacks"
CLIPS = ROOT / "data" / "anim" / "hero_pl"


def holds_of(clip: str) -> list[int]:
    return json.loads((CLIPS / f"{clip}.json").read_text(encoding="utf-8"))["holds"]


def arr(v: list[int]) -> str:
    return "PackedInt32Array(" + ", ".join(str(x) for x in v) + ")"


def set_field(text: str, key: str, value: str) -> str:
    line = f"{key} = {value}"
    pat = re.compile(rf"^{re.escape(key)} = .*$", re.M)
    if pat.search(text):
        return pat.sub(lambda m: line, text, count=1)
    return text.rstrip("\n") + "\n" + line + "\n"


def sn(v: str) -> str:
    return f'&"{v}"'


BOLT = dict(startup_f=4, active_f=1, recovery_f=10, release_f=4, cancel_from_f=14, dash_cancel_from_f=7, repeat_from_f=14, sfx_f=4, fx_spawn_f=4)
BOLT_TOTAL = 15

ROWS: dict[str, dict] = {
    "arcanum_bolt_r": dict(BOLT, body_clip="magic_cast_r"),
    "arcanum_bolt_l": dict(BOLT, body_clip="magic_cast_l"),
    "arcanum_air_r": dict(BOLT, body_clip="magic_cast_r"),
    "arcanum_air_l": dict(BOLT, body_clip="magic_cast_l"),
    "arcanum_down": dict(startup_f=4, active_f=1, recovery_f=10, release_f=4, dash_cancel_from_f=7, sfx_f=4, fx_spawn_f=4, body_clip="magic_cast_r_down"),
    "arcanum_beam": dict(body_clip="magic_beam_fire"),
    "arcanum_beam_air": dict(body_clip="magic_beam_fire"),
    "arcanum_beam_small": dict(body_clip="magic_beam_small"),
    "arcanum_beam_small_air": dict(body_clip="magic_beam_small"),
    "arcanum_beam_charge": dict(body_clip="magic_beam_charge"),
    "arcanum_beam_charge_air": dict(body_clip="magic_beam_charge"),
    "arcanum_burst": dict(body_clip="magic_cast_two"),
}
CASTS = {"arcanum_bolt_r", "arcanum_bolt_l", "arcanum_air_r", "arcanum_air_l"}


def main() -> None:
    for rid, f in ROWS.items():
        base = (ATT / f"{rid}.tres").read_text(encoding="utf-8")
        t = base
        f = dict(f)
        clip = f.pop("body_clip")
        holds = holds_of(clip)
        for k, v in f.items():
            t = set_field(t, k, str(v))
        total = sum(int(re.search(rf"^{k} = (\d+)$", t, re.M).group(1)) for k in ("startup_f", "active_f", "recovery_f"))
        assert sum(holds) == total, f"{rid}: clip {clip} holds {holds} = {sum(holds)} but the move is {total} ticks"
        if "release_f" in f:
            t = set_field(t, "drawing_map", arr([0] * total))
            t = re.sub(r'("frame": )\d+(,\s*"sound": &"cast_)', lambda m: m.group(1) + str(f["release_f"]) + m.group(2), t)
        t = set_field(t, "id", sn(f"{rid}_pl"))
        t = set_field(t, "source", '"Run 07 lane B: the full-body twin of %s (F2 BODY > HERO BODY NEW, ATTACK BODY NEW): clip %s, one drawing per tick, %d ticks from the holds %s."' % (rid, clip, total, holds))
        t = set_field(t, "sprite_anim", sn(clip))
        t = set_field(t, "body_clip", sn(clip))
        t = set_field(t, "body_holds", arr(holds))
        t = set_field(t, "layer", sn("full"))
        if rid in CASTS:
            t = set_field(t, "run_speed_mult", "0.7")
        (ATT / f"{rid}_pl.tres").write_bytes(t.encode("utf-8"))
        print(f"{rid}_pl: {clip} holds {holds} = {total} ticks")


if __name__ == "__main__":
    main()
