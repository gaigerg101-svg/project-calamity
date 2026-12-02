#!/usr/bin/env python3
"""Run 19 lane C: the conductor's OGG copies (Music._cond_res). An MP3 seek in Godot decodes from the song's start on the main thread
(lane B measured 127-162 ms at each section start); an OGG seek bisects pages. Same samples as the MP3 (ffmpeg strips the encoder delay
as librosa's decode does: the lag against the MP3 the beat maps were built from is checked to be 0).

  python tools/r19/conductor_ogg.py
"""
from __future__ import annotations

import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SONGS = ["mus_finale_desire", "mus_finale_lullaby"]


def main() -> None:
    out = ROOT / "audio/mus/conductor"
    out.mkdir(parents=True, exist_ok=True)
    for s in SONGS:
        dst = out / f"{s}.ogg"
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", str(ROOT / f"audio/mus/{s}.mp3"), "-vn", "-map_metadata", "-1",
                        "-c:a", "libvorbis", "-q:a", "6", str(dst)], check=True)  # -vn: the MP3's cover art would become a Theora stream
        try:
            import librosa
            import numpy as np
            a, sr = librosa.load(str(ROOT / f"audio/mus/{s}.mp3"), sr=22050, mono=True, duration=30)
            b, _ = librosa.load(str(dst), sr=22050, mono=True, duration=30)
            n = min(len(a), len(b))
            a, b = a[:n], b[:n]
            lag = max(range(-1500, 1501), key=lambda g: float(np.dot(a[g:], b[:n - g]) if g >= 0 else np.dot(a[:n + g], b[-g:])))
            print(f"wrote {dst.name}: lag against the MP3 {lag} samples ({lag / sr * 1000:.2f} ms)")
        except ImportError:
            print(f"wrote {dst.name}")


if __name__ == "__main__":
    main()
