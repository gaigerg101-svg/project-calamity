#!/usr/bin/env python3
"""Run 19 lane C (GG's MUSIC_PLAN.md, the kill ending): three short sounds the game makes itself, synthesized here (no sample read), each a
stand-in GG can replace by dropping a file of the same name in audio/mus/:
  cue_motif_fragment_broken.wav   a lone music box playing the main motif's first notes (taken from the Lullaby's chroma where Desire's
                                  theme quotes it, data/music/motif.json), slowing and going out of tune, and it STOPS ONE NOTE SHORT
  cue_drone_low.wav               a low G drone (G1 + D2 + G2, a slow swell), 8 s, loops seamlessly (whole cycles of every partial)
  cue_rain_loop.wav               rain: filtered noise with sparse drops, 6 s, loops seamlessly (the end crossfaded into the start)
    python tools/r19/music_cues_synth.py
"""
from __future__ import annotations

import json
import wave

import librosa
import numpy as np

SR = 44100
G_MINOR = [7, 9, 10, 0, 2, 3, 5]  # pitch classes of G natural minor


def motif_notes(n: int = 8) -> list[int]:
    """The motif's first n notes: the strongest G-minor pitch class per beat of the Lullaby window Desire's theme quotes most strongly."""
    lm = json.load(open("data/music/finale_map.json", encoding="utf-8"))
    mot = json.load(open("data/music/motif.json", encoding="utf-8"))
    start = float(mot.get("chat_claims_best_match", {}).get("138", {}).get("lullaby_at_s", 188.63))
    beats = np.asarray(lm["beats"])
    i0 = int(np.argmin(np.abs(beats - start)))
    y, sr = librosa.load("audio/mus/mus_finale_lullaby.mp3", sr=22050, offset=float(beats[i0]), duration=float(beats[i0 + n] - beats[i0]))
    C = librosa.feature.chroma_cqt(y=y, sr=sr, hop_length=256)
    fr = librosa.time_to_frames(beats[i0:i0 + n + 1] - beats[i0], sr=sr, hop_length=256)
    out = []
    for k in range(n):
        seg = C[:, fr[k]:max(fr[k] + 1, fr[k + 1])].mean(axis=1)
        pcs = sorted(G_MINOR, key=lambda pc: -seg[pc])
        pc = pcs[0]
        if out and (out[-1] % 12) == pc and len(pcs) > 1:  # a moving line: a repeat takes the next strongest
            pc = pcs[1]
        midi = 72 + ((pc - 0) % 12)
        if midi > 81:
            midi -= 12
        out.append(midi)
    return out


def tine(freq: float, dur: float, detune: float = 0.0) -> np.ndarray:
    t = np.arange(int(dur * SR)) / SR
    f = freq * (2 ** (detune / 1200.0))
    env = np.exp(-t * 3.2) * np.minimum(1.0, t / 0.003)
    sig = np.sin(2 * np.pi * f * t) + 0.32 * np.sin(2 * np.pi * f * 2.0 * t) * np.exp(-t * 6.0) + 0.12 * np.sin(2 * np.pi * f * 4.07 * t) * np.exp(-t * 11.0)
    return sig * env


def write(path: str, x: np.ndarray) -> None:
    x = x / (np.max(np.abs(x)) + 1e-9) * 0.7
    pcm = (x * 32767).astype(np.int16)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())


def fragment() -> list[int]:
    notes = motif_notes(8)
    play = notes[:-1]  # it stops one note short
    total = 0.0
    gaps = []
    g = 0.52
    for i in range(len(play)):
        gaps.append(g)
        g *= 1.07  # the spring runs down
    total = sum(gaps) + 2.2
    out = np.zeros(int(total * SR))
    t = 0.0
    for i, m in enumerate(play):
        f = librosa.midi_to_hz(m)
        x = tine(f, 2.0, detune=-6.0 * i)  # going flat as it slows
        a = int(t * SR)
        out[a:a + len(x)] += x[: len(out) - a]
        t += gaps[i]
    write("audio/mus/cue_motif_fragment_broken.wav", out)
    return notes


def drone() -> None:
    dur = 8.0
    t = np.arange(int(dur * SR)) / SR
    swell = 0.75 + 0.25 * np.sin(2 * np.pi * t / dur)  # one slow swell per loop: seamless
    x = (np.sin(2 * np.pi * 49.0 * t) + 0.6 * np.sin(2 * np.pi * 73.5 * t) + 0.35 * np.sin(2 * np.pi * 98.0 * t)
         + 0.08 * np.sin(2 * np.pi * 147.0 * t)) * swell
    write("audio/mus/cue_drone_low.wav", x)


def rain() -> None:
    dur, xf = 6.0, 0.5
    n = int((dur + xf) * SR)
    rng = np.random.default_rng(19)
    w = rng.standard_normal(n)
    # pink-ish: a one-pole low pass mix, then a gentle high pass (the hiss of rain, no rumble)
    b = np.zeros(n)
    acc = 0.0
    for i in range(n):
        acc = 0.985 * acc + 0.015 * w[i]
        b[i] = acc
    x = 0.35 * w + 2.2 * b
    x = x - np.convolve(x, np.ones(64) / 64, "same")
    drops = np.zeros(n)
    for k in rng.integers(0, n - 2000, 260):
        L = 900
        drops[k:k + L] += rng.uniform(0.3, 1.0) * np.exp(-np.arange(L) / 120.0) * np.sin(np.arange(L) * rng.uniform(0.25, 0.6))
    x = x + 0.6 * drops
    m = int(dur * SR)
    k = int(xf * SR)
    ramp = np.linspace(0, 1, k)
    head = x[:k] * ramp + x[m:m + k] * (1 - ramp)
    out = np.concatenate([head, x[k:m]])
    write("audio/mus/cue_rain_loop.wav", out)


if __name__ == "__main__":
    n = fragment()
    drone()
    rain()
    print("motif notes (midi):", n, "played:", n[:-1])
