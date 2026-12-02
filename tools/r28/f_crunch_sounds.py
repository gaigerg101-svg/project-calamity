"""Run 28 lane F: three hit-sound candidates for F2 FEEL > CRUNCH HIT SOUND (layered UNDER the locked hit sounds, never replacing one).
Synthesised here (no licence question): a: a low body thump (70 Hz sine drop, 90 ms); b: a short dry crack + thump (noise burst 12 ms
through a one-pole high-pass, over a 90 Hz drop); c: a meaty punch (filtered noise 40 ms, low-passed, with a 55 Hz knock).
    python tools/r28/f_crunch_sounds.py   -> audio/sfx/r28/r28_crunch_{a,b,c}.wav (44.1 kHz mono 16-bit)
"""
import wave
from pathlib import Path

import numpy as np

SR = 44100
OUT = Path(__file__).resolve().parents[2] / "audio/sfx/r28"
rng = np.random.default_rng(28)


def drop(f0: float, f1: float, ms: float, decay: float) -> np.ndarray:
    n = int(SR * ms / 1000)
    t = np.arange(n) / SR
    f = f0 + (f1 - f0) * (t / t[-1])
    ph = 2 * np.pi * np.cumsum(f) / SR
    return np.sin(ph) * np.exp(-t * decay)


def noise(ms: float, decay: float) -> np.ndarray:
    n = int(SR * ms / 1000)
    t = np.arange(n) / SR
    return rng.uniform(-1, 1, n) * np.exp(-t * decay)


def lowpass(x: np.ndarray, a: float) -> np.ndarray:
    y = np.zeros_like(x)
    for i in range(1, len(x)):
        y[i] = y[i - 1] + a * (x[i] - y[i - 1])
    return y


def highpass(x: np.ndarray, a: float) -> np.ndarray:
    return x - lowpass(x, a)


def mix(*parts: np.ndarray) -> np.ndarray:
    n = max(len(p) for p in parts)
    out = np.zeros(n)
    for p in parts:
        out[: len(p)] += p
    fade = min(200, n)
    out[-fade:] *= np.linspace(1, 0, fade)
    return out / max(1e-9, np.abs(out).max()) * 0.85


def save(name: str, x: np.ndarray) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())
    print(name, f"{len(x) / SR * 1000:.0f} ms")


save("r28_crunch_a", mix(drop(110, 55, 90, 40)))
save("r28_crunch_b", mix(highpass(noise(14, 300), 0.35) * 0.6, drop(140, 70, 90, 45)))
save("r28_crunch_c", mix(lowpass(noise(45, 90), 0.08) * 1.4, drop(80, 45, 70, 50) * 0.8))
