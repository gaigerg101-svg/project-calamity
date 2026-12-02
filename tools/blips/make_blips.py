"""Run 31 lane S: the speech blips (GG decision 4), synthesised here (our own sounds, no samples: CC0 by us).
One short tone per speaker. python tools/blips/make_blips.py -> audio/sfx/blip/blip_<voice>.wav (22050 Hz, 16-bit mono)."""
import math, random, struct, wave
from pathlib import Path

SR = 22050
OUT = Path(__file__).resolve().parents[2] / "audio" / "sfx" / "blip"


def osc(kind, ph, duty=0.5):
    p = ph % 1.0
    if kind == "square":
        return 1.0 if p < duty else -1.0
    if kind == "tri":
        return 4.0 * abs(p - 0.5) - 1.0
    return math.sin(2 * math.pi * p)


def make(name, freq, ms, kind="square", duty=0.5, attack_ms=2.0, noise=0.0, vib=0.0, harm=0.0, glide=0.0, peak=0.5):
    n = int(SR * ms / 1000.0)
    rnd = random.Random(31)
    ph = 0.0
    lp = 0.0
    out = []
    for i in range(n):
        t = i / SR
        f = freq * (1.0 + glide * (i / n)) * (1.0 + vib * math.sin(2 * math.pi * 28.0 * t))
        ph += f / SR
        s = osc(kind, ph, duty)
        if harm:
            s = s * (1 - harm) + harm * osc("sine", ph * 2.0)
        if noise:
            lp += 0.25 * ((rnd.random() * 2 - 1) - lp)  # soft low-passed breath
            s = s * (1 - noise) + lp * noise * 2.2
        a = min(1.0, t * 1000.0 / attack_ms) if attack_ms > 0 else 1.0
        r = (1.0 - i / n) ** 1.6  # decay to silence (no click)
        out.append(max(-1.0, min(1.0, s * a * r * peak)))
    OUT.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT / f"blip_{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h", int(v * 32767)) for v in out))


VOICES = {
    "seren": dict(freq=740, ms=36, kind="square", duty=0.5, peak=0.32),  # quick and high
    "corvin": dict(freq=150, ms=72, kind="tri", attack_ms=8, harm=0.25, peak=0.6),  # low and slow
    "desire": dict(freq=310, ms=95, kind="sine", attack_ms=24, noise=0.55, glide=-0.08, peak=0.42),  # soft, breathy
    "soldier": dict(freq=125, ms=30, kind="square", duty=0.25, attack_ms=1, peak=0.34),  # low, clipped
    "v_wood": dict(freq=210, ms=50, kind="square", duty=0.125, peak=0.3),  # the woodcutter: dry, mid-low
    "v_goat": dict(freq=470, ms=46, kind="tri", vib=0.03, peak=0.5),  # the goatherd: a wobble
    "v_lamp": dict(freq=360, ms=52, kind="sine", harm=0.35, peak=0.5),  # the lamplighter: round
    "v_kid": dict(freq=960, ms=28, kind="square", duty=0.5, peak=0.26),  # the child: tiny and high
    "villager": dict(freq=300, ms=48, kind="square", duty=0.25, peak=0.3),  # any other resident
}

if __name__ == "__main__":
    for k, v in VOICES.items():
        make(k, **v)
        print("wrote", OUT / f"blip_{k}.wav")
