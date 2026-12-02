#!/usr/bin/env python3
"""Run 22 lane B: the two NEW sounds (none replaced): the level-up chime and the soft Ichor counter tick.
Synthesised (numpy, no recordings): glassy bell partials, a soft attack, an exponential decay. 48 kHz mono 16-bit like audio/sfx/r9.
Writes audio/sfx/r22/*.wav and adds the events level_up / ichor_tick (+ their voice limits) to data/sfx_map.json.
  python tools/r22/b_sounds.py          (idempotent)
"""
from __future__ import annotations

import json
import wave
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
SR = 48000
OUT = ROOT / "audio" / "sfx" / "r22"


def bell(freq: float, dur: float, tau: float, amp: float, attack: float = 0.004) -> np.ndarray:
    n = int(SR * dur)
    t = np.arange(n) / SR
    env = np.exp(-t / tau) * np.minimum(1.0, t / attack)
    sig = np.zeros(n)
    for ratio, a in ((1.0, 1.0), (2.0, 0.45), (3.01, 0.22), (4.16, 0.10)):  # a glassy, slightly inharmonic bell
        sig += a * np.sin(2 * np.pi * freq * ratio * t + 0.3 * ratio) * np.exp(-t * (ratio - 0.5) * 2.2 / tau)
    return amp * env * sig


def chime(notes: list[float], gap: float, total: float, tau: float = 0.30) -> np.ndarray:
    out = np.zeros(int(SR * total))
    for i, f in enumerate(notes):
        w = bell(f, total - i * gap, tau * (1.0 + 0.25 * i), 0.5 / (1 + 0.1 * i))
        s = int(SR * gap * i)
        out[s:s + len(w)] += w[: len(out) - s]
    return out


def tick(freq: float, dur: float = 0.07) -> np.ndarray:
    n = int(SR * dur)
    t = np.arange(n) / SR
    env = np.exp(-t / 0.014) * np.minimum(1.0, t / 0.0015)
    return 0.6 * env * (np.sin(2 * np.pi * freq * t) + 0.35 * np.sin(2 * np.pi * freq * 1.505 * t))


def write(name: str, x: np.ndarray, peak: float) -> float:
    x = x / max(1e-9, np.max(np.abs(x))) * peak
    fade = int(SR * 0.01)
    x[-fade:] *= np.linspace(1, 0, fade)
    OUT.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())
    return float(np.sqrt(np.mean(x ** 2)))


def main() -> int:
    rms = {}
    # level up: an A-major arpeggio (A5 C#6 E6 A6), a second take a step brighter, a third a step lower (G major); all 1.0 s, peak -8.4 dBFS
    rms["lvl1"] = write("r22_level_up_01", chime([880.0, 1108.7, 1318.5, 1760.0], 0.075, 1.0), 0.38)
    rms["lvl2"] = write("r22_level_up_02", chime([987.8, 1244.5, 1480.0, 1975.5], 0.075, 1.0), 0.38)
    rms["lvl3"] = write("r22_level_up_03", chime([783.99, 987.77, 1174.66, 1567.98], 0.075, 1.0), 0.38)  # G major: three takes (the sound test wants 3-6)
    # the Ichor counter: a soft tink, three pitches (the counter never plays the same one twice in a row)
    for i, f in enumerate((2093.0, 2349.3, 2637.0), start=1):
        rms[f"tick{i}"] = write(f"r22_ichor_tick_{i:02d}", tick(f), 0.18)
    print({k: round(20 * np.log10(v), 1) for k, v in rms.items()}, "dBFS rms")
    p = ROOT / "data" / "sfx_map.json"
    d = json.loads(p.read_text(encoding="utf-8"))
    d["events"]["level_up"] = {"layers": [{"files": ["r22_level_up_01", "r22_level_up_02", "r22_level_up_03"], "db": 0.0}], "pitch": [1.0, 1.0],
                               "pick": "new in Run 22 (lane B): the level-up chime, an opal arpeggio; GG to confirm by ear", "_note": "tools/r22/b_sounds.py"}
    d["events"]["ichor_tick"] = {"layers": [{"files": ["r22_ichor_tick_01", "r22_ichor_tick_02", "r22_ichor_tick_03"], "db": 0.0}], "pitch": [1.0, 1.0],
                                 "pick": "new in Run 22 (lane B): the soft tick of the Ichor counter; GG to confirm by ear", "_note": "tools/r22/b_sounds.py"}
    d["limits"]["level_up"] = {"max_voices": 1, "min_gap_ms": 900}
    d["limits"]["ichor_tick"] = {"max_voices": 1, "min_gap_ms": 340}
    p.write_text(json.dumps(d, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
    print("wrote", OUT, "and data/sfx_map.json (level_up, ichor_tick)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
