"""Run 09 lane C (C1): build the sound pick page's candidates, layered from the packs we own.

  python tools/sound/build_r9_sfx_pick.py          (renders every row, writes proofs/sfx_pick/data.js)
  python tools/sound/check_r9_sfx.py               (prints onset / peak / loudness / clipping for every file)

Every event in data/sfx_map.json gets 3 candidates (A, B, C) and KEEP where the game already has a sound. A candidate is a
LAYERED sound (sharp transient + body + short tail) mixed from these sources (read only, nothing in the packs is changed):
  PC = Helton Yan Pixel Combat (CC BY 4.0)        SH = Helton Yan Old-School Shonen (CC BY 4.0)
  KN = Kenney Impact Sounds (CC0, zip read in place)   EL = our ElevenLabs takes (audio/_source/elevenlabs in the main repo)
  GAME = a file the game already ships (audio/sfx/...): KEEP rows only.
Each candidate has 4 variants: variant i takes the i-th numbered take of every layer (PC -001..-004, KN _000.._003, EL _v01..,
SH a list), so random round robin in game is real variation, plus the game's own random pitch +-5 %.

Processing per file: mono 48 kHz, each layer trimmed to its own onset, layers summed at their offsets, cut to the row's length
with a cosine fade-out, 1 ms fade-in, the onset moved to 2 ms after the first sample, peak normalised to -3 dBFS, then loudness matched across the row:
target = median of the row's A/B/C files; louder files are turned down, quieter ones raised through a soft limiter (ceiling
-1 dBFS), so every file of a row (KEEP included) lands within target +-1 LU.
Nobody who built this can hear. The choices come from file names, lengths and levels; GG picks by ear.
"""
from __future__ import annotations

import io
import json
import zipfile
from math import gcd
from pathlib import Path

import numpy as np
import soundfile as sf
from scipy.signal import lfilter, resample_poly

ROOT = Path(__file__).resolve().parents[2]
MAIN = Path(r"C:\Users\gaige\calamity-demo-3")
EL_ROOT = MAIN / "audio" / "_source" / "elevenlabs"
PC_ROOT = Path(r"C:\Users\gaige\calamity-assets\vetted_8nov\sound\_extracted\Helton_Yans_Pixel_Combat_-_Single_Files")
SH_ROOT = Path(r"C:\Users\gaige\calamity-assets\vetted_8nov\sound\_extracted\Helton_Yans_Old-School_Shonen_SFX")
KN_ZIP = Path(r"C:\Users\gaige\calamity-assets\sound\kenney\kenney_impact-sounds.zip")
OUT = ROOT / "proofs" / "sfx_pick" / "snd"
SR = 48000
VARIANTS = 4
PEAK_DB = -3.0
HALF_LU = 1.0
LIMIT_DB = -1.0
PRE_ROLL_MS = 2.0
ONSET_DB = -20.0  # the onset = the first moment the 2 ms RMS envelope reaches 20 dB under its own peak

_kn: zipfile.ZipFile | None = None


def _load_any(data_or_path: Path | io.BytesIO) -> np.ndarray:
    x, sr = sf.read(data_or_path, always_2d=True, dtype="float64")
    x = x.mean(axis=1)
    if sr != SR:
        g = gcd(SR, sr)
        x = resample_poly(x, SR // g, sr // g)
    return x


def src(kind: str, name: str, i: int) -> tuple[np.ndarray, str]:
    """Load take i (0-based) of a source. Returns (mono samples, credit path)."""
    global _kn
    if kind == "PC":
        files = sorted(PC_ROOT.glob(f"{name}_HY_PC-*.wav"))
        p = files[i % len(files)]
        return _load_any(p), "PC/" + p.name
    if kind == "SH":
        nums = name.split("|")[1].split(",")
        p = SH_ROOT / f"{name.split('|')[0]} {nums[i % len(nums)]}.wav"
        return _load_any(p), "SH/" + p.name
    if kind == "KN":
        if _kn is None:
            _kn = zipfile.ZipFile(KN_ZIP)
        n = f"Audio/{name}_{i % 5:03d}.ogg"
        return _load_any(io.BytesIO(_kn.read(n))), "KN/" + n.split("/")[1]
    if kind == "EL":
        d = EL_ROOT / name
        files = sorted(d.glob("*.wav"))
        p = files[i % len(files)]
        return _load_any(p), "EL/" + name + "/" + p.name
    if kind == "GAME":
        files = sorted((ROOT / "audio" / "sfx").glob(name))
        p = files[i % len(files)]
        return _load_any(p), "GAME/" + p.parent.name + "/" + p.name
    raise ValueError(kind)


def env(x: np.ndarray) -> np.ndarray:
    w = max(1, int(SR * 0.002))
    return np.sqrt(np.convolve(x * x, np.ones(w) / w, mode="same"))


def onset_ms(x: np.ndarray) -> float:
    e = env(x)
    pk = float(e.max())
    if pk <= 0.0:
        return 0.0
    return 1000.0 * float(np.argmax(e >= pk * 10 ** (ONSET_DB / 20.0))) / SR


def trim_to_onset(x: np.ndarray, pre_ms: float = PRE_ROLL_MS) -> np.ndarray:
    on = int(onset_ms(x) * SR / 1000.0)
    start = max(0, on - int(pre_ms * SR / 1000.0))
    return x[start:]


def kweight(x: np.ndarray) -> np.ndarray:
    """ITU-R BS.1770 K-weighting at 48 kHz (the published biquad coefficients)."""
    b1 = [1.53512485958697, -2.69169618940638, 1.19839281085285]
    a1 = [1.0, -1.69065929318241, 0.73248077421585]
    b2 = [1.0, -2.0, 1.0]
    a2 = [1.0, -1.99004745483398, 0.99007225036621]
    return lfilter(b2, a2, lfilter(b1, a1, x))


def lufs(x: np.ndarray) -> float:
    """Loudness of a short one-shot: the loudest 100 ms K-weighted window (momentary-style, LUFS). Short sounds have no
    meaningful integrated loudness; the loudest 100 ms is what the ear compares between two hits."""
    y = kweight(x)
    w = int(SR * 0.1)
    if len(y) < w:
        y = np.pad(y, (0, w - len(y)))
    ms = np.convolve(y * y, np.ones(w) / w, mode="valid")
    return -0.691 + 10.0 * np.log10(max(float(ms.max()), 1e-12))


def peak_db(x: np.ndarray) -> float:
    return 20.0 * np.log10(max(float(np.abs(x).max()), 1e-12))


def match(x: np.ndarray, target: float) -> np.ndarray:
    """Bring a file's loudness inside target +- HALF_LU. Turning down is a plain gain; turning up runs a tanh soft limiter
    with its ceiling at LIMIT_DB, repeated until the loudness is in range (at most 6 passes)."""
    for _ in range(10):
        l0 = lufs(x)
        if l0 > target + HALF_LU:
            return x * 10 ** ((target + HALF_LU - 0.1 - l0) / 20.0)
        if l0 >= target - HALF_LU:
            return x
        ceil = 10 ** (LIMIT_DB / 20.0)
        g = 10 ** ((target - HALF_LU + 0.3 - l0) / 20.0)
        x = ceil * np.tanh(x * g / ceil)
    return x


def build(layers: list[list], i: int, max_ms: float) -> tuple[np.ndarray, list[str]]:
    """layers: [kind, name, gain_db, at_ms, pitch]. Returns the mixed, trimmed, faded, peak-normalised file + credits."""
    n = int(SR * max_ms / 1000.0)
    mix = np.zeros(n + SR)
    credits: list[str] = []
    for lay in layers:
        kind, name, gain, at = lay[0], lay[1], float(lay[2]), float(lay[3])
        pitch = float(lay[4]) if len(lay) > 4 else 1.0
        x, cred = src(kind, name, i)
        credits.append(cred)
        x = trim_to_onset(x, 0.5)
        if abs(pitch - 1.0) > 1e-6:  # speed change = pitch change (like Godot pitch_scale)
            up, down = 100, int(round(100 * pitch))
            g = gcd(up, down)
            x = resample_poly(x, up // g, down // g)
        x = x / max(np.abs(x).max(), 1e-9) * 10 ** (gain / 20.0)
        s = int(SR * at / 1000.0)
        m = min(len(x), len(mix) - s)
        mix[s:s + m] += x[:m]
    mix = trim_to_onset(mix)
    # cut: drop the tail where the envelope stays under -50 dB, never longer than max_ms
    e = env(mix)
    above = np.nonzero(e > e.max() * 10 ** (-50 / 20.0))[0]
    end = min(n, int(above[-1]) + 1 if len(above) else n)
    mix = mix[:end]
    fo = max(1, int(len(mix) * 0.3))
    mix[-fo:] *= 0.5 * (1 + np.cos(np.linspace(0, np.pi, fo)))
    fi = int(SR * 0.001)
    mix[:fi] *= np.linspace(0, 1, fi)
    mix = mix / max(np.abs(mix).max(), 1e-9) * 10 ** (PEAK_DB / 20.0)
    return mix, credits


# event -> (label for GG, length ms, {cell: layers}). KEEP layers use GAME files (the game's current sound for that job).
ROWS: list[tuple[str, str, float, dict[str, list[list]]]] = [
    ("bow_draw", "bow draw (string pulled back)", 550, {
        "A": [["PC", "UIClick_INTERFACE-Rattling Click", -8, 0], ["SH", "MAGSpel_Anime Ability Charge|1,2,3,4", 0, 5]],
        "B": [["KN", "impactWood_light", -4, 0], ["PC", "SWSH_MOVEMENT-Bamboo Whip", -2, 5, 0.8], ["PC", "SWSH_MOVEMENT-Tiny Chime", -16, 60]],
        "C": [["KN", "impactPlank_medium", -6, 0], ["PC", "MAGSpel_CAST-Energy Riser", 0, 5]],
    }),
    ("bow_release", "bow release (twang + arrow leaves)", 400, {
        "A": [["PC", "UIClick_INTERFACE-Strong Click 1", -6, 0], ["EL", "sagitta_bow/bow_release", 0, 2]],
        "B": [["KN", "impactWood_light", -2, 0], ["PC", "WHSH_MOVEMENT-Simple Whoosh", 0, 5], ["EL", "sagitta_bow/teal_chime_sweetener", -16, 40]],
        "C": [["SH", "FGHTMisc_Anime Throw|1,2,3,4", 0, 0], ["PC", "DSGNMisc_PROJECTILE-High Whoosh", -6, 5]],
        "K": [["GAME", "ranged/fx_cast_bow_quick_0*.wav", 0, 0]],
    }),
    ("arrow_hit", "arrow hits a body", 400, {
        "A": [["KN", "impactWood_heavy", -6, 0], ["EL", "sagitta_bow/arrow_hit", 0, 1]],
        "B": [["PC", "FGHTImpt_HIT-Smack", 0, 0], ["KN", "impactPunch_medium", -4, 0], ["EL", "sagitta_bow/teal_chime_sweetener", -16, 30]],
        "C": [["SH", "FGHTImpt_Anime Melee|1,2,3,4", 0, 0], ["PC", "DSGNMisc_HIT-Gore Pierce", -6, 3]],
        "K": [["GAME", "ranged/fx_hit_bow_arrow_0*.wav", 0, 0]],
    }),
    ("bow_charged_release", "charged release (big shot)", 700, {
        "A": [["PC", "DSGNImpt_EXPLOSION-Bass Hit", -6, 0], ["EL", "sagitta_bow/bow_release", 0, 0], ["PC", "MAGAngl_BUFF-Shimmer Tone", -12, 60]],
        "B": [["KN", "impactWood_heavy", -6, 0], ["SH", "MAGSpel_Anime Ability Release|1,2,3,4", 0, 2]],
        "C": [["PC", "FGHTImpt_HIT-Strong Smack", -4, 0], ["PC", "DSGNTonl_SKILL RELEASE-Laser Whoosh 1", 0, 3]],
        "K": [["GAME", "ranged/fx_cast_bow_heavy_0*.wav", 0, 0]],
    }),
    ("wing_flap", "wing flap (one beat)", 350, {
        "A": [["SH", "FGHTClth_Anime Swing|1,2,3,4", 0, 0], ["PC", "WHSH_MOVEMENT-Wind Sweep Swish", -8, 10]],
        "B": [["KN", "impactSoft_medium", -8, 0], ["PC", "DSGNMisc_MOVEMENT-Bats Flying", 0, 2]],
        "C": [["KN", "impactSoft_medium", -10, 0], ["SH", "SWSH_Anime Fly|1,2,3,4", 0, 2]],
    }),
    ("wing_flight", "flight (wind while the wings carry him)", 900, {
        "A": [["EL", "relics/wings_glide", 0, 0]],
        "B": [["PC", "WHSH_MOVEMENT-Windy Passby", 0, 0]],
        "C": [["PC", "WHSH_MOVEMENT-Wind Shaker", -6, 0], ["PC", "SWSH_MOVEMENT-Sparkle Passby", -2, 10]],
    }),
    ("wing_land", "landing with wings", 400, {
        "A": [["SH", "FGHTBf_Anime Land|1,2,3,4", 0, 0], ["SH", "FGHTClth_Anime Swing|5,4,3,2", -8, 10]],
        "B": [["KN", "impactSoft_heavy", 0, 0], ["PC", "WHSH_MOVEMENT-Wind Sweep Swish", -6, 5]],
        "C": [["PC", "FEETMisc_STEP-Hard Step", 0, 0], ["EL", "relics/wings_glide", -12, 10]],
        "K": [["GAME", "move/fx_cloth_land_0*.wav", 0, 0]],
    }),
    ("greaves_step", "boot step with greaves", 250, {
        "A": [["PC", "FEETMisc_STEP-Boots on Metal", 0, 0]],
        "B": [["PC", "FEETMisc_STEP-Boots on Concrete Dungeon", 0, 0], ["KN", "impactMetal_light", -12, 0]],
        "C": [["KN", "footstep_concrete", 0, 0], ["KN", "impactPlate_light", -10, 0]],
        "K": [["GAME", "move/fx_foot_stone_0*.wav", 0, 0]],
    }),
    ("fast_fall_land", "fast-fall landing (slam)", 500, {
        "A": [["SH", "FGHTBf_Anime Land|5,6,7,8", 0, 0], ["PC", "DSGNImpt_EXPLOSION-Thud", -4, 0]],
        "B": [["KN", "impactPunch_heavy", 0, 0], ["PC", "DSGNImpt_EXPLOSION-Sand Impact", -4, 3]],
        "C": [["PC", "DSGNImpt_EXPLOSION-Bass Hit", 0, 0], ["KN", "impactSoft_heavy", -3, 0], ["EL", "movement/footstep_stone", -10, 0]],
        "K": [["GAME", "move/sfx_move_land_hard_0*.wav", 0, 0]],
    }),
    ("hit_light", "light hit", 350, {
        "A": [["PC", "FGHTImpt_HIT-Smack", 0, 0], ["KN", "impactPunch_medium", -6, 0]],
        "B": [["SH", "FGHTImpt_Anime Melee|1,2,3,4", 0, 0], ["KN", "impactGeneric_light", -10, 0]],
        "C": [["PC", "DSGNMisc_HIT-Fleeting Hit", -6, 0], ["EL", "combat/enemy_hit", 0, 1]],
        "K": [["GAME", "combat/sfx_hit_light_0*.wav", 0, 0]],
    }),
    ("hit_heavy", "heavy hit", 500, {
        "A": [["PC", "FGHTImpt_HIT-Strong Smack", 0, 0], ["PC", "DSGNImpt_EXPLOSION-Bass Hit", -6, 0]],
        "B": [["SH", "FGHTImpt_Anime Melee Gore|1,2,3,4", 0, 0], ["KN", "impactPunch_heavy", -4, 0]],
        "C": [["EL", "combat/hit_crack_accent", -6, 0], ["EL", "impacts/sword_hit_heavy", 0, 1], ["EL", "combat/impact_heavy_body", -10, 3]],
        "K": [["GAME", "combat/sfx_hit_medium_0*.wav", 0, 0]],
    }),
    ("hit_crit", "critical hit", 600, {
        "A": [["PC", "FGHTImpt_MELEE-Kick Critical", -4, 0], ["PC", "DSGNMisc_SKILL IMPACT-Critical Strike", 0, 1]],
        "B": [["PC", "DSGNTonl_MELEE-Sword Critical", 0, 0], ["PC", "DSGNImpt_EXPLOSION-Crunchy Burst", -6, 2]],
        "C": [["SH", "FGHTImpt_Anime Melee Gore|5,6,1,2", 0, 0], ["SH", "ELECSprk_Anime Spark|1,2,3,4", -6, 3], ["KN", "impactBell_heavy", -14, 10]],
    }),
    ("parry", "parry (blocked)", 550, {
        "A": [["PC", "DSGNMisc_MELEE-Sword Parry", 0, 0]],
        "B": [["PC", "DSGNMisc_MELEE-Sword Deflect", 0, 0], ["KN", "impactBell_heavy", -10, 5]],
        "C": [["KN", "impactMetal_heavy", -8, 0], ["EL", "combat/parry", 0, 1]],
        "K": [["GAME", "combat/layer_transient_crack_01.wav", -2, 0], ["KN", "impactGlass_heavy", -4, 0]],
    }),
    ("ichor_pickup", "Ichor pickup", 500, {
        "A": [["PC", "DSGNTonl_USABLE-Magic Coin", 0, 0]],
        "B": [["PC", "MAGAngl_BUFF-Buff Pickup", 0, 0]],
        "C": [["PC", "DSGNTonl_USABLE-Coin Zap", -6, 0], ["PC", "DSGNTonl_SKILL IMPACT-Glistening Shimmers", 0, 5]],
    }),
    ("buy_unlock", "buy / unlock", 900, {
        "A": [["PC", "DSGNTonl_USABLE-Coin Spend", 0, 0], ["PC", "MAGAngl_BUFF-Effect Success", -4, 40]],
        "B": [["PC", "DSGNTonl_USABLE-Mecha Upgrade Equip", 0, 0]],
        "C": [["PC", "UIMisc_INTERFACE-Lock", -2, 0], ["PC", "DSGNTonl_SKILL RELEASE-Magisparkle", -4, 30]],
    }),
    ("tier_up", "weapon tier up (lane C later makes bigger takes for higher tiers)", 1500, {
        "A": [["EL", "ichor_story/weapon_tier_up", 0, 0]],
        "B": [["PC", "DSGNSynth_BUFF-Mecha Level Up", 0, 0], ["PC", "DSGNImpt_EXPLOSION-Flare Nova", -8, 20]],
        "C": [["SH", "MAGSpel_Anime Ability Ready|1,2,3,4", 0, 0], ["PC", "MAGSpel_CAST-High Powering Up", -6, 10]],
    }),
    ("equip", "equip an item", 400, {
        "A": [["EL", "accessories/accessory_equip", 0, 0]],
        "B": [["PC", "DSGNMisc_USABLE-Mecha Weapon Equip", 0, 0]],
        "C": [["KN", "impactMetal_light", -6, 0], ["PC", "UIGlitch_USABLE-Generic Use", 0, 2]],
    }),
    ("menu_move", "menu cursor move", 150, {
        "A": [["PC", "DSGNTonl_INTERFACE-Tonal Click", 0, 0]],
        "B": [["PC", "UIClick_INTERFACE-Metallic Click", 0, 0]],
        "C": [["EL", "ui/ui_move", 0, 0]],
    }),
    ("menu_confirm", "menu confirm", 300, {
        "A": [["PC", "UIClick_INTERFACE-Positive Click", 0, 0]],
        "B": [["PC", "UIClick_INTERFACE-Strong Click 2", 0, 0], ["PC", "SWSH_MOVEMENT-Tiny Chime", -8, 15]],
        "C": [["EL", "ui/ui_confirm", 0, 0]],
    }),
    ("cant_afford", "can't afford (denied)", 400, {
        "A": [["PC", "UIMisc_INTERFACE-Denied", 0, 0]],
        "B": [["PC", "DSGNTonl_USABLE-Failed Item", 0, 0]],
        "C": [["PC", "DSGNSynth_BUFF-Failed Buff", 0, 0]],
    }),
]


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT.parent / ".gdignore").write_text("")
    page: list[dict] = []
    for ri, (event, label, max_ms, cells) in enumerate(ROWS):
        rendered: dict[str, list[tuple[str, np.ndarray, list[str]]]] = {}
        for cell, layers in cells.items():
            for i in range(VARIANTS):
                x, cred = build(layers, i, max_ms)
                rendered.setdefault(cell, []).append((f"{event}_{cell}_{i + 1:02d}.wav", x, cred))
        # row loudness match: target = the median of the A/B/C files; louder files come down to target + HALF_LU, quieter files go up
        # to target - HALF_LU through a soft limiter whose ceiling is LIMIT_DB (no sample reaches it, so nothing clips)
        abc = [lufs(x) for c, v in rendered.items() if c != "K" for _, x, _ in v]
        target = float(np.median(abc))
        quiet = min(abc)
        row = {"n": ri + 1, "event": event, "label": label, "cells": {}}
        for cell, files in rendered.items():
            out_files = []
            for fname, x, cred in files:
                x = trim_to_onset(match(x, target))  # the limiter can move the envelope's peak: put the onset back at 2 ms
                x[:48] *= np.linspace(0, 1, 48)
                sf.write(OUT / fname, x.astype(np.float32), SR, subtype="PCM_16")
                out_files.append({"f": "snd/" + fname, "src": cred})
            row["cells"][cell] = out_files
        page.append(row)
        print(f"{ri + 1:2d} {event:22s} cells {''.join(cells.keys())}  target {target:6.1f} LUFS (quietest before {quiet:6.1f})")
    js = "// written by tools/sound/build_r9_sfx_pick.py\nwindow.SFX_ROWS = " + json.dumps(page, indent=1) + ";\n"
    (OUT.parent / "data.js").write_text(js, encoding="utf-8")


if __name__ == "__main__":
    main()
