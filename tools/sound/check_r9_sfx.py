"""Run 09 lane C (C1): measure every file on the sound pick page. Nobody on the team can hear, so this is what we can check.

  python tools/sound/check_r9_sfx.py [folder]      (default proofs/sfx_pick/snd)

Per file: onset (ms; first moment the 2 ms RMS envelope reaches 20 dB under its own peak), peak (dBFS), loudness (LUFS, the
loudest 100 ms K-weighted window, ITU-R BS.1770 filter), clipped samples (|x| >= 0.999), length (ms).
Per row (files sharing an event prefix): the loudness spread (max - min, LU). Fails (exit 1) when any file has onset > 5 ms,
any clipped sample, a hit row's peak above -3 dBFS, or a row spread above 3 LU (the brief: within +-3 LU; we hold 3 LU total).
Needs numpy, scipy, soundfile.
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
import soundfile as sf

sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_r9_sfx_pick import SR, lufs, onset_ms, peak_db  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
HIT_ROWS = {"arrow_hit", "hit_light", "hit_heavy", "hit_crit", "parry", "fast_fall_land", "bow_charged_release"}


def main() -> int:
    folder = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "proofs" / "sfx_pick" / "snd"
    rows: dict[str, list[tuple[str, float, float, float, int, float]]] = {}
    bad: list[str] = []
    for p in sorted(folder.glob("*.wav")):
        x, sr = sf.read(p, dtype="float64", always_2d=True)
        x = x.mean(axis=1)
        assert sr == SR, p
        ev = p.stem.rsplit("_", 2)[0]
        on, pk, lu = onset_ms(x), peak_db(x), lufs(x)
        clip = int(np.sum(np.abs(x) >= 0.999))
        rows.setdefault(ev, []).append((p.name, on, pk, lu, clip, 1000.0 * len(x) / SR))
        if on > 5.0:
            bad.append(f"{p.name}: onset {on:.1f} ms > 5")
        if clip:
            bad.append(f"{p.name}: {clip} clipped samples")
        if ev in HIT_ROWS and pk > -3.0 + 0.05:
            bad.append(f"{p.name}: hit peak {pk:.2f} dBFS > -3")
    print(f"{'file':34s} {'onset ms':>8s} {'peak dB':>8s} {'LUFS':>7s} {'clip':>5s} {'len ms':>7s}")
    for ev, files in rows.items():
        for name, on, pk, lu, clip, ln in files:
            print(f"{name:34s} {on:8.1f} {pk:8.2f} {lu:7.1f} {clip:5d} {ln:7.0f}")
        lus = [f[3] for f in files]
        spread = max(lus) - min(lus)
        print(f"  -> row {ev}: {len(files)} files, loudness {min(lus):.1f}..{max(lus):.1f} LUFS, spread {spread:.1f} LU, "
              f"max onset {max(f[1] for f in files):.1f} ms, max peak {max(f[2] for f in files):.2f} dBFS")
        if spread > 3.0:
            bad.append(f"row {ev}: loudness spread {spread:.1f} LU > 3")
    if len(sys.argv) <= 1:  # the page shows these numbers under every candidate
        import json
        flat = {name: {"on": round(on, 1), "pk": round(pk, 2), "lu": round(lu, 1), "clip": clip, "ms": round(ln)}
                for files in rows.values() for name, on, pk, lu, clip, ln in files}
        (folder.parent / "checks.js").write_text("// written by tools/sound/check_r9_sfx.py\nwindow.SFX_CHECKS = " + json.dumps(flat) + ";\n",
                                                 encoding="utf-8")
    n = sum(len(v) for v in rows.values())
    print(f"\n{n} files in {len(rows)} rows. {'ALL PASS' if not bad else str(len(bad)) + ' FAIL'}")
    for b in bad:
        print("FAIL", b)
    return 0 if not bad else 1


if __name__ == "__main__":
    sys.exit(main())
