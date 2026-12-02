#!/usr/bin/env python3
"""Run 63 lane S (SOUND > R63 SFX): GG's el63 set (audio/sfx/el63, his files, never re-written) made into the game's takes + one table.

  python tools/r63s/make_sfx.py [--only=<event,event>] [--table-only=1] [--sheet=<png>]

Out: audio/r63/sfx/<event>_<k>.wav (mono 44.1 kHz 16-bit; silence trimmed; an impact cut to its onset; cut to its role's length with a fade;
the loudest 50 ms RMS at its role's level, never over the locked sounds' median; peak <= -3 dBFS: tools/r60s/sfx_tool.py make) and
data/audio/r63_sfx.json (one line per event). Two takes per event (_1, _2; an event with one take uses it for both: audio/sfx/el63/MISSING.txt);
up_bow_shatter has no file of its own: up_bow_freeze_3 (MISSING.txt's choice).
Levels (rms50 dBFS of the loudest 50 ms; the locked median is -15.05; the player's own hit sounds sit at about that):
  boss hit -21 (6 dB under his hit), hurt -18, stagger -16, a boss tell -16, a boss strike -16.5, weapon tiers -24 (on top of the locked base),
  UI -24 (stings louder, below), steps at the locked stone step's own level (foot_stone's median), landings +2 dB over it.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r60s"))
import sfx_tool  # noqa: E402

SRC = ROOT / "audio" / "sfx" / "el63"
OUT = ROOT / "audio" / "r63" / "sfx"
TABLE = ROOT / "data" / "audio" / "r63_sfx.json"

# role -> (rms50 target dBFS or None = the step level, max length s, fade s, cut to onset, gap ms, voices, pitch range)
ROLES: dict = {
    "hit": (-21.0, 0.40, 0.05, True, 125, 2, [0.95, 1.05]),
    "hurt": (-18.0, 1.00, 0.15, False, 1200, 1, [0.97, 1.03]),
    "stagger": (-16.0, 2.00, 0.30, False, 1500, 1, [0.99, 1.01]),
    "tell": (-16.0, 0.90, 0.08, False, 400, 1, [0.97, 1.03]),
    "strike": (-16.5, 1.20, 0.10, True, 334, 2, [0.96, 1.04]),
    "long": (-17.0, 1.60, 0.25, False, 600, 1, [0.97, 1.03]),
    "up": (-24.0, 1.00, 0.10, True, 200, 2, [0.96, 1.04]),
    "up_long": (-24.0, 1.60, 0.25, False, 600, 1, [0.97, 1.03]),
    "ui": (-24.0, 0.80, 0.08, False, 120, 1, [0.99, 1.01]),
    "sting": (-20.0, 2.00, 0.35, False, 1500, 1, [1.0, 1.0]),
    "step": (None, 0.30, 0.05, True, 120, 2, [0.94, 1.06]),
    "land": (None, 0.50, 0.08, True, 200, 1, [0.95, 1.05]),
    "world": (-21.0, 1.50, 0.20, False, 400, 1, [0.97, 1.03]),
}
LEVEL: dict = {"boss_phase_sting": -17.0, "power_unlock": -18.0, "boss_hp_fill": -21.0, "low_health_heart": -22.0, "area_title_sting": -20.0,
               "ui_tier_up": -20.0, "ui_upgrade_buy": -22.0, "crate_break": -19.0, "door_stone": -20.0, "checkpoint": -21.0, "pickup_ichor": -22.0}
MAXLEN: dict = {"low_health_heart": 1.0, "boss_hp_fill": 1.5, "power_unlock": 2.0, "area_title_sting": 2.0, "boss_phase_sting": 1.4,
                "ui_tier_up": 1.5, "shrine_rest": 2.0, "door_stone": 1.5}

BOSSES = ["sapheart", "serpent", "rimefang", "iron", "headmaster"]
TELLS = {"serpent_hiss_tell", "headmaster_tell"}
LONG = {"sapheart_seed_rain", "sapheart_canopy_crash", "sapheart_wither", "sapheart_cage_rise", "headmaster_ichor_rain", "headmaster_gold_question",
        "headmaster_hall_sweep", "rimefang_frost_breath", "rimefang_charge_rake", "iron_ram", "iron_vent_steam"}
UP_LONG = {"up_sword_smite", "up_sword_fire_pillar", "up_magic_storm", "up_magic_starfall", "up_magic_meteor", "up_bow_freeze", "up_bow_spirits_follow"}
UI = {"ui_upgrade_buy", "map_open"}
STINGS = {"ui_tier_up", "power_unlock", "boss_hp_fill", "boss_phase_sting", "low_health_heart", "area_title_sting"}
WORLD = {"pickup_ichor", "shrine_rest", "door_stone", "crate_break", "checkpoint"}
ALIAS = {"up_bow_shatter": [("up_bow_freeze", 3)]}  # MISSING.txt: no download; up_bow_freeze_3 stands in


def role_of(ev: str) -> str:
    if ev.startswith("step_"):
        return "step"
    if ev.startswith("land_"):
        return "land"
    if ev.startswith("amb_"):
        return ""
    for b in BOSSES:
        if ev == f"{b}_hit":
            return "hit"
        if ev == f"{b}_hurt":
            return "hurt"
        if ev == f"{b}_stagger":
            return "stagger"
    if ev in TELLS:
        return "tell"
    if ev in LONG:
        return "long"
    if ev in UP_LONG:
        return "up_long"
    if ev.startswith("up_"):
        return "up"
    if ev in UI:
        return "ui"
    if ev in STINGS:
        return "sting"
    if ev in WORLD:
        return "world"
    return "strike"


def events() -> dict:
    """event -> [(stem, take)] (two takes; one take used twice when only one exists)."""
    found: dict = {}
    for f in sorted(SRC.glob("*.wav")):
        stem, _, k = f.stem.rpartition("_")
        if k.isdigit():
            found.setdefault(stem, []).append(int(k))
    out: dict = {}
    for ev, ks in found.items():
        ks = sorted(ks)
        two = [k for k in ks if k in (1, 2)] or ks[:1]
        out[ev] = [(ev, k) for k in two]
    for ev, srcs in ALIAS.items():
        if ev not in out and all((SRC / f"{s}_{k}.wav").exists() for s, k in srcs):
            out[ev] = srcs
    return out


def step_level() -> float:
    """rms50 median of the locked stone step's takes (foot_stone in gg_locks): the snow step sits at the level GG approved for a step."""
    locks = json.loads((ROOT / "data" / "gg_locks.json").read_text(encoding="utf-8"))["sounds"]
    v = locks["foot_stone"]
    val = v.get("value", v)
    idx = sfx_tool.sfx_index()
    vals = []
    for layer in val.get("layers", []):
        for f in layer.get("files", []):
            p = idx.get(str(f))
            if p is not None:
                vals.append(float(sfx_tool.stats(p)["rms50"]))
    vals.sort()
    return vals[len(vals) // 2] if vals else -24.0


def make(only: set | None) -> list:
    OUT.mkdir(parents=True, exist_ok=True)
    made = []
    step_db = step_level()
    print(f"step level (foot_stone median rms50): {step_db:.2f} dBFS")
    for ev, srcs in events().items():
        r = role_of(ev)
        if not r or (only and ev not in only):
            continue
        target, mx, fade, onset, _g, _v, _p = ROLES[r]
        if target is None:
            target = step_db + (2.0 if r == "land" else 0.0)
        target = LEVEL.get(ev, target)
        mx = MAXLEN.get(ev, mx)
        for i, (stem, k) in enumerate(srcs, start=1):
            src = SRC / f"{stem}_{k}.wav"
            dst = OUT / f"{ev}_{i}.wav"
            sfx_tool.make(str(src), str(dst), target, fade, mx, 0.0, 1.0, onset)
            made.append(str(dst.relative_to(ROOT)).replace("\\", "/"))
    return made


def write_table() -> None:
    evs: dict = {}
    for ev, srcs in events().items():
        r = role_of(ev)
        if not r:
            continue
        files = [f"res://audio/r63/sfx/{ev}_{i}.wav" for i in range(1, len(srcs) + 1) if (OUT / f"{ev}_{i}.wav").exists()]
        if not files:
            continue
        _t, _m, _f, _o, gap, voices, pitch = ROLES[r]
        gap = {"low_health_heart": 1100}.get(ev, gap)  # the heartbeat comes every 1.2 s under 25 % health (Run 60's beat)
        # a step at the locked stone step's own -12 dB
        evs[ev] = {"files": files, "db": -12.0 if r in ("step", "land") else 0.0, "gap_ms": gap, "voices": voices, "pitch": pitch, "vary_db": 0.5 if r in ("hit", "step", "land", "strike") else 0.0, "role": r}
    # the ambience beds: GG's files as they are (a trim would break his seamless loop), each take levelled by a gain to -24 dBFS RMS
    import numpy as np
    for ev in ("amb_snow_wind", "amb_forest_night", "amb_wasteland", "amb_hall"):
        files, gains = [], []
        for k in (1, 2):
            f = SRC / f"{ev}_{k}.wav"
            if not f.exists():
                continue
            x = sfx_tool.decode(f)
            r = float(np.sqrt(np.mean(x ** 2))) if x.size else 0.0
            files.append(f"res://audio/sfx/el63/{f.name}")
            gains.append(round(-24.0 - sfx_tool.db(r), 2) if r > 0 else 0.0)
        if files:
            evs[ev] = {"files": files, "files_db": gains, "db": 0.0, "gap_ms": 0, "voices": 1, "pitch": [1.0, 1.0], "vary_db": 0.0, "role": "amb"}
    lines = ["{",
             ' "_about": "Run 63 lane S (SOUND > R63 SFX, R63Sfx: game/audio/r63/r63_sfx.gd): GG\'s el63 set (audio/sfx/el63: his files, never re-written), made by tools/r63s/make_sfx.py into audio/r63/sfx (trimmed, levelled: rms50 of the loudest 50 ms at the role\'s level, never over the locked median -15.05, peak <= -3 dBFS). Played by R63Sfx\'s own pool (max_live 4, voices <= 2 an event, gap_ms) so a new sound never takes a tell\'s player. bosses: the moments wired by game/audio/r63/r63_sfx_watch.gd (hit on every hit, hurt on a heavy hit or every 4th at most once per 1.2 s, stagger on the kneel / break, the silent attacks by move id); steps: the floor\'s surface (snow always with the row, the others only with SOUND > R63 STEPS ALL).",',
             ' "_how_to_add": "ONE line per sound: a WAV pair in audio/r63/sfx/<event>_1.wav, _2.wav (mono, peak <= -3 dBFS) and a line under events; a boss move: a line under bosses.<boss>.moves {\\"<move id>\\": \\"<event>\\"}. Swap a take: point files at another WAV.",',
             ' "events": {']
    keys = list(evs.keys())
    for i, ev in enumerate(keys):
        lines.append(f'  "{ev}": {json.dumps(evs[ev], separators=(", ", ": "))}' + ("," if i < len(keys) - 1 else ""))
    lines.append(" },")
    tail = json.loads((ROOT / "tools" / "r63s" / "r63_sfx_map.json").read_text(encoding="utf-8"))
    tk = list(tail.keys())
    for i, k in enumerate(tk):
        lines.append(f' "{k}": {json.dumps(tail[k], separators=(", ", ": "))}' + ("," if i < len(tk) - 1 else ""))
    lines.append("}")
    TABLE.parent.mkdir(parents=True, exist_ok=True)
    TABLE.write_text("\n".join(lines) + "\n", encoding="utf-8")
    json.loads(TABLE.read_text(encoding="utf-8"))
    print(f"table: {len(evs)} events -> {TABLE.relative_to(ROOT)}")


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    only = set(args["only"].split(",")) if "only" in args else None
    made = [] if args.get("table-only") == "1" else make(only)
    write_table()
    if "sheet" in args and made:
        sfx_tool.sheet(args["sheet"], made)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
