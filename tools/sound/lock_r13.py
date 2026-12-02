#!/usr/bin/env python3
"""Run 13 Step 0 (GG, 11 Nov): "Lock all the movement and attack sounds right now."

Add-only: writes new entries into data/gg_locks.json "sounds" and never touches an entry that is already there.
Locks every hero movement and attack sound not locked yet: the rest of data/attack_sounds.json, the live hero events of
data/sfx_map.json, and the hero cues in SoundCues.EVENTS (game/components/sound_cues.gd).
"""
from __future__ import annotations
import json, re, sys
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from gg_locks_check import find_audio, sha1, parse_cue_layers  # noqa: E402

WHY = "GG, 11 Nov (Run 13 brief): \"Lock all the movement and attack sounds right now. I don't want them changed, even by accident.\""
EVENTS = ["mana_empty", "bow_release", "arrow_hit", "bow_charged_release", "hit_light", "hit_heavy", "hit_crit"]
CUES = ["parry_gold", "parry_late", "special_ferrum", "special_arcanum", "special_sagitta", "special_umbra", "ferrum_hit_1", "ferrum_hit_2",
        "ferrum_hit_3_finisher", "dagger_hit", "dagger_hit_3", "arcanum_impact", "bow_hit", "ferrum_dash_slash_hit", "bow_plasma_charged",
        "arcanum_sigil_burst", "arcanum_beam_hit", "umbra_blink_hit", "hero_hurt"]

def hashes(layers: list) -> dict:
    out = {}
    for l in layers:
        for stem in l["files"]:
            p = find_audio(stem)
            if p is None:
                print("  no file for", stem)
                continue
            out[stem] = sha1(p)
    return out

def main() -> int:
    path = ROOT / "data/gg_locks.json"
    locks = json.loads(path.read_text(encoding="utf-8"))
    sounds = locks["sounds"]
    before = {k: json.dumps(v, sort_keys=True) for k, v in sounds.items()}
    reg = json.loads((ROOT / "data/attack_sounds.json").read_text(encoding="utf-8"))["sounds"]
    sm = json.loads((ROOT / "data/sfx_map.json").read_text(encoding="utf-8"))
    added = 0
    redirected = {str(o) for e in sm["events"].values() for o in (e.get("replaces", []) or [])}
    for sid, e in reg.items():
        if sid in sounds or sid in redirected:  # a redirected id never plays: its event (hit_light, ...) is what is locked
            continue
        layers = [{"files": list(l.get("files", [])), "db": float(l.get("db", 0.0))} for l in e.get("layers", [])]
        t = sm.get("trims", {}).get(sid)
        v = {"layers": layers, "sha1": hashes(layers)}
        if isinstance(t, dict):
            v["trim_db"] = float(t.get("db", 0.0))
        sounds[sid] = {"value": v, "date": "2026-11-11", "why": WHY}
        added += 1
    for sid in EVENTS:
        if sid in sounds:
            continue
        layers = [{"files": list(l.get("files", [])), "db": float(l.get("db", 0.0))} for l in sm["events"][sid].get("layers", [])]
        t = sm.get("trims", {}).get(sid)
        v = {"source": "sfx_map", "layers": layers, "sha1": hashes(layers)}
        if isinstance(t, dict):
            v["trim_db"] = float(t.get("db", 0.0))
        sounds[sid] = {"value": v, "date": "2026-11-11", "why": WHY}
        added += 1
    src = (ROOT / "game/components/sound_cues.gd").read_text(encoding="utf-8")
    for sid in CUES:
        if sid in sounds:
            continue
        layers = parse_cue_layers(src, sid)
        assert layers, sid
        sounds[sid] = {"value": {"source": "sound_cues", "layers": layers, "sha1": hashes(layers)}, "date": "2026-11-11", "why": WHY}
        added += 1
    for k, v in before.items():
        assert json.dumps(sounds[k], sort_keys=True) == v, k
    path.write_text(json.dumps(locks, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
    print("added", added, "total", len([k for k in sounds if not k.startswith("_")]))
    return 0

if __name__ == "__main__":
    sys.exit(main())
