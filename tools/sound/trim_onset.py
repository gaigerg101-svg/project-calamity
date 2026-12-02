#!/usr/bin/env python3
"""trim_onset: cut the lead-in of 16-bit PCM wavs so the transient lands within ~5 ms of the start (Run 11 lead).

Same measure as tests/r5_b4_test.gd: the first moment the trailing 2 ms RMS envelope reaches -12 dB under the file's peak
(-6 dB for a whoosh: pass --whoosh). Keeps 5 ms before that point and fades the first 1 ms in, so there is no click.
  python tools/sound/trim_onset.py audio/sfx/boss/boss_hurt_worm_01.wav [more.wav ...] [--whoosh]
"""
from __future__ import annotations

import sys
import wave
from array import array
from pathlib import Path


def onset_ms(samples: list[float], rate: int, whoosh: bool) -> float:
    win = max(1, int(rate * 0.002))
    run = 0.0
    env: list[float] = []
    for i, s in enumerate(samples):
        run += s * s
        if i >= win:
            run -= samples[i - win] * samples[i - win]
        env.append((max(run, 0.0) / win) ** 0.5)
    pk = max(env) if env else 0.0
    thr = pk * (10 ** ((-6.0 if whoosh else -12.0) / 20.0))
    for i, e in enumerate(env):
        if e >= thr:
            return 1000.0 * max(0, i - win // 2) / rate
    return 0.0


def trim(path: Path, whoosh: bool) -> tuple[float, float]:
    with wave.open(str(path), "rb") as w:
        ch, sw, rate, n = w.getnchannels(), w.getsampwidth(), w.getframerate(), w.getnframes()
        raw = w.readframes(n)
    if sw != 2:
        raise SystemExit(f"{path}: not 16-bit")
    data = array("h", raw)
    mono = [sum(data[i * ch + c] for c in range(ch)) / (ch * 32768.0) for i in range(n)]
    before = onset_ms(mono, rate, whoosh)
    cut = max(0, int((before - 5.0) * rate / 1000.0))
    if cut <= 0:
        return before, before
    out = data[cut * ch:]
    fade = max(1, int(rate * 0.001))
    for i in range(min(fade, len(out) // ch)):
        for c in range(ch):
            out[i * ch + c] = int(out[i * ch + c] * i / fade)
    with wave.open(str(path), "wb") as w:
        w.setnchannels(ch)
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes(out.tobytes())
    mono2 = mono[cut:]
    return before, onset_ms(mono2, rate, whoosh)


def main() -> int:
    whoosh = "--whoosh" in sys.argv
    for a in sys.argv[1:]:
        if a.startswith("--"):
            continue
        b, af = trim(Path(a), whoosh or "whoosh" in Path(a).name)
        print(f"{a}: onset {b:.1f} -> {af:.1f} ms")
    return 0


if __name__ == "__main__":
    sys.exit(main())
