#!/usr/bin/env python3
"""make_sounds: the Ichor-warped enemies' sound events (Run 11 lane B), from Helton Yan's Pixel Combat (CC BY, credited in
docs/LICENSES.md / CREDITS.md). Each source is cut to at most MAX_S seconds (a 30 ms fade out), mono, 44.1 kHz, 16-bit, written to
audio/sfx/enemy/<event>_NN.wav, and the event is ADDED to data/sfx_map.json (events + limits; existing rows untouched, same layout).

    python -I tools/enemies/make_sounds.py
Nobody on the build team can hear: every pick is a first guess by name, GG judges by ear (the lead locks them later).
"""
from __future__ import annotations

import json
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SRC = Path.home() / "calamity-assets/vetted_8nov/sound/_extracted/Helton_Yans_Pixel_Combat_-_Single_Files"
OUT = ROOT / "audio/sfx/enemy"
MAX_S = 1.2
## event -> (source stem without "_HY_PC-00N.wav", variants, db, max_voices, min_gap_ms, what it is)
EVENTS: dict[str, tuple[str, list[int], float, int, int, str]] = {
    "enemy_hound_tell": ("DSGNSynth_BUFF-Enemy Debuff", [1, 2, 3, 4], -6.0, 1, 400, "Bloat Hound locks on (red tell)"),
    "enemy_hound_burst": ("DSGNImpt_EXPLOSION-Crunchy Burst", [1, 2, 3, 4], -3.0, 2, 150, "Bloat Hound bursts"),
    "enemy_hound_hurt": ("DSGNMisc_HIT-Fleeting Hit", [1, 2, 3, 4], -8.0, 1, 200, "Bloat Hound hurt layer"),
    "enemy_pilgrim_tell": ("DSGNSynth_BUFF-Turn Locked", [1, 2, 3, 4], -6.0, 1, 400, "Warded Pilgrim leans back to shove (red tell)"),
    "enemy_pilgrim_shove": ("DSGNImpt_MELEE-Hollow Punch", [1, 2, 3, 4], -4.0, 1, 300, "Warded Pilgrim shove"),
    "enemy_ward_block": ("DSGNMisc_MELEE-Sword Deflect", [1, 2, 3, 4], -8.0, 1, 120, "a blow blocked by the ward (tink)"),
    "enemy_ward_yank": ("DSGNImpt_EXPLOSION-Forced Interruption", [1, 2, 3, 4], -4.0, 1, 300, "the grapple yanks the ward aside"),
    "enemy_pilgrim_hurt": ("DSGNMisc_HIT-Noisy Hit", [1, 2, 3, 4], -8.0, 1, 200, "Warded Pilgrim hurt layer"),
    "enemy_miner_tell": ("DSGNMisc_PROJECTILE-Bubbly Wubbly", [1, 2, 3, 4], -6.0, 1, 400, "Gullet Miner throat swells (red tell)"),
    "enemy_miner_spit": ("DSGNMisc_CAST-Slime Ball", [1, 2, 3, 4], -5.0, 1, 300, "Gullet Miner spits a glob"),
    "enemy_acid_splat": ("DSGNMisc_SKILL RELEASE-Wet Splash", [1, 2, 3, 4], -7.0, 1, 250, "an acid glob lands, the puddle forms"),
    "enemy_miner_hurt": ("DSGNMisc_HIT-Gore Pierce", [1, 2, 3, 4], -8.0, 1, 200, "Gullet Miner hurt layer"),
    "enemy_duelist_tell": ("SWSH_MOVEMENT-Tiny Chime", [1, 2, 3, 4], -6.0, 1, 200, "Gilt Duelist blade glint (gold tell)"),
    "enemy_duelist_thrust": ("DSGNMisc_MELEE-Sword Slash", [1, 2, 3, 4], -5.0, 1, 150, "Gilt Duelist thrust"),
    "enemy_duelist_guard": ("DSGNMisc_MELEE-Sword Parry", [1, 2, 3, 4], -7.0, 1, 120, "Gilt Duelist guards a frontal hit"),
    "enemy_duelist_riposte": ("DSGNSynth_BUFF-Execute On Hit", [1, 2, 3, 4], -5.0, 1, 400, "Gilt Duelist riposte (red tell)"),
    "enemy_duelist_hurt": ("DSGNMisc_HIT-Spell Hit", [1, 2, 3, 4], -8.0, 1, 200, "Gilt Duelist hurt layer"),
    "enemy_moth_dart": ("SWSH_MOVEMENT-Reso Swish", [1, 2, 3, 4], -9.0, 1, 300, "a Mote moth darts"),
    "enemy_moth_pop": ("DSGNMisc_SKILL IMPACT-Glassy Sprites", [1, 2, 3, 4], -8.0, 2, 120, "a Mote moth pops"),
    "enemy_warden_aim": ("DSGNSynth_CAST-Mecha Laser Prepare", [1, 2, 3, 4], -6.0, 1, 600, "Lens Warden aims (red aim line)"),
    "enemy_warden_fire": ("DSGNMisc_SKILL IMPACT-Highest Laser", [1, 2, 3, 4], -4.0, 1, 400, "Lens Warden fires its beam"),
    "enemy_ox_tell": ("DSGNSynth_BUFF-Mecha Barrier Fail", [1, 2, 3, 4], -5.0, 1, 600, "Ox-Carrier rears up (red tell)"),
    "enemy_ox_slam": ("DSGNImpt_EXPLOSION-Thud", [1, 2, 3, 4], -2.0, 1, 400, "Ox-Carrier slams the ground (shockwave)"),
    "enemy_armor_block": ("DSGNMisc_HIT-Zap Metal", [1, 2, 3, 4], -9.0, 1, 120, "a blow on armour (Ox front, Warden cover)"),
    "enemy_acolyte_ward": ("DSGNSynth_BUFF-Bonus Max Shield", [1, 2, 3, 4], -7.0, 1, 800, "Hollow Acolyte wards its allies"),
    "enemy_die": ("DSGNMisc_SKILL IMPACT-Energy Dissipate", [1, 2, 3, 4], -5.0, 2, 200, "an Ichor-warped enemy dies (the Ichor burst)"),
}


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    mp = ROOT / "data/sfx_map.json"
    m = json.loads(mp.read_text(encoding="utf-8"))
    for ev, (stem, vars_, db, voices, gap, what) in EVENTS.items():
        files = []
        for n in vars_:
            src = SRC / f"{stem}_HY_PC-{n:03d}.wav"
            if not src.exists():
                print("missing", src.name)
                continue
            name = f"{ev}_{n:02d}"
            subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(src), "-t", str(MAX_S), "-af",
                            f"afade=t=out:st={MAX_S - 0.03}:d=0.03", "-ac", "1", "-ar", "44100", "-sample_fmt", "s16",
                            str(OUT / f"{name}.wav")], check=True)
            files.append(name)
        # the 3-6 takes rule (tests/r9_c5_sound_test.gd): a pack with only 2 variants gets pitched copies (+7 % / -7 %) up to 4
        base = list(files)
        k = 0
        while base and len(files) < 4:
            src_name = base[k % len(base)]
            rate = 1.07 if k % 2 == 0 else 0.93
            name = f"{ev}_p{len(files) + 1:02d}"
            subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(OUT / f"{src_name}.wav"), "-af",
                            f"asetrate=44100*{rate},aresample=44100", "-ac", "1", "-ar", "44100", "-sample_fmt", "s16",
                            str(OUT / f"{name}.wav")], check=True)
            files.append(name)
            k += 1
        if ev in m["events"] and ev.startswith("enemy_"):  # our own rows: their takes follow this table
            m["events"][ev]["layers"][0]["files"] = files
        if ev not in m["events"]:
            m["events"][ev] = {"layers": [{"files": files, "db": db}], "pitch": [0.95, 1.05],
                               "pick": f"lane B Run 11 first guess by name (GG to judge): {what}. Source: Helton Yan Pixel Combat '{stem}' (CC BY)"}
        if ev not in m["limits"]:
            m["limits"][ev] = {"max_voices": voices, "min_gap_ms": gap}
        print(ev, files)
    mp.write_text(json.dumps(m, indent=1, ensure_ascii=True) + "\n", encoding="utf-8")
    # every take's transient within ~5 ms of its start, so it lands on its frame (tests/r5_b4_test.gd; the lead's tool)
    trim = ROOT / "tools/sound/trim_onset.py"
    if trim.exists():
        import sys as _sys
        subprocess.run([_sys.executable, "-I", str(trim)] + [str(p) for p in sorted(OUT.glob("enemy_*.wav"))], check=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
