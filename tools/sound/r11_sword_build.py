#!/usr/bin/env python3
"""Run 11 lane A (GG 10 Nov: "the sword doesn't feel threatening or powerful"): two new candidate sets (B, C) for the sword's attack sounds,
layered offline from the packs on disk (Helton Yan Pixel Combat + Old-School Shonen SFX, CC BY with credit, docs/LICENSES.md), each
loudness-matched to the current set (A) of the same job, heavy jobs a little louder. Nobody on the build team can hear: every file is measured
(integrated LUFS, true-ish peak, share of energy under 150 Hz) and described in one line; GG picks by ear on proofs/sfx_pick_sword/index.html.

  python tools/sound/r11_sword_build.py            # writes audio/sfx/sword/r11_sw_<kind>_<set>_<n>.wav + proofs/sfx_pick_sword/report.json

Jobs (kinds): whoosh_light (hit 1, air), whoosh_medium (hit 2, up, spin), whoosh_heavy (hit 3, dash slash, cleave, reaper),
hit_light (hits 1/2, air, up, pogo), hit_heavy (hit 3, dash slash, reaper), hit_crit, cleave_slam (the Charged Cleave: the biggest).
  B "steel and weight": the pack's cloth swing with a sharp blade transient on top and the same swing an octave down under it (the body);
    hits = a blade-on-metal ring + a gore pierce (flesh) + a bass thump.
  C "brutal": a wind swish with a short synthetic low sweep under it (110 -> 45 Hz) and a sand-swipe attack; hits = a gore crunch
    + a strong punch + a low thud, a darker metal tail.
"""
from __future__ import annotations

import json
from pathlib import Path

import numpy as np
import pyloudnorm as pyln
import soundfile as sf
from scipy.signal import butter, resample_poly, sosfilt

ROOT = Path(__file__).resolve().parents[2]
PACK = Path(r"C:\Users\gaige\calamity-assets\vetted_8nov\sound\_extracted")
PC = PACK / "Helton_Yans_Pixel_Combat_-_Single_Files"
SH = PACK / "Helton_Yans_Old-School_Shonen_SFX"
OUT = ROOT / "audio" / "sfx" / "sword"
REPORT = ROOT / "proofs" / "sfx_pick_sword" / "report.json"
SR = 48000
VARIANTS = 3


def load(p: Path) -> np.ndarray:
    x, sr = sf.read(str(p), always_2d=True)
    m = x.mean(axis=1)
    if sr != SR:
        g = np.gcd(sr, SR)
        m = resample_poly(m, SR // g, sr // g)
    return m.astype(np.float64)


def pc(name: str, n: int) -> np.ndarray:
    return load(PC / f"{name}_HY_PC-{n:03d}.wav")


def sh(name: str) -> np.ndarray:
    return load(SH / f"{name}.wav")


def lp(x: np.ndarray, hz: float) -> np.ndarray:
    return sosfilt(butter(4, hz, "low", fs=SR, output="sos"), x)


def hp(x: np.ndarray, hz: float) -> np.ndarray:
    return sosfilt(butter(4, hz, "high", fs=SR, output="sos"), x)


def octave_down(x: np.ndarray) -> np.ndarray:
    return resample_poly(x, 2, 1)  # twice as long, an octave lower when played at SR


def trim(x: np.ndarray, secs: float) -> np.ndarray:
    n = int(secs * SR)
    y = x[:n].copy()
    f = min(len(y), int(0.03 * SR))
    if f > 0:
        y[-f:] *= np.linspace(1.0, 0.0, f)
    return y


def head(x: np.ndarray, secs: float) -> np.ndarray:
    """The first `secs` of x with a 5 ms fade out: the sharp start of a sound."""
    return trim(x, secs)


def mix(*parts: tuple[np.ndarray, float, float]) -> np.ndarray:
    """(signal, gain dB, offset s) -> one signal."""
    end = max(int(off * SR) + len(s) for s, _, off in parts)
    y = np.zeros(end)
    for s, db, off in parts:
        o = int(off * SR)
        y[o:o + len(s)] += s * 10 ** (db / 20.0)
    return y


def sweep(f0: float, f1: float, secs: float) -> np.ndarray:
    t = np.arange(int(secs * SR)) / SR
    f = np.geomspace(f0, f1, len(t))
    ph = 2 * np.pi * np.cumsum(f) / SR
    env = np.minimum(1.0, t / 0.008) * np.exp(-t / (secs * 0.45))
    return np.sin(ph) * env


def lufs(x: np.ndarray) -> float:
    m = pyln.Meter(SR, block_size=min(0.4, len(x) / SR * 0.99))
    return float(m.integrated_loudness(x))


def finish(x: np.ndarray, target_lufs: float) -> np.ndarray:
    x = x - np.mean(x)
    lim = 10 ** (-1.0 / 20.0)
    for _ in range(4):  # loudness to the target, then a unity-gain soft clip so nothing peaks above -1 dBFS; repeat until both hold
        l = lufs(x)
        if np.isfinite(l):
            x = x * 10 ** ((target_lufs - l) / 20.0)
        if np.abs(x).max() > lim:
            x = lim * np.tanh(x / lim)
    return x


def low_share(x: np.ndarray) -> float:
    X = np.abs(np.fft.rfft(x)) ** 2
    fr = np.fft.rfftfreq(len(x), 1 / SR)
    return float(X[fr < 150].sum() / max(X.sum(), 1e-12))


def a_level(globs: list[str]) -> float:
    vals = []
    for g in globs:
        for f in sorted((ROOT / "audio" / "sfx").glob(g)):
            vals.append(lufs(load(f)))
    return float(np.mean(vals))


# ---------------------------------------------------------------- the two sets
def whoosh_b(weight: int, i: int) -> np.ndarray:
    swing = sh(f"FGHTClth_Anime Swing {1 + (i + weight) % 5}")
    blade = pc("DSGNMisc_MELEE-Sword Slash", 1 + (i + 2 * weight) % 6)
    body = lp(octave_down(swing), 320.0)
    return mix((trim(swing, 0.30 + 0.05 * weight), 0.0, 0.0), (hp(head(blade, 0.06), 1800.0), -4.0 + weight, 0.0),
               (trim(body, 0.32 + 0.05 * weight), -6.0 + 3.0 * weight, 0.01))


def whoosh_c(weight: int, i: int) -> np.ndarray:
    swish = pc("WHSH_MOVEMENT-Wind Sweep Swish", 1 + (i + weight) % 6)
    attack = pc("WHSH_MOVEMENT-Sand Swipe", 1 + (i + 3 * weight) % 6)
    low = sweep(110.0, 45.0, 0.14 + 0.04 * weight)
    return mix((trim(swish, 0.28 + 0.05 * weight), 0.0, 0.0), (hp(head(attack, 0.05), 2500.0), -3.0, 0.0),
               (low, -17.0 + 3.5 * weight, 0.015))


def hit_b(weight: int, i: int) -> np.ndarray:
    metal = pc("DSGNMisc_MELEE-Bit Sword", 1 + (i + weight) % 6)
    flesh = pc("DSGNMisc_HIT-Gore Pierce", 1 + (i + 2 * weight) % 6)
    thump = lp(pc("DSGNImpt_EXPLOSION-Bass Hit", 1 + (i + weight) % 6), 180.0)
    return mix((hp(trim(metal, 0.22), 900.0), -2.0, 0.0), (trim(flesh, 0.25 + 0.05 * weight), -1.0, 0.004),
               (trim(thump, 0.30 + 0.1 * weight), -4.0 + 3.0 * weight, 0.0))


def hit_c(weight: int, i: int) -> np.ndarray:
    crunch = pc("DSGNMisc_HIT-Mecha Gore Cruncher", 1 + (i + weight) % 6)
    punch = pc("FGHTImpt_HIT-Strong Punch", 1 + (i + 2 * weight) % 6)
    thud = lp(pc("DSGNImpt_EXPLOSION-Thud", 1 + (i + weight) % 6), 160.0)
    ring = lp(hp(pc("DSGNMisc_HIT-Zap Metal", 1 + i % 6), 700.0), 5000.0)
    return mix((trim(crunch, 0.28), 0.0, 0.0), (trim(punch, 0.22), -3.0, 0.0), (trim(thud, 0.32 + 0.12 * weight), -3.0 + 3.0 * weight, 0.0),
               (trim(ring, 0.25), -9.0, 0.01))


def crit_b(i: int) -> np.ndarray:
    return mix((hit_b(2, i), 0.0, 0.0), (hp(trim(pc("DSGNTonl_MELEE-Sword Critical", 1 + i % 6), 0.45), 600.0), -3.0, 0.02))


def crit_c(i: int) -> np.ndarray:
    return mix((hit_c(2, i), 0.0, 0.0), (trim(pc("DSGNMisc_SKILL IMPACT-Critical Strike", 1 + i % 6), 0.5), -4.0, 0.02))


def slam(fn, i: int) -> np.ndarray:
    big = lp(pc("DSGNImpt_EXPLOSION-Bass Hit", 1 + (i + 3) % 6), 140.0)
    return mix((fn(2, i), 0.0, 0.0), (trim(big, 0.6), -2.0, 0.0), (sweep(70.0, 35.0, 0.35), -6.0, 0.0))


KINDS: dict[str, dict] = {
    # kind: A files (the current set the job plays), the boost over A (dB), and the B / C builders
    "whoosh_light": {"a": ["sword/fx_whoosh_sword_light_0*.wav"], "boost": 0.0, "b": lambda i: whoosh_b(0, i), "c": lambda i: whoosh_c(0, i)},
    "whoosh_medium": {"a": ["sword/fx_whoosh_sword_medium_0*.wav"], "boost": 0.5, "b": lambda i: whoosh_b(1, i), "c": lambda i: whoosh_c(1, i)},
    "whoosh_heavy": {"a": ["sword/fx_whoosh_sword_heavy_0*.wav"], "boost": 1.5, "b": lambda i: whoosh_b(2, i), "c": lambda i: whoosh_c(2, i)},
    "hit_light": {"a": ["r9/r9_hit_light_0*.wav"], "boost": 0.5, "b": lambda i: hit_b(0, i), "c": lambda i: hit_c(0, i)},
    "hit_heavy": {"a": ["r9/r9_hit_heavy_0*.wav"], "boost": 2.0, "b": lambda i: hit_b(2, i), "c": lambda i: hit_c(2, i)},
    "hit_crit": {"a": ["r9/r9_hit_crit_0*.wav"], "boost": 1.0, "b": crit_b, "c": crit_c},
    "cleave_slam": {"a": ["*/fx_hit_sword_finisher_0*.wav"], "boost": 2.5, "b": lambda i: slam(hit_b, i), "c": lambda i: slam(hit_c, i)},
}
WORDS: dict[str, str] = {
    "b": "steel and weight: a cloth swing with a sharp blade edge on top and the same swing an octave down under it; hits ring on metal, tear flesh, thump low",
    "c": "brutal: a wind swish over a short low sweep (110 to 45 Hz) with a gritty start; hits crunch (gore), punch, thud low, a dark metal tail",
}


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    REPORT.parent.mkdir(parents=True, exist_ok=True)
    rep: dict = {"sr": SR, "kinds": {}, "words": WORDS}
    for kind, k in KINDS.items():
        a_l = a_level(k["a"])
        target = a_l + float(k["boost"])
        row: dict = {"a_lufs": round(a_l, 1), "target_lufs": round(target, 1), "a_files": [], "b": [], "c": []}
        for g in k["a"]:
            for f in sorted((ROOT / "audio" / "sfx").glob(g)):
                x = load(f)
                row["a_files"].append({"file": str(f.relative_to(ROOT)).replace("\\", "/"), "lufs": round(lufs(x), 1),
                                       "peak": round(20 * np.log10(np.abs(x).max()), 1), "low": round(low_share(x) * 100, 1)})
        for s in ("b", "c"):
            for i in range(VARIANTS):
                y = finish(k[s](i), target)
                name = f"r11_sw_{kind}_{s}_{i + 1:02d}"
                sf.write(str(OUT / f"{name}.wav"), y.astype(np.float32), SR, subtype="PCM_16")
                row[s].append({"id": name, "file": f"audio/sfx/sword/{name}.wav", "lufs": round(lufs(y), 1),
                               "peak": round(20 * np.log10(np.abs(y).max()), 1), "low": round(low_share(y) * 100, 1),
                               "len_s": round(len(y) / SR, 2)})
        rep["kinds"][kind] = row
        print(f"{kind:14s} A {a_l:6.1f} LUFS -> target {target:6.1f}  B {[r['lufs'] for r in row['b']]} low {[r['low'] for r in row['b']]}%  "
              f"C {[r['lufs'] for r in row['c']]} low {[r['low'] for r in row['c']]}%")
    REPORT.write_text(json.dumps(rep, indent=1), encoding="utf-8")
    print("report:", REPORT)


if __name__ == "__main__":
    main()
