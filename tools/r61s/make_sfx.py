#!/usr/bin/env python3
"""Run 61 lane S: make the picked PixelLab takes into the game's files and write the table, one line per sound.

  python tools/r61s/make_sfx.py [--only=<event,event>] [--sheet=<png>] [--table-only=1]
Raw takes: C:/Users/gaige/calamity-r61s-raw/<event>_<take>.wav (tools/r61s/fetch.py). Out: audio/r61/sfx/<event>_0<k>.wav (mono 44.1 kHz 16-bit,
silence trimmed, an impact cut to its onset, a fade-out, the loudest 50 ms RMS at the event's target, peak <= -3 dBFS: tools/r60s/sfx_tool.py make)
and data/audio/r61_sfx.json (events + enemies + ui, each ONE line: GG adds a sound by dropping a WAV in audio/r61/sfx/ and adding one line).
Levels (rms50 dBFS of the loudest 50 ms, never over the locked median -15.05): an enemy tell -18, an attack -17, a hurt -19, a death -18, a boss tell -16,
a boss strike -15.05, a boss death -16, UI -24 (the lead's Run 60 levels).
"""
from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
RAW = Path("C:/Users/gaige/calamity-r61s-raw")
OUT = ROOT / "audio" / "r61" / "sfx"
TABLE = ROOT / "data" / "audio" / "r61_sfx.json"

LV = {"hero_die": -16.0, "tell": -18.0, "attack": -17.0, "hurt": -19.0, "die": -18.0, "boss_tell": -16.0, "boss_attack": -15.05, "boss_die": -16.0, "ui": -24.0}
# kind -> {what: (event, takes)}: what = tell | attack | hurt | die (IchorEnemy.play_sound / Events.hit_feedback / Events.enemy_died)
ENEMIES: dict = {
    "snow_pilgrim": {"tell": [1], "attack": [1], "hurt": [1], "die": [1]},
    "snow_warden": {"tell": [1], "attack": [1], "hurt": [1], "die": [1]},
    "snow_wisp": {"tell": [1], "attack": [1], "hurt": [1], "die": [1]},
    "snow_cub": {"tell": [1], "attack": [1], "hurt": [1], "die": [1]},
    "snow_ram": {"tell": [1], "attack": [1], "hurt": [1], "die": [1]},
    "snow_bell": {"hurt": [1], "die": [1]},
    "snow_stump": {"tell": [1], "attack": [1], "hurt": [1], "die": [1]},
    "snow_tortoise": {"tell": [1], "attack": [1], "hurt": [1], "die": [1]},
    "fencer_r54": {"tell": [1], "attack": [1], "hurt": [1], "die": [1]},
    "cantor_r55": {"tell": [1], "attack": [1], "hurt": [1], "die": [1]},
    "forest_logroller": {"tell": [1], "attack": [1], "die": [1]},
    "forest_hanging_husk": {"tell": [1], "attack": [1], "die": [1]},
    "forest_sap_lurker": {"tell": [1], "attack": [1], "die": [1]},
    "forest_gold_bloom": {"tell": [1], "attack": [1], "die": [1]},
    "forest_lantern_bloom": {"tell": [1], "attack": [1], "die": [1]},
    "forest_mawroot": {"tell": [1], "attack": [1], "die": [1]},
    "forest_rot_crow": {"tell": [1], "attack": [1], "die": [1]},
    "forest_sporemoth": {"tell": [1]},
    "wl_mule": {"hurt": [1], "die": [1]},
    "wl_kite": {"tell": [1], "attack": [1], "hurt": [1], "die": [1]},
    "sapper_r55": {"tell": [1], "attack": [1], "hurt": [1], "die": [1]},
}
RAW_NAME = {"fencer_r54": "fencer", "cantor_r55": "cantor", "sapper_r55": "sapper"}  # raw takes were named short
BOSSES: dict = {"rimefang": {"tell": [1], "attack": [1], "die": [1]}}  # the PixelLab death stays made but GG's death wins in "bosses"
UI: dict = {"ui_skip_room": [1], "ui_death_continue": [1], "ui_death_menu": [1], "ui_lab_toggle": [1], "ui_saved": [1]}
HERO: dict = {"hero_death_fall": [1, 2]}  # GG 13:36 polish: the hero's fall at a death (it had no sound); sits with the death card's game-over track
# GG 13:36 polish (the lead): the yard's own Run 60 events lifted (dB) so the first minutes are not the quietest part; each capped so its loudest
# take peaks <= -1 dBFS (measured: tools/r60s/sfx_tool.py stats)
R60_GAIN: dict = {"lamp_lit": 4.0, "gate_open": 4.0, "plate_show": 3.0, "seren_tell_thrust": 4.0, "seren_tell_overhead": 4.0, "seren_blow": 2.5,
                  "parry_throw": 4.0, "parry_return": 2.0, "class_pick_sword": 4.0, "class_pick_magic": 2.5, "class_pick_bow": 4.0, "kit_moment": 4.0}
UI_DB: dict = {"ui_death_continue": 8.0, "ui_death_menu": 4.5}  # the death card's two entries sit WITH the game-over track (-24 rms50 was under it)
MAXLEN = {"hero_die": 2.0, "hurt": 0.4, "attack": 0.8, "tell": 0.9, "die": 1.2, "boss_tell": 1.2, "boss_attack": 0.9, "boss_die": 2.4, "ui": 0.6}
FADE = {"hero_die": 0.3, "hurt": 0.04, "attack": 0.05, "tell": 0.06, "die": 0.12, "boss_tell": 0.08, "boss_attack": 0.05, "boss_die": 0.3, "ui": 0.05}
ONSET = {"hurt", "attack", "boss_attack", "ui"}  # impacts and clicks start on their tick
GAP = {"hero_die": 1500, "hurt": 334, "attack": 334, "tell": 400, "die": 334, "boss_tell": 1500, "boss_attack": 334, "boss_die": 1000, "ui": 120}
PITCH = {"hero_die": [0.98, 1.02], "hurt": [0.93, 1.07], "attack": [0.95, 1.05], "tell": [0.96, 1.04], "die": [0.95, 1.05], "boss_tell": [0.97, 1.03], "boss_attack": [0.96, 1.04],
         "boss_die": [1.0, 1.0], "ui": [0.99, 1.01]}


def _jobs() -> list:
    jobs = []
    for kind, whats in ENEMIES.items():
        for what, takes in whats.items():
            jobs.append((f"{kind}_{what}", f"{RAW_NAME.get(kind, kind.replace('forest_', ''))}_{what}", what, takes))
    for b, whats in BOSSES.items():
        for what, takes in whats.items():
            jobs.append((f"{b}_{what}", f"{b}_{'death' if what == 'die' else what}", "boss_" + what, takes))
    for ev, takes in UI.items():
        jobs.append((ev, ev, "ui", takes))
    for ev, takes in HERO.items():
        jobs.append((ev, ev, "hero_die", takes))
    return jobs


def make(only: set | None) -> list:
    OUT.mkdir(parents=True, exist_ok=True)
    made = []
    for ev, raw, role, takes in _jobs():
        if only and ev not in only:
            continue
        for k, n in enumerate(takes, start=1):
            take, _, rate = str(n).partition("@")
            src = RAW / f"{raw}_{take}.wav"
            if not src.exists():
                print(f"MISSING {src.name}")
                continue
            dst = OUT / f"{ev}_0{k}.wav"
            r = subprocess.run([sys.executable, str(ROOT / "tools" / "r60s" / "sfx_tool.py"), "make", str(src), str(dst), f"--db={LV[role]}",
                                f"--fade={FADE[role]}", f"--max={MAXLEN[role]}", f"--rate={rate or '1'}", f"--onset={1 if role in ONSET else 0}"],
                               capture_output=True, text=True)
            print((r.stdout or r.stderr).strip())
            made.append(str(dst.relative_to(ROOT)).replace("\\", "/"))
    return made


EL_DIR = ROOT / "audio" / "sfx" / "el61"
LOCKED_MEDIAN = -15.05  # rms50 dBFS of the loudest 50 ms, the median of GG's locked sounds (proofs/r60/s/locked_loudness.json)
# the route's kind id -> GG's el61 kind name (his names are the data ids, except two kinds that share a set with his: the lead sees this map)
EL_MAP: dict = {k: k for k in ["forest_root_thrall", "forest_mawroot", "forest_rot_crow", "bloat_hound", "ichor_thrall", "mote_moth", "hollow_acolyte",
                               "warded_pilgrim", "gilt_duelist", "thrall_lancer", "gullet_miner", "lens_warden", "ox_carrier", "snow_bell", "snow_cub",
                               "snow_pilgrim", "snow_ram", "snow_stump", "snow_tortoise", "snow_warden", "snow_wisp", "wl_grenadier", "wl_kite", "wl_mule",
                               "wl_trooper"]}
EL_MAP.update({"forest_sporemoth": "mote_moth", "forest_burrow_maw": "gullet_miner"})  # the Forest's moth = his moth; the Deep's burrow maw = his miner (it shared the miner's sounds already)
_EL_CACHE: dict = {}
# boss -> moment -> GG's el61 stem. Moments: intro (the arena lock), the signature strikes (on their strike frame), rage (phase 2), die (then the
# common boom), name_card (every boss's name card), boom (after every boss's death; a spare: the boom only, -8 dB)
BOSS_EL: dict = {
    "rimefang": {"intro": "boss_rimefang_roar", "pounce": "boss_rimefang_pounce", "claw": "boss_rimefang_claw", "rage": "boss_rimefang_rage", "die": "boss_rimefang_death"},
    "iron": {"intro": "boss_iron_intro", "slam": "boss_iron_slam", "cannon": "boss_iron_cannon", "rage": "boss_iron_rage", "die": "boss_iron_death"},
    "serpent": {"intro": "boss_serpent_intro", "bite": "boss_serpent_bite", "die": "boss_serpent_death"},
    "sapheart": {"intro": "boss_sapheart_intro", "roots": "boss_sapheart_roots", "die": "boss_sapheart_death"},
    "headmaster": {"intro": "boss_headmaster_intro", "slam": "boss_headmaster_slam", "lanterns": "boss_headmaster_lanterns", "rage": "boss_headmaster_phase", "die": "boss_headmaster_death"},
    "all": {"name_card": "boss_name_card", "boom": "boss_defeat_boom"},
}


def _el_takes(stem: str) -> tuple:
    """GG's two takes of one event: their res:// paths and the gain (dB) that brings each to the locked median, peak <= -3 dBFS."""
    if stem in _EL_CACHE:
        return _EL_CACHE[stem]
    sys.path.insert(0, str(ROOT / "tools" / "r60s"))
    import sfx_tool  # noqa: E402
    files, gains = [], []
    for k in (1, 2):
        f = EL_DIR / f"{stem}_{k}.wav"
        if not f.exists():
            continue
        st = sfx_tool.stats(f)
        g = LOCKED_MEDIAN - float(st["rms50"])
        g = min(g, -3.0 - float(st["peak"]))
        files.append(f"res://audio/sfx/el61/{f.name}")
        gains.append(round(g, 2))
    _EL_CACHE[stem] = (files, gains)
    return files, gains


def write_table() -> None:
    events: dict = {}
    enemies: dict = {}
    ui: dict = {}
    for ev, raw, role, takes in _jobs():
        files = [f"res://audio/r61/sfx/{ev}_0{k}.wav" for k in range(1, len(takes) + 1) if (OUT / f"{ev}_0{k}.wav").exists()]
        if not files:
            continue
        events[ev] = {"files": files, "db": UI_DB.get(ev, 0.0), "gap_ms": GAP[role], "voices": 1 if role.startswith("boss") or role in ("ui", "hero_die") else 2,
                      "pitch": PITCH[role], "vary_db": 1.0 if role != "ui" else 0.0}
    for kind, whats in ENEMIES.items():
        enemies[kind] = {w: f"{kind}_{w}" for w in whats if f"{kind}_{w}" in events}
    # GG's ElevenLabs set (the lead's ruling, 10:40): his tell / attack / death FIRST for every kind it names (two takes at random, pitch +/- 4 %,
    # each take levelled to the locked sounds' median loudness by a gain in the table, peak <= -3 dBFS); the hurt stays (Run 60's, or this run's
    # PixelLab hurt where a kind had none); "over_data": his set wins over a shared data sound, never over a locked one.
    for kind, his in EL_MAP.items():
        line = dict(enemies.get(kind, {}))
        for what, el_what in (("tell", "tell"), ("attack", "attack"), ("die", "death")):
            ev = f"el_{his}_{el_what}"
            if ev not in events:
                files, gains = _el_takes(f"{his}_{el_what}")
                if not files:
                    continue
                events[ev] = {"files": files, "files_db": gains, "db": 0.0, "gap_ms": GAP["die" if what == "die" else what], "voices": 2,
                              "pitch": [0.96, 1.04], "vary_db": 0.0, "src": "el61"}
            line[what] = ev
        line["over_data"] = True
        enemies[kind] = line
    for b, whats in BOSSES.items():
        enemies[b] = {w: f"{b}_{w}" for w in whats if f"{b}_{w}" in events}
    for ev in UI:
        if ev in events:
            ui[ev] = ev
    # GG's boss set (the add-on's B3; the lead: Rimefang first; Desire's two sounds are NOT wired: its fight is not opened this run)
    bosses: dict = {}
    for b, moments in BOSS_EL.items():
        line: dict = {}
        for what, stem in moments.items():
            ev = f"el_{stem}"
            if ev not in events:
                files, gains = _el_takes(stem)
                if not files:
                    continue
                strike = what in ("pounce", "claw", "slam", "cannon", "bite", "roots", "lanterns")
                events[ev] = {"files": files, "files_db": gains, "db": 0.0, "gap_ms": 334 if strike else 1000, "voices": 1 if not strike else 2,
                              "pitch": [0.96, 1.04] if strike else [0.99, 1.01], "vary_db": 0.0, "src": "el61"}
            line[what] = ev
        bosses[b] = line
    for b, whats in BOSSES.items():  # this run's PixelLab boss takes stay only where GG's set has no moment (Rimefang's tell, her other strikes)
        for w in whats:
            if f"{b}_{w}" in events and w not in bosses.get(b, {}):
                bosses.setdefault(b, {})[w] = f"{b}_{w}"
    lines = ["{",
             ' "_about": "Run 61 lane S (SOUND > R61 SFX = R61 EL SFX of the sound add-on, R61Sfx: game/audio/r61/r61_sfx.gd). N10: every enemy kind on the route has its OWN tell, attack, hurt and death: the ElevenLabs set of GG first (audio/sfx/el61, src el61; over_data), the PixelLab takes of this run (audio/r61/sfx) where his set has no file; a cell its data json leaves empty is filled here (the data\'s own sound always wins); the frame\'s new sounds. Played through R60Sfx (its pool, its gate: voices <= 2, gap_ms, max_live 4).",',
             ' "_how_to_add": "ONE line per sound. A new sound: put WAVs in audio/r61/sfx/ (mono, peak <= -3 dBFS), add a line under events {\\"files\\": [...], \\"db\\": 0, \\"gap_ms\\": 334, \\"voices\\": 2, \\"pitch\\": [0.95, 1.05], \\"vary_db\\": 1}; an enemy kind: a line under enemies {\\"tell\\" | \\"attack\\" | \\"hurt\\" | \\"die\\": <event>}. docs/goal61/ITER_S.md has the 10 lines.",',
             ' "events": {']
    ek = list(events.keys())
    for i, ev in enumerate(ek):
        lines.append(f'  "{ev}": {json.dumps(events[ev], separators=(", ", ": "))}' + ("," if i < len(ek) - 1 else ""))
    lines.append(" },")
    lines.append(' "enemies": {')
    kk = [k for k in enemies if enemies[k]]
    for i, k in enumerate(kk):
        lines.append(f'  "{k}": {json.dumps(enemies[k], separators=(", ", ": "))}' + ("," if i < len(kk) - 1 else ""))
    lines.append(" },")
    lines.append(' "bosses": {')
    bk = list(bosses.keys())
    for i, b in enumerate(bk):
        lines.append(f'  "{b}": {json.dumps(bosses[b], separators=(", ", ": "))}' + ("," if i < len(bk) - 1 else ""))
    lines.append(" },")
    lines.append(' "hero": ' + json.dumps({"death_fall": "hero_death_fall"}, separators=(", ", ": ")) + ',')
    lines.append(' "r60_gain": ' + json.dumps(R60_GAIN, separators=(", ", ": ")) + ',')
    lines.append(' "generic": ["enemy_die"],')
    lines.append(' "ui": ' + json.dumps(ui, separators=(", ", ": ")))
    lines.append("}")
    TABLE.parent.mkdir(parents=True, exist_ok=True)
    TABLE.write_text("\n".join(lines) + "\n", encoding="utf-8")
    json.loads(TABLE.read_text(encoding="utf-8"))  # it parses
    print(f"table: {len(events)} events, {len(kk)} kinds, {len(ui)} ui -> {TABLE.relative_to(ROOT)}")


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    only = set(args["only"].split(",")) if "only" in args else None
    made = [] if args.get("table-only") == "1" else make(only)
    write_table()
    if "sheet" in args and made:
        subprocess.run([sys.executable, str(ROOT / "tools" / "r60s" / "sfx_tool.py"), "sheet", args["sheet"]] + made)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
