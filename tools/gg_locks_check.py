#!/usr/bin/env python3
"""gg_locks_check: fails when a sound GG approved by ear has changed (Run 10 rule 1).

data/gg_locks.json "sounds" holds, per locked id: the files it plays (bare names), each layer's dB, and the sha1 of every
file's bytes. This check fails (exit 1) when:
  * data/attack_sounds.json no longer gives that id the same layers (files, dB);
  * data/sfx_map.json sends the id to another event ("replaces" lists it), or defines an event with the same id;
  * a locked file's bytes changed (sha1) or the file is gone.
A new sound may still be added as a layer on a NEW event; this check only guards the locked ids.

  python tools/gg_locks_check.py            check (exit 0 = all locks hold)
  python tools/gg_locks_check.py --print    print what is locked
"""
from __future__ import annotations

import hashlib
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def sha1(p: Path) -> str:
    return hashlib.sha1(p.read_bytes()).hexdigest()


_AUDIO: dict[str, Path] = {}


def find_audio(stem: str) -> Path | None:
    """Run 13: one walk of audio/ per process (a walk per stem took minutes with 167 locks). .wav wins over .ogg over .mp3, as before."""
    if not _AUDIO:
        for ext in (".mp3", ".ogg", ".wav"):
            for p in sorted((ROOT / "audio").rglob("*" + ext), reverse=True):
                _AUDIO[p.stem] = p
    return _AUDIO.get(stem)


def parse_cue_layers(src: str, sid: str) -> list[dict]:
    """Run 13: the layers of one SoundCues.EVENTS entry, read from the text of game/components/sound_cues.gd."""
    m = re.search(r'&"' + re.escape(sid) + r'":\s*\{(.*?)"layers":\s*\[(.*?)\],?\s*(?:"unless"[^\n]*\s*)?\},', src, re.S)
    if m is None:
        return []
    return [{"files": [a], "db": float(b), "pitch": float(c)} for a, b, c in
            re.findall(r'\{"id":\s*&"([^"]+)",\s*"db":\s*(-?[\d.]+),\s*"pitch":\s*(-?[\d.]+)\}', m.group(2))]


def check(root: Path = ROOT) -> list[str]:
    locks = json.loads((root / "data/gg_locks.json").read_text(encoding="utf-8"))
    sounds: dict = locks.get("sounds", {})
    reg: dict = json.loads((root / "data/attack_sounds.json").read_text(encoding="utf-8")).get("sounds", {})
    smap: dict = json.loads((root / "data/sfx_map.json").read_text(encoding="utf-8")).get("events", {})
    redirected = {}
    for ev, e in smap.items():
        for old in e.get("replaces", []) or []:
            redirected[str(old)] = ev
    trims: dict = json.loads((root / "data/sfx_map.json").read_text(encoding="utf-8")).get("trims", {})
    errs: list[str] = []
    for sid, lock in sounds.items():
        if sid.startswith("_"):
            continue
        want = lock["value"]
        t = trims.get(sid)
        got_trim = float(t.get("db", 0.0)) if isinstance(t, dict) else 0.0
        if abs(got_trim - float(want.get("trim_db", 0.0))) > 1e-6:  # Run 11: the loudness trim GG heard is part of the lock
            errs.append(f"{sid}: trim changed in data/sfx_map.json: {got_trim} dB (locked {want.get('trim_db', 0.0)} dB)")
        if want.get("silent", False):  # a sound GG wants silent: no file may play for it
            ev = smap.get(sid, {})
            if any(l.get("files") for l in ev.get("layers", [])) or any(l.get("files") for l in reg.get(sid, {}).get("layers", [])):
                errs.append(f"{sid}: locked SILENT but it has files now")
            continue
        if want.get("source") == "sound_cues":  # Run 13: a cue in SoundCues.EVENTS (GG locked all movement and attack sounds)
            got_c = parse_cue_layers((root / "game/components/sound_cues.gd").read_text(encoding="utf-8"), sid)
            if got_c != want["layers"]:
                errs.append(f"{sid}: layers changed in game/components/sound_cues.gd: {got_c} (locked {want['layers']})")
            for stem, h in want.get("sha1", {}).items():
                p = find_audio(stem)
                if p is None:
                    errs.append(f"{sid}: file {stem} is gone")
                elif sha1(p) != h:
                    errs.append(f"{sid}: file {p.relative_to(root).as_posix()} changed (sha1)")
            continue
        if want.get("source") == "sfx_map":  # Run 11: a data/sfx_map.json event GG approved by ear
            ev = smap.get(sid)
            if ev is None:
                errs.append(f"{sid}: gone from data/sfx_map.json")
                continue
            g_layers = [{"files": list(l.get("files", [])), "db": float(l.get("db", 0.0))} for l in ev.get("layers", [])]
            w_layers = [{"files": list(l["files"]), "db": float(l["db"])} for l in want["layers"]]
            if g_layers != w_layers:
                errs.append(f"{sid}: layers changed in data/sfx_map.json: {g_layers} (locked {w_layers})")
            if sid in redirected:
                errs.append(f"{sid}: data/sfx_map.json event '{redirected[sid]}' replaces it")
            for stem, h in want.get("sha1", {}).items():
                p = find_audio(stem)
                if p is None:
                    errs.append(f"{sid}: file {stem} is gone")
                elif sha1(p) != h:
                    errs.append(f"{sid}: file {p.relative_to(root).as_posix()} changed (sha1)")
            continue
        got = reg.get(sid)
        if got is None:
            errs.append(f"{sid}: gone from data/attack_sounds.json")
            continue
        g_layers = [{"files": list(l.get("files", [])), "db": float(l.get("db", 0.0))} for l in got.get("layers", [])]
        w_layers = [{"files": list(l["files"]), "db": float(l["db"])} for l in want["layers"]]
        if g_layers != w_layers:
            errs.append(f"{sid}: layers changed in data/attack_sounds.json: {g_layers} (locked {w_layers})")
        if sid in redirected:
            errs.append(f"{sid}: data/sfx_map.json event '{redirected[sid]}' replaces it")
        if sid in smap and smap[sid].get("layers") and smap[sid]["layers"][0].get("files"):
            errs.append(f"{sid}: data/sfx_map.json defines an event with this id (it would win over the locked one)")
        for stem, h in want.get("sha1", {}).items():
            p = find_audio(stem)
            if p is None:
                errs.append(f"{sid}: file {stem} is gone")
            elif sha1(p) != h:
                errs.append(f"{sid}: file {p.relative_to(root).as_posix()} changed (sha1)")
    return errs


def main() -> int:
    if "--print" in sys.argv:
        locks = json.loads((ROOT / "data/gg_locks.json").read_text(encoding="utf-8"))
        for sid, lock in locks.get("sounds", {}).items():
            if not sid.startswith("_"):
                v = lock["value"]
                print(sid, "SILENT" if v.get("silent") else [l["files"] for l in v["layers"]], lock["date"])
        return 0
    errs = check()
    if errs:
        print("gg_locks_check: FAIL")
        for e in errs:
            print("  " + e)
        return 1
    print("gg_locks_check: OK (locked sounds unchanged)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
