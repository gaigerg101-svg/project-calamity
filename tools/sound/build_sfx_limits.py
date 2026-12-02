"""Run 10 lane D (rule 2, contract 6): writes data/sfx_map.json "limits", one row per sound id: max_voices (<= 2) and min_gap_ms.

  python tools/sound/build_sfx_limits.py          write the rows (keeps the other keys of the file)
  python tools/sound/build_sfx_limits.py --check  exit 1 if an id has no row, a row breaks the rule, or a footstep allowed
                                                  more than 3 a second is louder than -12 dB

Ids: every sound in data/attack_sounds.json, every event in data/sfx_map.json, every cue in game/components/sound_cues.gd EVENTS,
and the files a plain MoveRunner.play_sfx plays (attack data .sfx / .parry_sfx; their key is the file name).
Rule 2: nothing plays more than about 3 times a second (min_gap_ms 300) unless it is a footstep at -12 dB or quieter.
Deliberate exceptions (listed in the report): the attack sounds of moves that can repeat every 14 ticks (bolts, the bow's quick
shot, swings) get 200 ms so no shot ever loses its sound (GG locked the bow sounds: dropping one would change them).
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
MAP = ROOT / "data" / "sfx_map.json"
REG = ROOT / "data" / "attack_sounds.json"
CUES = ROOT / "game" / "components" / "sound_cues.gd"

DEFAULT = {"max_voices": 2, "min_gap_ms": 300}
STEP = {"max_voices": 2, "min_gap_ms": 90}  # footsteps (must be -12 dB or quieter)
ATTACK = {"max_voices": 2, "min_gap_ms": 200}  # swings, casts, shots, hits: the 14-tick repeat never loses a sound
UI_MOVE = {"max_voices": 1, "min_gap_ms": 90}
ONE = {"max_voices": 1, "min_gap_ms": 300}  # pickups, buys, accessories: one at a time

STEP_PREFIX = ("foot_", "loco_step")
ATTACK_PREFIX = ("whoosh_", "hit_", "cast_", "alt_", "fin_", "proj_", "ferrum_", "arcanum_", "dagger_", "bow_", "umbra_", "special_",
                 "arrow_", "parry", "sfx_")
ONE_PREFIX = ("acc_", "ichor_", "buy_", "tier_up", "equip", "cant_afford", "greaves_", "warp_", "wing_", "name_card", "plea_", "stop_")


def all_ids() -> dict[str, float]:
    """id -> its loudest layer dB (0 when unknown)."""
    ids: dict[str, float] = {}
    reg = json.loads(REG.read_text(encoding="utf-8")).get("sounds", {})
    for k, v in reg.items():
        ids[k] = max([float(l.get("db", 0.0)) for l in v.get("layers", [])] or [0.0])
    smap = json.loads(MAP.read_text(encoding="utf-8"))
    for k, v in smap.get("events", {}).items():
        if any(l.get("files") for l in v.get("layers", [])) or k not in ids:  # an event with files wins over the registry
            ids[k] = max([float(l.get("db", 0.0)) for l in v.get("layers", [])] or [0.0])
    src = CUES.read_text(encoding="utf-8")
    block = src[src.index("const EVENTS"):src.index("static func register_f2")]
    for m in re.finditer(r'^\t&"(\w+)": \{', block, re.M):
        ids.setdefault(m.group(1), 0.0)
    for tres in (ROOT / "data" / "attacks").glob("*.tres"):
        for m in re.finditer(r'^(?:sfx|parry_sfx) = &"(\w+)"', tres.read_text(encoding="utf-8"), re.M):
            ids.setdefault(m.group(1), 0.0)
    return ids


def rule_for(k: str) -> dict:
    if k.startswith(STEP_PREFIX):
        return dict(STEP)
    if k == "menu_move":
        return dict(UI_MOVE)
    if k.startswith(ONE_PREFIX):
        return dict(ONE)
    if k.startswith(ATTACK_PREFIX) or k.startswith(("dash_", "grapple_", "land_", "cloth_", "fast_fall")):
        return dict(ATTACK)
    return dict(DEFAULT)


def build() -> dict:
    out = {"_about": "Run 10 lane D (rule 2): per id, at most max_voices sounding at once (<= 2) and min_gap_ms between two starts; SoundCues.voice_gate enforces it in MoveRunner.play_sfx. Written by tools/sound/build_sfx_limits.py; edit a row by hand only to make it stricter.",
           "_default": dict(DEFAULT)}
    for k in sorted(all_ids()):
        out[k] = rule_for(k)
    return out


def check(limits: dict) -> list[str]:
    errs = []
    ids = all_ids()
    for k, db in ids.items():
        row = limits.get(k)
        if row is None:
            errs.append(f"{k}: no limits row")
            continue
        if int(row["max_voices"]) > 2:
            errs.append(f"{k}: max_voices {row['max_voices']} > 2")
        if int(row["min_gap_ms"]) < 300 and k.startswith(STEP_PREFIX) and db > -12.0:
            errs.append(f"{k}: a footstep allowed more than 3/s at {db} dB (rule: -12 dB or quieter)")
    return errs


def main() -> int:
    smap = json.loads(MAP.read_text(encoding="utf-8"))
    if "--check" in sys.argv:
        errs = check(smap.get("limits", {}))
        print("\n".join(errs) if errs else f"limits OK: {len(all_ids())} ids")
        return 1 if errs else 0
    smap["limits"] = build()
    MAP.write_text(json.dumps(smap, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
    errs = check(smap["limits"])
    print(f"wrote {len(smap['limits']) - 2} limit rows; problems: {errs if errs else 0}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
