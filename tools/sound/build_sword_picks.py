"""Run 05 lane B: build the Ferrum (sword) combat sounds from the picked source files.

One script is the single source of truth: it trims / normalises / writes the wavs, then writes
  audio/sfx/PICKS.md          (table of every picked file)
  data/attack_sounds.json     (registry the code reads)
Re-run it any time; it overwrites only the files named in PICKS below.

Sources (read-only): Helton Yan Pixel Combat (CC BY 4.0) and our ElevenLabs stems in
audio/_source/elevenlabs (git-ignored). Picked by file name, length and level; nobody listened.

  python tools/sound/build_sword_picks.py
"""
from __future__ import annotations

import json
import re
from math import gcd
from pathlib import Path

import numpy as np
import soundfile as sf
from scipy.signal import resample_poly

ROOT = Path(__file__).resolve().parents[2]
EL_ROOT = ROOT / "audio" / "_source" / "elevenlabs"
PC_ROOT = Path(
    r"C:\Users\gaige\calamity-assets\vetted_8nov\sound\_extracted\Helton_Yans_Pixel_Combat_-_Single_Files"
)
OUT_SR = 48000
LIC_EL = "ElevenLabs generated (SFX v3), in-game use only"
LIC_PC = "CC BY 4.0 Helton Yan"

# role -> (target peak dBFS, fade_in ms, fade_out ms, silence-trim threshold dB below peak at start)
ROLE_NORM: dict[str, tuple[float, float]] = {"whoosh": (-6.0, -38.0), "hit": (-3.0, -46.0)}

# Run 05 B-s2: the transient lands ON the frame. The "onset" of a file is the first moment its 2 ms RMS envelope reaches ONSET_DB below the
# envelope's own peak (whoosh -6 dB: the swish is clearly there; hit -12 dB: the crack, even when the thump swells later). The copies are
# trimmed so the onset sits PRE_ROLL_MS after the file's first sample (nothing before it is kept), then a short fade-in. A test reads the
# real wav data and fails when a picked file's onset is later than ONSET_MAX_MS (about one frame). Originals stay in audio/_source.
ONSET_DB: dict[str, float] = {"whoosh": -6.0, "hit": -12.0}
PRE_ROLL_MS: dict[str, float] = {"whoosh": 5.0, "hit": 3.0}
ONSET_MAX_MS: float = 17.0  # one frame at 60 Hz; the checker and the test use the same number
ENV_WIN_MS: float = 2.0


def onset_ms(mono: np.ndarray, sr: int, kind: str) -> float:
    """Time (ms) at which the 2 ms RMS envelope first reaches ONSET_DB[kind] below its own peak."""
    w = max(1, int(sr * ENV_WIN_MS / 1000.0))
    env = np.sqrt(np.convolve(mono.astype(np.float64) ** 2, np.ones(w) / w, mode="same"))
    pk = float(env.max())
    if pk <= 0.0:
        return 0.0
    return 1000.0 * float(np.argmax(env >= pk * 10 ** (ONSET_DB[kind] / 20.0))) / sr

# new_name: (source, relative path, role kind, max duration s, why)
# source "EL" = audio/_source/elevenlabs/<rel>; "PC" = Pixel Combat file name.
PICKS: dict[str, tuple[str, str, str, float, str]] = {
    # ---- whoosh: light (slash 1, air slash) ----
    "fx_whoosh_sword_light_01": ("PC", "WHSH_MOVEMENT-Simple Whoosh_HY_PC-001.wav", "whoosh", 0.22, "plain short whoosh named Simple Whoosh, 0.19 s active, peak 69 ms"),
    "fx_whoosh_sword_light_02": ("EL", "impacts/dagger_whoosh/dagger_whoosh_v04.wav", "whoosh", 0.22, "thin fast blade swish (ElevenLabs dagger whoosh), 0.18 s active, peak 35 ms"),
    "fx_whoosh_sword_light_03": ("PC", "WHSH_MOVEMENT-Simple Whoosh_HY_PC-003.wav", "whoosh", 0.22, "plain short whoosh named Simple Whoosh, 0.19 s active"),
    "fx_whoosh_sword_light_04": ("PC", "SWSH_MOVEMENT-Bamboo Whip_HY_PC-004.wav", "whoosh", 0.22, "bamboo whip = crisp snap-swish, 0.19 s, mid-bright"),
    # ---- whoosh: medium (slash 2, up slash) ----
    "fx_whoosh_sword_medium_01": ("EL", "impacts/sword_swing_power/sword_swing_power_v07.wav", "whoosh", 0.32, "named sword swing power, 0.29 s active, snappiest of the set"),
    "fx_whoosh_sword_medium_02": ("EL", "impacts/sword_swing_power/sword_swing_power_v02.wav", "whoosh", 0.36, "sword swing power, 2.2 kHz body, peak 0.13 s"),
    "fx_whoosh_sword_medium_03": ("EL", "impacts/sword_swing_power/sword_swing_power_v03.wav", "whoosh", 0.38, "sword swing power, whoosh-shaped (low front-load), 0.36 s"),
    "fx_whoosh_sword_medium_04": ("EL", "impacts/sword_swing_power/sword_swing_power_v04.wav", "whoosh", 0.40, "sword swing power, 1.9 kHz, a little longer for the up slash"),
    # ---- whoosh: heavy (slash 3, dash slash) ----
    "fx_whoosh_sword_heavy_01": ("EL", "ferrum_sword/ferrum_swing_heavy/ferrum_swing_heavy_v01.wav", "whoosh", 0.40, "the Ferrum heavy swing (deep whoosh + metal ring), 0.35 s active"),
    "fx_whoosh_sword_heavy_02": ("EL", "ferrum_sword/ferrum_finisher_swing/ferrum_finisher_swing_v01.wav", "whoosh", 0.34, "Ferrum finisher swing, peak at 0.12 s"),
    "fx_whoosh_sword_heavy_03": ("EL", "ferrum_sword/ferrum_finisher_swing/ferrum_finisher_swing_v03.wav", "whoosh", 0.40, "Ferrum finisher swing, whoosh-shaped (front-load 0.32)"),
    "fx_whoosh_sword_heavy_04": ("EL", "ferrum_sword/ferrum_finisher_swing/ferrum_finisher_swing_v04.wav", "whoosh", 0.46, "Ferrum finisher swing, lowest centroid (2.2 kHz), longest"),
    # ---- whoosh: dash air layer (dash slash, under the heavy swing) ----
    "fx_whoosh_sword_dash_01": ("PC", "WHSH_MOVEMENT-Windy Swipy_HY_PC-002.wav", "whoosh", 0.50, "windy swipe, peak at 0.13 s = speed rush under the swing"),
    "fx_whoosh_sword_dash_02": ("PC", "WHSH_MOVEMENT-Windy Swipy_HY_PC-004.wav", "whoosh", 0.50, "windy swipe, peak at 0.12 s"),
    "fx_whoosh_sword_dash_03": ("PC", "WHSH_MOVEMENT-Windy Swipy_HY_PC-001.wav", "whoosh", 0.50, "windy swipe, peak at 0.21 s (slower build)"),
    # ---- whoosh: down / pogo ----
    "fx_whoosh_sword_down_01": ("PC", "SWSH_MOVEMENT-Bamboo Whip_HY_PC-002.wav", "whoosh", 0.22, "short bamboo whip = quick downward stab swish"),
    "fx_whoosh_sword_down_02": ("PC", "SWSH_MOVEMENT-Bamboo Whip_HY_PC-006.wav", "whoosh", 0.22, "short bamboo whip, 0.20 s"),
    "fx_whoosh_sword_down_03": ("PC", "WHSH_MOVEMENT-Simple Whoosh_HY_PC-005.wav", "whoosh", 0.22, "Simple Whoosh, 0.19 s"),
    # ---- hit: light (slash 1, air slash) ----
    "fx_hit_sword_light_01": ("EL", "ferrum_sword/ferrum_hit_flesh/ferrum_hit_flesh_v03.wav", "hit", 0.30, "Ferrum flesh hit: metal transient + wet thud, attack at start (peak 36 ms)"),
    "fx_hit_sword_light_02": ("EL", "ferrum_sword/ferrum_hit_flesh/ferrum_hit_flesh_v01.wav", "hit", 0.30, "Ferrum flesh hit, brightest (5.3 kHz), peak 22 ms"),
    "fx_hit_sword_light_03": ("PC", "DSGNMisc_MELEE-Sword Slash_HY_PC-002.wav", "hit", 0.30, "named Sword Slash, front-loaded (0.75), 5.6 kHz cut"),
    "fx_hit_sword_light_04": ("PC", "DSGNMisc_MELEE-Sword Slash_HY_PC-005.wav", "hit", 0.30, "named Sword Slash, 4.8 kHz = a bit darker"),
    # ---- hit: medium (slash 2, up slash) ----
    "fx_hit_sword_medium_01": ("EL", "impacts/sword_hit_heavy/sword_hit_heavy_v02.wav", "hit", 0.40, "named sword hit heavy, front-loaded (0.74), peak 55 ms"),
    "fx_hit_sword_medium_02": ("EL", "impacts/sword_hit_heavy/sword_hit_heavy_v04.wav", "hit", 0.38, "sword hit heavy, most front-loaded (0.80), 7.4 kHz crunch"),
    "fx_hit_sword_medium_03": ("EL", "impacts/sword_hit_heavy/sword_hit_heavy_v03.wav", "hit", 0.40, "sword hit heavy, fast attack (5 ms to -10 dB), peak 96 ms"),
    "fx_hit_sword_medium_04": ("EL", "impacts/sword_hit_heavy/sword_hit_heavy_v08.wav", "hit", 0.42, "sword hit heavy, front 0.61, peak 72 ms"),
    # ---- hit: finisher (slash 3) ----
    "fx_hit_sword_finisher_01": ("EL", "impacts/sword_finisher_hit/sword_finisher_hit_v02.wav", "hit", 0.75, "named sword finisher hit: crack + low thump + tail, earliest peak (68 ms)"),
    "fx_hit_sword_finisher_02": ("EL", "impacts/sword_finisher_hit/sword_finisher_hit_v04.wav", "hit", 0.75, "sword finisher hit, peak 93 ms, 1.7 kHz"),
    "fx_hit_sword_finisher_03": ("EL", "impacts/sword_finisher_hit/sword_finisher_hit_v05.wav", "hit", 0.75, "sword finisher hit, brighter (3.0 kHz) for variety"),
    "fx_hit_sword_finisher_04": ("EL", "impacts/sword_finisher_hit/sword_finisher_hit_v07.wav", "hit", 0.75, "sword finisher hit, bright (4.0 kHz), fastest attack of the finishers (22 ms)"),
    # ---- hit: dash slash ----
    "fx_hit_sword_dash_01": ("EL", "impacts/dash_slash_hit/dash_slash_hit_v01.wav", "hit", 0.60, "named dash slash hit, 5.6 kHz, peak 70 ms, 0.65 s active"),
    "fx_hit_sword_dash_02": ("EL", "impacts/dash_slash_hit/dash_slash_hit_v04.wav", "hit", 0.58, "dash slash hit, 6.5 kHz, 0.58 s"),
    "fx_hit_sword_dash_03": ("EL", "impacts/combo_finisher_sting/combo_finisher_sting_v01.wav", "hit", 0.60, "combo finisher sting (manifest: finisher sweetener), 4 ms attack, peak 35 ms"),
    # ---- layer: body thump ----
    "fx_hit_sword_body_01": ("EL", "impacts/sub_punch/sub_punch_v01.wav", "hit", 0.30, "sub punch: 1.0 kHz centroid, peak at 11 ms = low thump"),
    "fx_hit_sword_body_02": ("EL", "impacts/sub_punch/sub_punch_v03.wav", "hit", 0.30, "sub punch, 0.9 kHz"),
    "fx_hit_sword_body_03": ("EL", "impacts/sub_punch/sub_punch_v02.wav", "hit", 0.32, "sub punch, 1.3 kHz, loudest RMS"),
    "fx_hit_sword_body_04": ("EL", "impacts/stone_hit/stone_hit_v02.wav", "hit", 0.30, "stone hit, 0.68 kHz = deepest dull thud"),
    # ---- layer: heavy body (finisher, dash slash) ----
    "fx_hit_sword_bodyheavy_01": ("EL", "combat/impact_heavy_body/impact_heavy_body_v01.wav", "hit", 0.60, "named impact heavy body (for finishers): deep boom, 89 ms lead trimmed"),
    "fx_hit_sword_bodyheavy_02": ("EL", "impacts/boss_stagger/boss_stagger_v03.wav", "hit", 0.50, "boss stagger, 0.8 kHz centroid, peak 12 ms"),
    "fx_hit_sword_bodyheavy_03": ("EL", "impacts/boss_stagger/boss_stagger_v04.wav", "hit", 0.60, "boss stagger, 0.78 kHz, longer tail"),
    # ---- layer: crack transient ----
    "fx_hit_sword_crack_01": ("EL", "combat/hit_crack_accent/hit_crack_accent_v01.wav", "hit", 0.20, "named hit crack accent (heavy hits only), peak 13 ms, was -14 dBFS so boosted"),
    "fx_hit_sword_crack_02": ("EL", "impacts/bone_crack/bone_crack_v01.wav", "hit", 0.20, "bone crack, 5.8 kHz, peak at 0 ms"),
    "fx_hit_sword_crack_03": ("EL", "impacts/bone_crack/bone_crack_v03.wav", "hit", 0.24, "bone crack, 4.3 kHz, front 0.81"),
    "fx_hit_sword_crack_04": ("PC", "FGHTImpt_HIT-Strong Smack_HY_PC-004.wav", "hit", 0.20, "Strong Smack, 4.9 kHz, 0.23 s"),
    # ---- hit: pogo bounce ----
    "fx_hit_sword_pogo_01": ("EL", "ferrum_sword/ferrum_pogo_bounce/ferrum_pogo_bounce_v02.wav", "hit", 0.35, "Ferrum pogo bounce (the best level of the three, -12.6 dBFS raw)"),
    "fx_hit_sword_pogo_02": ("EL", "ferrum_sword/ferrum_pogo_bounce/ferrum_pogo_bounce_v03.wav", "hit", 0.35, "Ferrum pogo bounce, 5.3 kHz (quiet raw, boosted)"),
    "fx_hit_sword_pogo_03": ("PC", "FGHTImpt_MELEE-Kick Block_HY_PC-003.wav", "hit", 0.32, "Kick Block = solid thwack bounce, 6.1 kHz (fallback beside the quiet ElevenLabs takes)"),
}

# registry: id -> list of layers (pool suffix, db). Pools = files fx_<kind>_sword_<pool>_NN.
SOUNDS: dict[str, list[tuple[str, str, float]]] = {
    # attack id: [(kind "whoosh"|"hit", pool, db), ...] ; whoosh and hit entries are split below
    "ferrum_slash_1": [("whoosh", "light", -9.0), ("hit", "light", -2.0), ("hit", "body", -12.0)],
    "ferrum_slash_2": [("whoosh", "medium", -8.0), ("hit", "medium", -1.0), ("hit", "body", -10.0)],
    "ferrum_slash_3": [("whoosh", "heavy", -6.0), ("hit", "finisher", 0.0), ("hit", "bodyheavy", -6.0), ("hit", "crack", -8.0)],
    "ferrum_air_slash": [("whoosh", "light", -9.0), ("hit", "light", -2.5), ("hit", "body", -12.0)],
    "ferrum_up_slash": [("whoosh", "medium", -8.0), ("hit", "medium", -1.5), ("hit", "body", -10.0)],
    "ferrum_pogo": [("whoosh", "down", -9.0), ("hit", "pogo", -1.0), ("hit", "body", -10.0)],
    "ferrum_dash_slash": [("whoosh", "heavy", -7.0), ("whoosh", "dash", -10.0), ("hit", "dash", 0.0), ("hit", "bodyheavy", -8.0), ("hit", "crack", -9.0)],
}


def _read(src: str, rel: str) -> tuple[np.ndarray, int]:
    path = (EL_ROOT / rel) if src == "EL" else (PC_ROOT / rel)
    data, sr = sf.read(str(path), always_2d=True, dtype="float64")
    return data.mean(axis=1), sr


def _process(mono: np.ndarray, sr: int, kind: str, max_dur: float) -> tuple[np.ndarray, bool]:
    if sr != OUT_SR:
        g = gcd(sr, OUT_SR)
        mono = resample_poly(mono, OUT_SR // g, sr // g)
    peak = float(np.max(np.abs(mono)))
    target_db, start_thr_db = ROLE_NORM[kind]
    thr = peak * 10 ** (start_thr_db / 20)
    idx = np.where(np.abs(mono) > thr)[0]
    start = max(0, int(idx[0]) - int(0.001 * OUT_SR))
    first_start = start
    # B-s2: cut everything before the onset (keep PRE_ROLL_MS of it) so the transient lands within a frame of the event
    on = int(onset_ms(mono, OUT_SR, kind) / 1000.0 * OUT_SR)
    start = max(start, on - int(PRE_ROLL_MS[kind] / 1000.0 * OUT_SR))
    # end: last sample above -50 dB of peak, or max duration
    end_thr = peak * 10 ** (-50 / 20)
    idx_e = np.where(np.abs(mono) > end_thr)[0]
    end = int(idx_e[-1]) + 1
    cap = first_start + int(max_dur * OUT_SR)  # the cap counts from the old start, so a trimmed copy is never longer than before
    capped = end > cap
    end = min(end, cap)
    if end - start < int(0.04 * OUT_SR):  # a sound that only swells at its very end (a reverse whoosh) cannot be onset-trimmed: keep it whole
        start = first_start
    seg = mono[start:end].copy()
    n = len(seg)
    fi = int(0.004 * OUT_SR)
    fo = int((0.030 if capped else 0.005) * OUT_SR)
    fo = min(fo, n // 2)
    fi = min(fi, n // 2)
    seg[:fi] *= np.linspace(0.0, 1.0, fi, endpoint=False)
    seg[n - fo :] *= np.linspace(1.0, 0.0, fo)
    pk = float(np.max(np.abs(seg)))
    seg *= 10 ** (target_db / 20) / pk
    return seg, capped


def _stats(seg: np.ndarray, kind: str) -> dict[str, float]:
    pk = float(np.max(np.abs(seg)))
    rms = float(np.sqrt(np.mean(seg**2)))
    spec = np.abs(np.fft.rfft(seg * np.hanning(len(seg))))
    freqs = np.fft.rfftfreq(len(seg), 1.0 / OUT_SR)
    return {
        "dur": len(seg) / OUT_SR,
        "peak_db": 20 * np.log10(pk),
        "rms_db": 20 * np.log10(max(rms, 1e-9)),
        "peak_ms": 1000.0 * float(np.argmax(np.abs(seg))) / OUT_SR,
        "onset_ms": onset_ms(seg, OUT_SR, kind),
        "attack_ms": 1000.0 * float(np.argmax(np.abs(seg) >= 0.316 * pk)) / OUT_SR,
        "cent": float((spec * freqs).sum() / max(spec.sum(), 1e-12)),
    }


def pool_files(kind: str, pool: str) -> list[str]:
    pre = f"fx_{kind}_sword_{pool}_"
    return sorted(n for n in PICKS if n.startswith(pre) and n[len(pre) :].isdigit())


def main() -> None:
    out_dirs = {"whoosh": ROOT / "audio" / "sfx" / "sword", "hit": ROOT / "audio" / "sfx" / "impact"}
    for d in out_dirs.values():
        d.mkdir(parents=True, exist_ok=True)
    info: dict[str, dict] = {}
    for name, (src, rel, kind, max_dur, why) in PICKS.items():
        mono, sr = _read(src, rel)
        seg, capped = _process(mono, sr, kind, max_dur)
        out = out_dirs[kind] / f"{name}.wav"
        sf.write(str(out), seg.astype(np.float32), OUT_SR, subtype="PCM_16")
        st = _stats(seg, kind)
        st["capped"] = capped
        info[name] = st
        print(f"{name:32s} {st['dur']:.3f}s peak {st['peak_db']:.1f} rms {st['rms_db']:.1f} pk@{st['peak_ms']:.0f}ms onset@{st['onset_ms']:.0f}ms cent {st['cent']:.0f}{' CAP' if capped else ''}")

    # registry
    sounds: dict[str, dict] = {}
    for aid, layers in SOUNDS.items():
        wh = [{"files": pool_files(k, p), "db": db} for (k, p, db) in layers if k == "whoosh"]
        ht = [{"files": pool_files(k, p), "db": db} for (k, p, db) in layers if k == "hit"]
        sounds["whoosh_" + aid] = {"layers": wh}
        sounds["hit_" + aid] = {"layers": ht}
    reg = {
        "_note": (
            "Run 05 lane B sword sounds. Each id -> layers; each layer = a pool of bare file names (no extension, found by "
            "MoveRunner.sfx_path in audio/sfx/<dir>/) played round robin, never the same one twice in a row, plus db gain. "
            "Pitch +/-5% is added by the code. Files were picked by name, length and level, not by ear. "
            "Built by tools/sound/build_sword_picks.py; checked by tools/sound/check_picks.py."
        ),
        "sounds": sounds,
    }
    (ROOT / "data").mkdir(exist_ok=True)
    text = json.dumps(reg, indent=2)
    # keep each file pool on one line so the registry stays readable
    text = re.sub(
        r'\[\s+("[^"\]]*"(?:,\s+"[^"\]]*")*)\s+\]',
        lambda m: "[" + re.sub(r"\s*\n\s*", " ", m.group(1)) + "]",
        text,
    )
    (ROOT / "data" / "attack_sounds.json").write_text(text + "\n", encoding="utf-8")

    # PICKS.md
    L: list[str] = []
    L.append("# Sword (Ferrum) sound picks, Run 05 lane B\n")
    L.append(
        "Picked by file name, length, peak/RMS and spectral centroid; **nobody listened to these**. Files are trimmed "
        "(start at the first audible sample, tail cut at -50 dB or a max length with a 30 ms fade), 5 ms fades, mono 48 kHz 16-bit, "
        "peak -6 dBFS (whooshes) or -3 dBFS (hits and layers). Source files are never edited. Pitch is added by the code, not baked. "
        "Built by `tools/sound/build_sword_picks.py` (re-run to rebuild, it also rewrites this file and `data/attack_sounds.json`).\n"
    )
    L.append(
        "Licences: **CC BY 4.0 Helton Yan** = Pixel Combat (credit in `CREDITS.md`); **ElevenLabs generated** = our own "
        "`audio/_source/elevenlabs` takes (in-game use only; confirm the paid plan before a Steam release).\n"
    )
    L.append("| New file | Source | Original | Dur s | Peak dBFS | Onset ms | Peak at ms | Role | Licence | Why |")
    L.append("|---|---|---|---|---|---|---|---|---|---|")
    for name, (src, rel, kind, _m, why) in PICKS.items():
        st = info[name]
        pack = "ElevenLabs stem" if src == "EL" else "Helton Yan Pixel Combat"
        role = name[len("fx_") :].replace("_sword", "").replace("_", " ")
        folder = "sword/" if kind == "whoosh" else "impact/"
        L.append(
            f"| `{folder}{name}.wav` | {pack} | `{rel}` | {st['dur']:.2f} | {st['peak_db']:.1f} | {st['onset_ms']:.0f} | {st['peak_ms']:.0f} | {role} | "
            f"{LIC_EL if src == 'EL' else LIC_PC} | {why} |"
        )
    L.append("\n## Registry (`data/attack_sounds.json`)\n")
    L.append("Two ids per attack (`whoosh_<attack>` on the swing, `hit_<attack>` on contact). Layer = pool (files, round robin) at db.\n")
    L.append("| Attack | whoosh layers | hit layers |")
    L.append("|---|---|---|")
    for aid, layers in SOUNDS.items():
        wh = ", ".join(f"{p} {db:+.0f} dB" for (k, p, db) in layers if k == "whoosh")
        ht = ", ".join(f"{p} {db:+.0f} dB" for (k, p, db) in layers if k == "hit")
        L.append(f"| `{aid}` | {wh} | {ht} |")
    L.append("\n## Pools (file -> count)\n")
    pools: dict[tuple[str, str], list[str]] = {}
    for n in PICKS:
        parts = n.split("_")  # fx kind sword pool NN
        pools.setdefault((parts[1], parts[3]), []).append(n)
    for (k, p), names in pools.items():
        L.append(f"- **{k} {p}** ({len(names)}): " + ", ".join(f"`{n}`" for n in names))
    L.append(
        "\nTiming (Run 05 B-s2): every copy is cut so its **onset** (the 2 ms RMS envelope first reaches -6 dB of its own peak for a whoosh, -12 dB for a hit) "
        f"is about 5 ms after the first sample and never later than {ONSET_MAX_MS:.0f} ms (one frame). Play the whoosh on the smear frame and the hit layers on the "
        "contact frame; the sound's transient is then on that frame. 'Peak at ms' is the file's loudest sample and can still be later (a thump that swells): "
        "the onset is what the ear takes as the event. `tools/sound/check_picks.py` and `tests/r5_b4_test.gd` fail when an onset is late."
    )
    (ROOT / "audio" / "sfx" / "PICKS.md").write_text("\n".join(L) + "\n", encoding="utf-8")
    print(f"built {len(PICKS)} files, {len(sounds)} ids")


if __name__ == "__main__":
    main()
