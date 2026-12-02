"""Scan sword-sound candidates and print duration / peak / RMS / spectral centroid.

Run 05, lane B. Read-only on the sources. Usage:
  python tools/sound/analyze_candidates.py OUT.tsv
The sources are Helton Yan Pixel Combat + Old-School Shonen SFX (CC BY 4.0) and our own
ElevenLabs stems in audio/_source/elevenlabs (git-ignored). Choosing is by name, length and
level only; nobody listened to these.
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

import numpy as np
import soundfile as sf

HELTON = Path(r"C:\Users\gaige\calamity-assets\vetted_8nov\sound\_extracted")
PC = HELTON / "Helton_Yans_Pixel_Combat_-_Single_Files"
SHONEN = HELTON / "Helton_Yans_Old-School_Shonen_SFX"
ROOT = Path(__file__).resolve().parents[2]
ELEVEN = ROOT / "audio" / "_source" / "elevenlabs"

# Name filters for the Helton packs (prefix_category-Name). Only things that could be sword work.
PC_KEEP = re.compile(
    r"^(SWSH_|WHSH_|DSGNMisc_MELEE-|DSGNTonl_MELEE-|DSGNImpt_MELEE-|FGHTImpt_|DSGNMisc_HIT-"
    r"(Sweep Hit|Swish Clap|Gore Pierce|Hit Noise|Fleeting Hit|Noisy Hit|Zap Metal|Mecha Armor Piercer|Mecha Gore Cruncher|Hit Rattle|Bit Kick)"
    r"|DSGNImpt_EXPLOSION-(Thud|Bass Hit|Crunching|Cruncher|Crunchy Burst|Grainy Burst|Sand Impact|Forced Interruption)"
    r"|DSGNMisc_SKILL IMPACT-(Critical Strike|Dramatic Finish|Pebbles|Crunchy Burst|Crunchy Energy|Flare Hit)"
    r"|DSGNTonl_SKILL IMPACT-(Deflected Hit|Deflected Impact|Flick)"
    r"|DSGNMisc_MOVEMENT-(Whoosh Sweep|Phase Swish|Bit Sweep|Noise Sweeper))"
)


def stats(path: Path) -> dict | None:
    try:
        data, sr = sf.read(str(path), always_2d=True, dtype="float32")
    except Exception as exc:  # noqa: BLE001
        return {"err": str(exc)}
    mono = data.mean(axis=1)
    n = len(mono)
    if n == 0:
        return {"err": "empty"}
    peak = float(np.max(np.abs(data)))
    rms = float(np.sqrt(np.mean(mono**2)))
    env = np.abs(mono)
    thr = peak * 10 ** (-40 / 20) if peak > 0 else 0
    idx = np.where(env > thr)[0]
    if len(idx) == 0:
        return {"err": "silent"}
    start, end = int(idx[0]), int(idx[-1])
    spec = np.abs(np.fft.rfft(mono * np.hanning(n)))
    freqs = np.fft.rfftfreq(n, 1.0 / sr)
    cent = float((spec * freqs).sum() / max(spec.sum(), 1e-12))
    pk_t = float(np.argmax(env)) / sr
    # share of energy in first 30% of active region (front-loaded = hit-like)
    seg = mono[start : end + 1]
    k = max(1, int(len(seg) * 0.3))
    front = float((seg[:k] ** 2).sum() / max((seg**2).sum(), 1e-12))
    return {
        "sr": sr,
        "ch": data.shape[1],
        "dur": n / sr,
        "act": (end - start) / sr,
        "lead": start / sr,
        "peak_db": 20 * np.log10(max(peak, 1e-9)),
        "rms_db": 20 * np.log10(max(rms, 1e-9)),
        "cent": cent,
        "pk_t": pk_t,
        "front": front,
    }


def main() -> None:
    out = Path(sys.argv[1])
    rows: list[tuple[str, str, dict]] = []
    for p in sorted(PC.glob("*.wav")):
        if PC_KEEP.search(p.name):
            rows.append(("PC", p.name, stats(p) or {}))
    for p in sorted(SHONEN.glob("*.wav")):
        if re.match(r"^(FGHTClth|FGHTImpt|SWSH|FGHTMisc_Anime (Dodge|Throw))", p.name):
            rows.append(("SH", p.name, stats(p) or {}))
    for p in sorted(ELEVEN.glob("*/*/*.wav")):
        rows.append(("EL", str(p.relative_to(ELEVEN)).replace("\\", "/"), stats(p) or {}))
    with out.open("w", encoding="utf-8") as fh:
        fh.write("src\tname\tsr\tch\tdur\tact\tlead\tpeak_db\trms_db\tcent\tpk_t\tfront\n")
        for src, name, s in rows:
            if "err" in s:
                fh.write(f"{src}\t{name}\tERR {s['err']}\n")
                continue
            fh.write(
                f"{src}\t{name}\t{s['sr']}\t{s['ch']}\t{s['dur']:.3f}\t{s['act']:.3f}\t{s['lead']:.3f}\t"
                f"{s['peak_db']:.1f}\t{s['rms_db']:.1f}\t{s['cent']:.0f}\t{s['pk_t']:.3f}\t{s['front']:.2f}\n"
            )
    print(f"wrote {out} ({len(rows)} rows)")


if __name__ == "__main__":
    main()
