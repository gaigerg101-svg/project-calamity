#!/usr/bin/env python3
"""sword_floor: keep the sword layer's blade tip out of the floor on GROUND drawings (Run 08 B4, from the lead's visual audit).

The sword layer draws the blade from `"sword": [{frame, x, y, angle, front}]` in data/anim/hero_pl/<clip>.json (angle 0 = forward, clockwise,
90 = straight down; the blade tip is 44 px from the hand). On a ground clip the tip of a drawing must not sit more than 4 px under the anchor
(the feet): such a drawing gets its angle lowered in 11.25 degree steps (the sheet's angles) towards 0 until the tip is at most 2 px under.
Only `angle` changes. Not touched:
  * air clips (`air` in the name), `sword_down*`, pogo clips;
  * wind-up drawings pointing back (angle over 90, e.g. sword_hit2 f0 at 135);
  * any drawing shown between the tick before the arc starts and the last active tick of an attack whose arc is BAKED from the keys
    (tools/pixellab/arc_follow.py SPECS): changing those would move the blade away from its baked arc. They are listed instead.

    python -I tools/pixellab/sword_floor.py          # report only
    python -I tools/pixellab/sword_floor.py --write  # change the JSONs

Writers of the sword keys (tools/pixellab/sword_socket.py, tools/r7b_clips.py, tools/r7b_specials.py) overwrite these angles when they re-run:
run this tool again after any of them (sword_socket.py calls it itself).
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
CLIPS = ROOT / "data" / "anim" / "hero_pl"
BLADE_LEN = 44.0
TRIGGER_PX = 4.0   # a tip more than this under the feet is fixed
TARGET_PX = 2.0    # ... until it is at most this under
STEP = 11.25

sys.path.insert(0, str(Path(__file__).resolve().parent))


def is_ground(clip: str) -> bool:
    return "air" not in clip and not clip.startswith("sword_down") and "pogo" not in clip


def under(key: dict, anchor_y: float, angle: float | None = None) -> float:
    a = float(key["angle"]) if angle is None else angle
    return float(key["y"]) + BLADE_LEN * math.sin(math.radians(a)) - anchor_y


def arc_locked() -> dict[str, set[int]]:
    """clip -> the drawings an arc is baked from (shown from the tick before arc_f up to the last active tick)."""
    import arc_follow as af  # noqa: E402  (same folder)
    out: dict[str, set[int]] = {}
    for spec in af.SPECS.values():
        if not (CLIPS / f"{spec['clip']}.json").exists():
            continue
        mi = af.move_info(spec)
        arc_f = mi["startup"] - 1
        end_active = mi["startup"] + mi["active"] - 1
        ticks = range(max(0, arc_f - 1), min(end_active, mi["total"] - 1) + 1)
        out.setdefault(spec["clip"], set()).update(mi["dmap"][t] for t in ticks)
    return out


def fix_info(clip: str, info: dict, locked: set[int]) -> tuple[list[tuple], list[tuple]]:
    """Lowers the angles in `info` in place. Returns (changed [(frame, old, new, under_before, under_after)], skipped [(frame, angle, under, why)])."""
    changed, skipped = [], []
    if not is_ground(clip):
        return changed, skipped
    ay = float(info["anchor"][1])
    for k in info.get("sword", []):
        u = under(k, ay)
        if u <= TRIGGER_PX:
            continue
        a = float(k["angle"])
        if a > 90.0:
            skipped.append((k["frame"], a, round(u, 1), "wind-up pointing back"))
            continue
        if int(k["frame"]) in locked:
            skipped.append((k["frame"], a, round(u, 1), "arc baked from it"))
            continue
        new = a
        while new > 0.0 and under(k, ay, new) > TARGET_PX:
            new = round(new - STEP, 2)
        new = max(new, 0.0)
        k["angle"] = new
        changed.append((k["frame"], a, new, round(u, 1), round(under(k, ay), 1)))
    return changed, skipped


def run(write: bool) -> int:
    locked = arc_locked()
    n_ch = n_sk = 0
    for p in sorted(CLIPS.glob("*.json")):
        clip = p.stem
        info = json.loads(p.read_text(encoding="utf-8"))
        if not info.get("sword"):
            continue
        changed, skipped = fix_info(clip, info, locked.get(clip, set()))
        for f, a, b, u0, u1 in changed:
            print(f"  change {clip} f{f}: {a} -> {b} deg (tip {u0} -> {u1} px under the feet)")
        for f, a, u, why in skipped:
            print(f"  skip   {clip} f{f}: {a} deg, tip {u} px under ({why})")
        n_ch += len(changed)
        n_sk += len(skipped)
        if write and changed:
            p.write_text(json.dumps(info, indent=1), encoding="utf-8")
    print(f"sword_floor: {n_ch} drawing(s) {'changed' if write else 'to change'}, {n_sk} skipped")
    return 0


if __name__ == "__main__":
    sys.exit(run("--write" in sys.argv))
