#!/usr/bin/env python3
"""Run 53 lane A: every NEW sound of R53 AUDIO, synthesized offline from seeded noise and damped modes (numpy + scipy; CC0 by construction:
nothing recorded, nothing sampled). ElevenLabs answered HTTP 401 at the start of the run (the key in the environment is rejected), so this is
the brief's fallback. Deterministic: the same seed writes the same bytes.

  python tools/r53a/synth.py            (writes audio/r53/<group>/<name>.wav; beds also as .ogg loops through ffmpeg)
  python tools/r53a/synth.py --list     (names only)

Levels: one-shots are peak-normalised to -3 dBFS like the locked foley (fx_foot_stone_*: peak -3, loudest-50 ms RMS about -16 dBFS);
beds to a loudest-second RMS of -20 dBFS (the game plays them 10-14 dB under the music, data/audio_r53/bank.json). Every file starts on its
first sample of sound (no lead-in) and ends in a 4 ms fade. Beds are seamless loops (the last 1.5 s crossfaded into the first).
"""
from __future__ import annotations

import subprocess
import sys
from pathlib import Path

import numpy as np
from scipy import signal
from scipy.io import wavfile

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "audio" / "r53"
SR = 48000


def _rng(seed: int) -> np.random.Generator:
    return np.random.default_rng(seed)


def bp(x: np.ndarray, lo: float, hi: float, order: int = 2) -> np.ndarray:
    sos = signal.butter(order, [lo, hi], btype="band", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def lp(x: np.ndarray, f: float, order: int = 2) -> np.ndarray:
    return signal.sosfilt(signal.butter(order, f, btype="low", fs=SR, output="sos"), x)


def hp(x: np.ndarray, f: float, order: int = 2) -> np.ndarray:
    return signal.sosfilt(signal.butter(order, f, btype="high", fs=SR, output="sos"), x)


def t_of(sec: float) -> np.ndarray:
    return np.arange(int(sec * SR)) / SR


def smooth_lfo(rng: np.random.Generator, sec: float, rate_hz: float, lo: float, hi: float) -> np.ndarray:
    """A slow random curve between lo and hi (cubic through random points every 1/rate s)."""
    n = int(sec * SR)
    k = max(4, int(sec * rate_hz) + 4)
    pts = rng.uniform(0.0, 1.0, k)
    xs = np.linspace(0, n, k)
    from scipy.interpolate import CubicSpline
    c = CubicSpline(xs, pts, bc_type="periodic" if False else "not-a-knot")(np.arange(n))
    c = (c - c.min()) / max(1e-9, (c.max() - c.min()))
    return lo + (hi - lo) * c


def brown(rng: np.random.Generator, n: int) -> np.ndarray:
    w = rng.standard_normal(n)
    b = np.cumsum(w)
    b = hp(b, 20.0, 1)
    return b / (np.abs(b).max() + 1e-9)


def pink(rng: np.random.Generator, n: int) -> np.ndarray:
    w = rng.standard_normal(n)
    # Paul Kellet's economy filter
    b = [0.049922035, -0.095993537, 0.050612699, -0.004408786]
    a = [1, -2.494956002, 2.017265875, -0.522189400]
    p = signal.lfilter(b, a, w)
    return p / (np.abs(p).max() + 1e-9)


def env_ad(n: int, att_s: float, dec_s: float) -> np.ndarray:
    t = np.arange(n) / SR
    a = np.clip(t / max(att_s, 1e-4), 0.0, 1.0)
    d = np.exp(-np.maximum(0.0, t - att_s) / max(dec_s, 1e-4))
    return a * d


def modes(freqs: list[float], decays: list[float], amps: list[float], sec: float, rng: np.random.Generator, detune: float = 0.0) -> np.ndarray:
    t = t_of(sec)
    y = np.zeros_like(t)
    for f, d, a in zip(freqs, decays, amps):
        f2 = f * (1.0 + rng.uniform(-detune, detune))
        y += a * np.sin(2 * np.pi * f2 * t + rng.uniform(0, 2 * np.pi)) * np.exp(-t / d)
    return y


def grains(rng: np.random.Generator, sec: float, count: int, lo: float, hi: float, shape: np.ndarray | None = None,
           grain_ms: tuple[float, float] = (0.2, 1.2)) -> np.ndarray:
    """count tiny noise grains spread over sec, density following `shape` (0..1 per sample), each band-limited lo..hi."""
    n = int(sec * SR)
    y = np.zeros(n)
    if shape is None:
        shape = np.ones(n)
    p = shape / shape.sum()
    at = rng.choice(n, size=count, p=p)
    for i in at:
        g = int(rng.uniform(*grain_ms) * SR / 1000.0)
        if i + g >= n or g < 4:
            continue
        y[i:i + g] += rng.standard_normal(g) * np.hanning(g) * rng.uniform(0.3, 1.0)
    return bp(y, lo, min(hi, SR / 2 - 100))


def finish(y: np.ndarray, peak_db: float = -3.0, fade_ms: float = 4.0) -> np.ndarray:
    y = np.asarray(y, dtype=np.float64)
    nz = np.flatnonzero(np.abs(y) > np.abs(y).max() * 0.02)
    if nz.size:
        y = y[max(0, nz[0] - 8):]
    f = int(fade_ms * SR / 1000.0)
    if f > 0 and y.size > f:
        y[-f:] *= np.linspace(1.0, 0.0, f)
    return y / (np.abs(y).max() + 1e-12) * (10 ** (peak_db / 20.0))


def breathe(y: np.ndarray, rng: np.random.Generator, sec: float, lo_hz: float = 650.0, hi_hz: float = 2400.0, top_hz: float = 3000.0,
            rate: float = 0.18, depth: tuple[float, float] = (0.32, 1.0), floor_hz: float = 110.0) -> np.ndarray:
    """The lead's polish (00:27): a bed that BREATHES, not a flat hiss: a slow swell (0.1-0.3 Hz) of the level and of a moving low-pass
    (lo..hi Hz, opening as it swells), then a fixed roll-off above top_hz (most energy 100 Hz - 2 kHz)."""
    n = y.size
    lfo = smooth_lfo(rng, sec, rate, 0.0, 1.0)[:n]
    out = np.zeros(n)
    blk = 1024
    zi = None
    for i in range(0, n, blk):
        fc = lo_hz + (hi_hz - lo_hz) * float(lfo[i])
        sos = signal.butter(2, fc, btype="low", fs=SR, output="sos")
        if zi is None:
            zi = signal.sosfilt_zi(sos) * 0.0
        seg, zi = signal.sosfilt(sos, y[i:i + blk], zi=zi)
        out[i:i + blk] = seg
    out = hp(lp(out, top_hz, 4), floor_hz, 2)  # nothing under ~100 Hz but the cavern's hum: a laptop hears none of it, headphones hear rumble
    return out * (depth[0] + (depth[1] - depth[0]) * lfo)


def loop_bed(y: np.ndarray, xfade_s: float = 1.5, rms_db: float = -20.0) -> np.ndarray:
    """Seamless loop: the tail crossfades (equal power) into the head; then the loudest second is set to rms_db."""
    x = int(xfade_s * SR)
    head = y[:x]
    tail = y[-x:]
    w = np.linspace(0.0, 1.0, x)
    body = y[x:-x].copy()
    joined = np.concatenate([tail * np.cos(w * np.pi / 2) + head * np.sin(w * np.pi / 2), body])
    sec = SR
    loud = max(np.sqrt(np.mean(joined[i:i + sec] ** 2)) for i in range(0, joined.size - sec, sec // 2))
    joined *= (10 ** (rms_db / 20.0)) / (loud + 1e-12)
    pk = np.abs(joined).max()
    if pk > 0.89:
        joined *= 0.89 / pk
    return joined


def echo(y: np.ndarray, taps: list[tuple[float, float]], tail_s: float = 0.6) -> np.ndarray:
    out = np.concatenate([y, np.zeros(int(tail_s * SR))])
    for d, g in taps:
        k = int(d * SR)
        out[k:k + y.size] += y * g
    return out


# ------------------------------------------------------------------ the sounds
def foot_snow(seed: int) -> np.ndarray:
    rng = _rng(seed)
    sec = rng.uniform(0.16, 0.22)
    n = int(sec * SR)
    t = np.arange(n) / SR
    heel = np.exp(-((t - 0.018) / 0.014) ** 2)
    toe = 0.7 * np.exp(-((t - rng.uniform(0.06, 0.085)) / 0.025) ** 2)
    shape = heel + toe + 0.05
    crunch = grains(rng, sec, int(rng.uniform(140, 220)), 1400, 7500, shape, (0.15, 0.9))
    body = lp(rng.standard_normal(n), 420, 2) * env_ad(n, 0.002, 0.03) * 0.9
    thump = np.sin(2 * np.pi * rng.uniform(85, 110) * t) * env_ad(n, 0.002, 0.025) * 0.35
    y = crunch * 1.0 + body * 0.25 + thump
    return finish(lp(y, 9000, 2))


def foot_ice(seed: int) -> np.ndarray:
    rng = _rng(seed)
    sec = 0.22
    n = int(sec * SR)
    t = np.arange(n) / SR
    click = hp(rng.standard_normal(n), 2500, 2) * env_ad(n, 0.0004, 0.0025)
    ring = modes([rng.uniform(1900, 2300), rng.uniform(3300, 3700), rng.uniform(5000, 5600)], [0.035, 0.025, 0.018], [0.35, 0.25, 0.15], sec, rng)
    scrape = bp(rng.standard_normal(n), 3000, 8000) * env_ad(n, 0.004, 0.035) * 0.25
    thump = lp(rng.standard_normal(n), 300, 2) * env_ad(n, 0.001, 0.02) * 0.6
    return finish(lp(click * 0.6 + ring + scrape + thump * 1.3, 6500, 2))  # 03:25: tamed (centroid 11 kHz read as a hiss beside the stone step's 1.2 kHz)


def foot_wood(seed: int) -> np.ndarray:
    rng = _rng(seed)
    sec = 0.26
    n = int(sec * SR)
    k = modes([rng.uniform(130, 160), rng.uniform(290, 330), rng.uniform(600, 660), rng.uniform(1080, 1200)], [0.06, 0.045, 0.03, 0.02],
              [1.0, 0.6, 0.35, 0.2], sec, rng, 0.02)
    tr = bp(rng.standard_normal(n), 600, 4000) * env_ad(n, 0.0005, 0.006) * 0.8
    y = k * env_ad(n, 0.001, 0.08) + tr
    if seed % 3 == 0:  # a creak on some boards
        ct = t_of(sec)
        f = 700 + 120 * np.sin(2 * np.pi * 9 * ct)
        creak = bp(signal.sawtooth(2 * np.pi * np.cumsum(f) / SR * 0.12) * 1.0, 500, 2200) * env_ad(n, 0.03, 0.06) * 0.12
        y = y + creak
    return finish(lp(y, 6000, 2))


def hit_ice(seed: int) -> np.ndarray:
    rng = _rng(seed)
    sec = 0.45
    n = int(sec * SR)
    burst = hp(rng.standard_normal(n), 1200, 2) * env_ad(n, 0.0003, 0.006)
    cr = np.zeros(n)
    cr += grains(rng, sec, 120, 2500, 9000, env_ad(n, 0.002, 0.05) + 0.01, (0.1, 0.6))
    tink = modes([rng.uniform(3100, 3500), rng.uniform(4400, 4900), rng.uniform(6200, 6800), rng.uniform(7600, 8200)], [0.12, 0.09, 0.07, 0.05],
                 [0.3, 0.25, 0.2, 0.12], sec, rng)
    return finish(lp(burst * 0.9 + cr * 0.9 + tink, 8000, 2))  # 03:25: tamed (centroid 10.8 kHz vs the locked hits' 6-7 kHz)


def hit_wood(seed: int) -> np.ndarray:
    rng = _rng(seed)
    sec = 0.35
    n = int(sec * SR)
    k = modes([rng.uniform(105, 125), rng.uniform(240, 280), rng.uniform(500, 560), rng.uniform(950, 1050)], [0.07, 0.05, 0.035, 0.025],
              [1.0, 0.7, 0.4, 0.25], sec, rng, 0.03)
    tr = bp(rng.standard_normal(n), 500, 5000) * env_ad(n, 0.0004, 0.008)
    sp = grains(rng, sec, 60, 1000, 5000, env_ad(n, 0.004, 0.03) + 0.01, (0.2, 1.0))
    return finish(k * env_ad(n, 0.001, 0.09) + tr * 0.8 + sp * 0.5)


def hit_stone(seed: int) -> np.ndarray:
    rng = _rng(seed)
    sec = 0.32
    n = int(sec * SR)
    t = np.arange(n) / SR
    chip = bp(rng.standard_normal(n), 800, 5200) * env_ad(n, 0.0004, 0.012)
    thud = np.sin(2 * np.pi * rng.uniform(80, 100) * t) * env_ad(n, 0.001, 0.05) * 0.8
    grit = grains(rng, sec, 90, 1500, 7000, env_ad(n, 0.003, 0.04) + 0.01, (0.1, 0.5))
    return finish(chip + thud + grit * 0.6)


def hit_hide(seed: int) -> np.ndarray:
    rng = _rng(seed)
    sec = 0.3
    n = int(sec * SR)
    t = np.arange(n) / SR
    body = lp(rng.standard_normal(n), 700, 2) * env_ad(n, 0.001, 0.035)
    f = np.linspace(rng.uniform(75, 90), 48, n)
    drop = np.sin(2 * np.pi * np.cumsum(f) / SR) * env_ad(n, 0.002, 0.06) * 0.9
    cloth = bp(rng.standard_normal(n), 1500, 4500) * env_ad(n, 0.002, 0.02) * 0.2
    return finish(body + drop + cloth)


def hit_tin(seed: int) -> np.ndarray:
    rng = _rng(seed)
    sec = 0.4
    n = int(sec * SR)
    base = rng.uniform(610, 680)
    k = modes([base, base * 2.32, base * 3.71, base * 5.13], [0.11, 0.08, 0.05, 0.035], [0.7, 0.5, 0.3, 0.2], sec, rng, 0.01)
    tr = hp(rng.standard_normal(n), 2000, 2) * env_ad(n, 0.0003, 0.004)
    return finish(k + tr * 0.6)


def hit_spirit(seed: int) -> np.ndarray:
    rng = _rng(seed)
    sec = 0.3
    n = int(sec * SR)
    noise = rng.standard_normal(n)
    out = np.zeros(n)
    hop = 480
    for i in range(0, n - hop, hop):  # a band that sweeps down 3.2 kHz -> 700 Hz
        fc = 3200 * (700 / 3200) ** (i / n)
        out[i:i + hop] = bp(noise[max(0, i - 2000):i + hop], fc * 0.7, fc * 1.4)[-hop:]
    return finish(out * env_ad(n, 0.006, 0.09))


def spot_creak(seed: int) -> np.ndarray:
    rng = _rng(seed)
    sec = rng.uniform(1.1, 1.6)
    n = int(sec * SR)
    t = np.arange(n) / SR
    f0 = rng.uniform(45, 70) * (1 + 0.25 * np.sin(2 * np.pi * rng.uniform(0.6, 1.1) * t + rng.uniform(0, 6)))
    pulses = signal.sawtooth(2 * np.pi * np.cumsum(f0) / SR)
    y = bp(pulses, 380, 1500) * np.sin(np.pi * np.clip(t / sec, 0, 1)) ** 1.5
    y = lp(y, 1800, 2)
    return finish(echo(y, [(0.11, 0.35), (0.23, 0.18), (0.37, 0.08)]), -6.0, 60.0)


def spot_rumble(seed: int) -> np.ndarray:
    rng = _rng(seed)
    sec = 3.2
    n = int(sec * SR)
    t = np.arange(n) / SR
    y = lp(brown(rng, n), 140, 3) * np.sin(np.pi * np.clip(t / sec, 0, 1)) ** 2
    y += lp(grains(rng, sec, 300, 200, 900, np.sin(np.pi * np.clip(t / sec, 0, 1)) ** 3 + 0.01, (2, 8)), 900) * 0.15
    return finish(y, -6.0, 200.0)


def spot_whistle(seed: int) -> np.ndarray:
    rng = _rng(seed)
    sec = 2.4
    n = int(sec * SR)
    t = np.arange(n) / SR
    noise = rng.standard_normal(n)
    out = np.zeros(n)
    hop = 480
    a, b, c = rng.uniform(800, 950), rng.uniform(1250, 1450), rng.uniform(900, 1050)
    for i in range(0, n - hop, hop):
        u = i / n
        fc = a + (b - a) * np.sin(np.pi * min(1.0, u * 1.6)) if u < 0.6 else b + (c - b) * (u - 0.6) / 0.4
        q = fc / 40.0
        out[i:i + hop] = bp(noise[max(0, i - 4000):i + hop], fc - q, fc + q)[-hop:]
    return finish(out * np.sin(np.pi * np.clip(t / sec, 0, 1)) ** 2, -6.0, 120.0)


def spot_drip(seed: int) -> np.ndarray:
    rng = _rng(seed)
    sec = 0.12
    n = int(sec * SR)
    f = np.linspace(rng.uniform(1000, 1300), rng.uniform(1700, 2100), n)
    y = np.sin(2 * np.pi * np.cumsum(f) / SR) * env_ad(n, 0.0005, 0.025)
    return finish(echo(y, [(0.09, 0.4), (0.17, 0.25), (0.26, 0.14), (0.38, 0.07)], 0.5), -6.0, 40.0)


def spot_slide(seed: int) -> np.ndarray:
    rng = _rng(seed)
    sec = 1.0
    n = int(sec * SR)
    t = np.arange(n) / SR
    shape = np.sin(np.pi * np.clip(t / sec, 0, 1)) ** 2 + 0.01
    y = lp(grains(rng, sec, 900, 400, 4000, shape, (0.5, 3.0)), 3000, 2)
    return finish(y, -6.0, 80.0)


def lantern_rattle(seed: int) -> np.ndarray:
    rng = _rng(seed)
    sec = 0.45
    n = int(sec * SR)
    y = np.zeros(n)
    for k in range(int(rng.uniform(4, 7))):  # small metal clinks of the cage and the chain, close together
        at = int(rng.uniform(0.0, 0.22) * SR)
        base = rng.uniform(1800, 2600)
        c = modes([base, base * 2.7, base * 4.1], [0.03, 0.02, 0.012], [0.6, 0.35, 0.2], sec, rng)
        c = c * (0.4 + 0.6 * (1.0 if k == 0 else rng.uniform(0.2, 0.7)))
        y[at:] += c[:n - at]
    return finish(y)


def bed_wind(seed: int, sec: float = 22.0) -> np.ndarray:
    rng = _rng(seed)
    n = int(sec * SR)
    base = lp(pink(rng, n), 900, 2) * smooth_lfo(rng, sec, 0.18, 0.45, 1.0)
    low = lp(brown(rng, n), 220, 2) * 0.6
    noise = rng.standard_normal(n)
    whistle = np.zeros(n)
    hop = 960
    fc_curve = smooth_lfo(rng, sec, 0.12, 520, 980)
    for i in range(0, n - hop, hop):
        fc = fc_curve[i]
        q = fc / 18.0
        whistle[i:i + hop] = bp(noise[max(0, i - 6000):i + hop], fc - q, fc + q)[-hop:]
    whistle = whistle / (np.abs(whistle).max() + 1e-9) * smooth_lfo(rng, sec, 0.1, 0.0, 0.35)
    return loop_bed(breathe(base + low + whistle, rng, sec), 1.5, -20.0)


def bed_gust(seed: int, sec: float = 14.0) -> np.ndarray:
    rng = _rng(seed)
    n = int(sec * SR)
    howl = bp(pink(rng, n), 180, 2600) * smooth_lfo(rng, sec, 0.5, 0.35, 1.0)
    hiss = bp(rng.standard_normal(n), 2500, 7000) * smooth_lfo(rng, sec, 0.7, 0.05, 0.25) * 0.4
    noise = rng.standard_normal(n)
    moan = np.zeros(n)
    hop = 960
    fc_curve = smooth_lfo(rng, sec, 0.3, 300, 720)
    for i in range(0, n - hop, hop):
        fc = fc_curve[i]
        q = fc / 12.0
        moan[i:i + hop] = bp(noise[max(0, i - 6000):i + hop], fc - q, fc + q)[-hop:]
    moan = moan / (np.abs(moan).max() + 1e-9) * 0.5
    return loop_bed(breathe(howl + hiss * 0.4 + moan, rng, sec, 900.0, 3200.0, 4000.0, 0.3, (0.55, 1.0)), 1.5, -18.0)


def bed_cavern(seed: int, sec: float = 22.0) -> np.ndarray:
    rng = _rng(seed)
    n = int(sec * SR)
    air = lp(brown(rng, n), 260, 3) * smooth_lfo(rng, sec, 0.08, 0.6, 1.0)
    tone = lp(pink(rng, n), 600, 2) * 0.18
    hum = bp(rng.standard_normal(n), 95, 125) * 0.5
    return loop_bed(breathe(air + tone + hum, rng, sec, 250.0, 1200.0, 2000.0, 0.1, (0.45, 1.0), 70.0), 1.5, -24.0)


def bed_falls(seed: int, sec: float = 22.0) -> np.ndarray:
    rng = _rng(seed)
    n = int(sec * SR)
    wind = bed_wind(seed + 100, sec)[:n]
    if wind.size < n:
        wind = np.pad(wind, (0, n - wind.size))
    under = lp(brown(rng, n), 180, 3) * (1.0 + 0.15 * np.sin(2 * np.pi * 3.1 * t_of(sec)))
    under = under / (np.abs(under).max() + 1e-9) * 0.5
    return loop_bed(breathe(wind / (np.abs(wind).max() + 1e-9) * 0.7 + under, rng, sec, 500.0, 2000.0, 2800.0, 0.14), 1.5, -21.0)


def bed_ribs(seed: int, sec: float = 22.0) -> np.ndarray:
    rng = _rng(seed)
    n = int(sec * SR)
    wind = bed_wind(seed + 200, sec)[:n]
    if wind.size < n:
        wind = np.pad(wind, (0, n - wind.size))
    noise = rng.standard_normal(n)
    tones = sum(bp(noise, f - 4, f + 4, 2) * smooth_lfo(rng, sec, 0.15, 0.0, 1.0) for f in (196.0, 293.0, 392.0))
    tones = tones / (np.abs(tones).max() + 1e-9) * 0.35
    return loop_bed(breathe(wind / (np.abs(wind).max() + 1e-9) + tones, rng, sec, 500.0, 2200.0, 3000.0, 0.15), 1.5, -21.0)


def bed_waste(seed: int, sec: float = 22.0) -> np.ndarray:
    rng = _rng(seed)
    n = int(sec * SR)
    sand = bp(rng.standard_normal(n), 1800, 7000) * smooth_lfo(rng, sec, 0.25, 0.2, 0.7)
    wind = lp(pink(rng, n), 700, 2) * smooth_lfo(rng, sec, 0.15, 0.4, 1.0)
    rumble = lp(brown(rng, n), 90, 3) * 0.5
    return loop_bed(breathe(sand * 0.35 + wind + rumble, rng, sec, 700.0, 2600.0, 3200.0, 0.22), 1.5, -21.0)


SOUNDS: dict[str, tuple] = {}
for i in range(5):
    SOUNDS[f"foley/foot_snow_{i + 1:02d}"] = (foot_snow, 5300 + i)
    SOUNDS[f"foley/foot_ice_{i + 1:02d}"] = (foot_ice, 5400 + i)
    SOUNDS[f"foley/foot_wood_{i + 1:02d}"] = (foot_wood, 5500 + i)
for i in range(3):
    SOUNDS[f"hit/hit_ice_{i + 1:02d}"] = (hit_ice, 6100 + i)
    SOUNDS[f"hit/hit_wood_{i + 1:02d}"] = (hit_wood, 6200 + i)
    SOUNDS[f"hit/hit_stone_{i + 1:02d}"] = (hit_stone, 6300 + i)
    SOUNDS[f"hit/hit_hide_{i + 1:02d}"] = (hit_hide, 6400 + i)
    SOUNDS[f"hit/hit_tin_{i + 1:02d}"] = (hit_tin, 6500 + i)
    SOUNDS[f"hit/hit_spirit_{i + 1:02d}"] = (hit_spirit, 6600 + i)
    SOUNDS[f"spot/spot_drip_{i + 1:02d}"] = (spot_drip, 7100 + i)
for i in range(2):
    SOUNDS[f"spot/spot_creak_{i + 1:02d}"] = (spot_creak, 7200 + i)
    SOUNDS[f"spot/spot_whistle_{i + 1:02d}"] = (spot_whistle, 7300 + i)
    SOUNDS[f"spot/spot_slide_{i + 1:02d}"] = (spot_slide, 7400 + i)
    SOUNDS[f"world/lantern_rattle_{i + 1:02d}"] = (lantern_rattle, 7600 + i)
SOUNDS["spot/spot_rumble_01"] = (spot_rumble, 7500)
BEDS: dict[str, tuple] = {
    "bed/bed_snow_wind": (bed_wind, 8100),
    "bed/bed_snow_gust": (bed_gust, 8200),
    "bed/bed_cavern": (bed_cavern, 8300),
    "bed/bed_falls": (bed_falls, 8400),
    "bed/bed_ribs": (bed_ribs, 8500),
    "bed/bed_waste": (bed_waste, 8600),
}


# ------------------------------------------------------------------ Run 53 A item 2b: the Snow kinds' silent tells (a rising swell under the drawn tell)
def _sweep_band(rng: np.random.Generator, n: int, f0: float, f1: float, q: float) -> np.ndarray:
    noise = rng.standard_normal(n)
    out = np.zeros(n)
    hop = 480
    for i in range(0, n - hop, hop):
        fc = f0 * (f1 / f0) ** (i / n)
        w = fc / q
        out[i:i + hop] = bp(noise[max(0, i - 3000):i + hop], max(30.0, fc - w), min(SR / 2 - 200, fc + w))[-hop:]
    return out


def _swell(n: int, peak_at: float = 0.85) -> np.ndarray:
    t = np.arange(n) / n
    up = np.clip(t / peak_at, 0, 1) ** 2
    down = np.clip((1 - t) / max(1e-3, 1 - peak_at), 0, 1)
    return np.minimum(up, 1.0) * np.minimum(down * 3.0, 1.0)


def tell_ice(seed: int) -> np.ndarray:
    rng = _rng(seed)
    sec = 0.45
    n = int(sec * SR)
    t = np.arange(n) / SR
    y = np.zeros(n)
    for k in range(5):
        f0 = rng.uniform(2200, 3000) * (1.25 ** k)
        f = np.linspace(f0, f0 * 1.35, n)
        y += np.sin(2 * np.pi * np.cumsum(f) / SR + rng.uniform(0, 6)) * (0.5 + 0.5 * np.sin(2 * np.pi * rng.uniform(18, 30) * t)) * (0.7 ** k)
    y += _sweep_band(rng, n, 2500, 7000, 6.0) * 0.6
    return finish(y * _swell(n))


def tell_stone(seed: int) -> np.ndarray:
    rng = _rng(seed)
    sec = 0.5
    n = int(sec * SR)
    grind = _sweep_band(rng, n, 180, 700, 3.0)
    grit = grains(rng, sec, 260, 900, 4000, _swell(n) + 0.02, (0.3, 1.5)) * 0.5
    return finish((grind + grit) * _swell(n))


def tell_hide(seed: int) -> np.ndarray:
    rng = _rng(seed)
    sec = 0.36
    n = int(sec * SR)
    t = np.arange(n) / SR
    f0 = np.linspace(rng.uniform(70, 85), rng.uniform(105, 125), n) * (1 + 0.04 * np.sin(2 * np.pi * 23 * t))
    buzz = bp(signal.sawtooth(2 * np.pi * np.cumsum(f0) / SR), 150, 900)
    breath = bp(rng.standard_normal(n), 400, 2500) * 0.35
    return finish(lp(buzz + breath, 2200, 2) * _swell(n, 0.75))


def tell_spirit(seed: int) -> np.ndarray:
    rng = _rng(seed)
    sec = 0.5
    n = int(sec * SR)
    return finish(_sweep_band(rng, n, 600, 3200, 5.0) * _swell(n))


def tell_wood(seed: int) -> np.ndarray:
    rng = _rng(seed)
    sec = 0.42
    n = int(sec * SR)
    t = np.arange(n) / SR
    f = np.linspace(rng.uniform(9, 12), rng.uniform(22, 30), n)  # the creak's pulse rate rises: a bough bending
    pulses = (np.sin(2 * np.pi * np.cumsum(f) / SR) > 0.97).astype(float)
    body = signal.lfilter([1.0], [1.0, -1.6 * np.cos(2 * np.pi * 480 / SR), 0.81], pulses)
    body += signal.lfilter([1.0], [1.0, -1.5 * np.cos(2 * np.pi * 1150 / SR), 0.72], pulses) * 0.5
    return finish(body * _swell(n, 0.8) * (1 + 0.1 * rng.standard_normal(n)))


def tell_bell(seed: int) -> np.ndarray:
    rng = _rng(seed)
    sec = 0.55
    n = int(sec * SR)
    base = rng.uniform(300, 330)
    y = modes([base, base * 2.0, base * 2.76, base * 5.4], [9.0, 9.0, 9.0, 9.0], [0.8, 0.4, 0.3, 0.15], sec, rng)
    return finish(y * _swell(n, 0.9) * (1 + 0.3 * np.sin(2 * np.pi * 6.0 * t_of(sec))))


def toll_bell(seed: int) -> np.ndarray:
    rng = _rng(seed)
    sec = 1.6
    n = int(sec * SR)
    base = rng.uniform(300, 330)
    y = modes([base * 0.5, base, base * 1.19, base * 1.5, base * 2.0, base * 2.74, base * 4.1], [1.2, 1.0, 0.8, 0.6, 0.5, 0.35, 0.2],
              [0.5, 1.0, 0.45, 0.35, 0.4, 0.25, 0.15], sec, rng, 0.004)
    strike = hp(rng.standard_normal(n), 1500, 2) * env_ad(n, 0.0004, 0.004) * 0.5
    return finish(y * env_ad(n, 0.002, 0.7) + strike, -3.0, 150.0)


for i in range(2):
    SOUNDS[f"tell/tell_ice_{i + 1:02d}"] = (tell_ice, 9100 + i)
    SOUNDS[f"tell/tell_stone_{i + 1:02d}"] = (tell_stone, 9200 + i)
    SOUNDS[f"tell/tell_hide_{i + 1:02d}"] = (tell_hide, 9300 + i)
    SOUNDS[f"tell/tell_spirit_{i + 1:02d}"] = (tell_spirit, 9400 + i)
    SOUNDS[f"tell/tell_wood_{i + 1:02d}"] = (tell_wood, 9500 + i)
    SOUNDS[f"tell/tell_bell_{i + 1:02d}"] = (tell_bell, 9600 + i)
    SOUNDS[f"tell/toll_bell_{i + 1:02d}"] = (toll_bell, 9700 + i)


# ------------------------------------------------------------------ Run 53 A: the Snow's hazards and objects (R53Hazards plays them on the hazard's own state changes)
def haz_shatter(seed: int) -> np.ndarray:
    rng = _rng(seed)
    sec = 0.7
    n = int(sec * SR)
    burst = hp(rng.standard_normal(n), 900, 2) * env_ad(n, 0.0004, 0.01)
    shards = np.zeros(n)
    for k in range(int(rng.uniform(14, 22))):  # pieces landing, each a tiny inharmonic tink
        at = int(rng.uniform(0.0, 0.45) * SR * (rng.uniform(0, 1) ** 1.8))
        b = rng.uniform(2400, 6200)
        c = modes([b, b * 1.47, b * 2.09], [0.04, 0.03, 0.02], [0.6, 0.35, 0.2], sec, rng)
        shards[at:] += c[:n - at] * rng.uniform(0.2, 0.8) * (1.0 - at / n)
    thud = lp(rng.standard_normal(n), 400, 2) * env_ad(n, 0.001, 0.03) * 0.8
    return finish(lp(burst * 0.8 + shards + thud, 8000, 2))  # 03:25: tamed with the ice hits


def haz_strain(seed: int) -> np.ndarray:
    rng = _rng(seed)
    sec = 0.45
    n = int(sec * SR)
    t = np.arange(n) / SR
    f0 = rng.uniform(90, 140) * (1 + 0.3 * np.sin(2 * np.pi * rng.uniform(2, 4) * t))
    y = bp(signal.sawtooth(2 * np.pi * np.cumsum(f0) / SR), 1200, 4200)
    tick = grains(rng, sec, 40, 3000, 8000, _swell(n, 0.6) + 0.01, (0.1, 0.4))
    return finish((y * 0.6 + tick) * _swell(n, 0.6))


def haz_rubble(seed: int) -> np.ndarray:
    rng = _rng(seed)
    sec = 0.4
    n = int(sec * SR)
    return finish(lp(grains(rng, sec, 160, 500, 5000, np.ones(n), (0.4, 2.5)), 4500, 2) * env_ad(n, 0.02, 0.25))


def haz_drop(seed: int) -> np.ndarray:
    rng = _rng(seed)
    sec = 0.6
    n = int(sec * SR)
    t = np.arange(n) / SR
    thud = np.sin(2 * np.pi * np.cumsum(np.linspace(110, 60, n)) / SR) * env_ad(n, 0.002, 0.09)
    gr = grains(rng, sec, 320, 400, 5000, env_ad(n, 0.01, 0.18) + 0.01, (0.4, 2.5))
    return finish(thud + gr * 0.8)


def brazier_ignite(seed: int) -> np.ndarray:
    rng = _rng(seed)
    sec = 0.9
    n = int(sec * SR)
    whoomp = _sweep_band(rng, n, 160, 900, 1.6) * env_ad(n, 0.04, 0.25)
    crackle = grains(rng, sec, 90, 1500, 7000, env_ad(n, 0.08, 0.4) + 0.01, (0.1, 0.6)) * 0.6
    return finish(whoomp + crackle, -3.0, 80.0)


for i in range(2):
    SOUNDS[f"world/haz_shatter_{i + 1:02d}"] = (haz_shatter, 9800 + i)
    SOUNDS[f"world/haz_strain_{i + 1:02d}"] = (haz_strain, 9810 + i)
    SOUNDS[f"world/haz_rubble_{i + 1:02d}"] = (haz_rubble, 9820 + i)
    SOUNDS[f"world/haz_drop_{i + 1:02d}"] = (haz_drop, 9830 + i)
    SOUNDS[f"world/brazier_ignite_{i + 1:02d}"] = (brazier_ignite, 9840 + i)


# ------------------------------------------------------------------ Run 53 A: the Wasteland's breathing vents (R53Hazards reads HotVent.state())
def vent_tell(seed: int) -> np.ndarray:
    rng = _rng(seed)
    sec = 0.5
    n = int(sec * SR)
    hiss = _sweep_band(rng, n, 2200, 5200, 2.5) * _swell(n, 0.95)
    tick = grains(rng, sec, 30, 1500, 6000, _swell(n, 0.9) + 0.01, (0.1, 0.4)) * 0.4
    return finish(hiss + tick)


def vent_blow(seed: int) -> np.ndarray:
    rng = _rng(seed)
    sec = 1.1
    n = int(sec * SR)
    t = np.arange(n) / SR
    steam = bp(rng.standard_normal(n), 700, 4200) * env_ad(n, 0.03, 0.45)
    roar = lp(brown(rng, n), 260, 2) * env_ad(n, 0.05, 0.5) * 0.9
    flutter = 1.0 + 0.25 * np.sin(2 * np.pi * rng.uniform(9, 13) * t)
    return finish((steam * flutter + roar), -3.0, 120.0)


for i in range(2):
    SOUNDS[f"world/vent_tell_{i + 1:02d}"] = (vent_tell, 9900 + i)
    SOUNDS[f"world/vent_blow_{i + 1:02d}"] = (vent_blow, 9910 + i)


def write_wav(path: Path, y: np.ndarray) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    wavfile.write(str(path), SR, (np.clip(y, -1.0, 1.0) * 32767.0).astype(np.int16))


def main() -> int:
    if "--list" in sys.argv:
        print("\n".join(list(SOUNDS) + list(BEDS)))
        return 0
    only = [a.split("=", 1)[1] for a in sys.argv[1:] if a.startswith("--only=")]
    for name, (fn, seed) in SOUNDS.items():
        if only and not any(o in name for o in only):
            continue
        write_wav(OUT / f"{name}.wav", fn(seed))
        print("wrote", name)
    for name, (fn, seed) in BEDS.items():
        if only and not any(o in name for o in only):
            continue
        y = fn(seed)
        wav = OUT / f"{name}.wav"
        write_wav(wav, y)
        ogg = OUT / f"{name}.ogg"
        r = subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(wav), "-c:a", "libvorbis", "-q:a", "5", str(ogg)], capture_output=True, text=True)
        if r.returncode == 0:
            wav.unlink()
            print("wrote", name, ".ogg", round(y.size / SR, 2), "s")
        else:
            print("ffmpeg failed, kept wav:", r.stderr[:200])
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
