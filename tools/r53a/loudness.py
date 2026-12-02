#!/usr/bin/env python3
"""Run 53 lane A: loudness of a rendered mix (Movie Maker out.wav) or of sound files, against docs/goal53/ANSWERS.md item 2.

  python tools/r53a/loudness.py <on.wav> [<off.wav>] [--voices=<dir>/voices.json] [--json=<out.json>]
  python tools/r53a/loudness.py --files audio/r53/foley/foot_snow_*.wav audio/sfx/move/fx_foot_stone_0*.wav

A mix: per-second RMS / peak (dBFS), the floor (10th percentile of 100 ms windows = what is left between events: the bed) and the action
(95th percentile), the share of seconds with nothing but the bed (no 100 ms window more than 10 dB over the floor), onsets per second
(a 10 ms window 9 dB over the 50 ms before it), and, with --voices, the render's own voice log (max live R53 voices per second, the
pooled SFX players, the bed/music levels the game set). With two WAVs it prints ON beside OFF.
Files: length, peak, loudest-50 ms RMS (the same measure the locked foley was checked with).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from scipy.io import wavfile


def read(path: str) -> tuple[int, np.ndarray]:
    sr, d = wavfile.read(path)
    if d.dtype == np.int16:
        x = d.astype(np.float64) / 32768.0
    elif d.dtype == np.int32:
        x = d.astype(np.float64) / 2147483648.0
    elif d.dtype == np.uint8:
        x = (d.astype(np.float64) - 128.0) / 128.0
    else:
        x = d.astype(np.float64)
    if x.ndim > 1:
        x = x.mean(axis=1)
    return sr, x


def db(v: float) -> float:
    return round(20.0 * np.log10(max(v, 1e-10)), 1)


def win_rms(x: np.ndarray, n: int, hop: int) -> np.ndarray:
    if x.size < n:
        return np.array([np.sqrt(np.mean(x ** 2))]) if x.size else np.array([0.0])
    idx = range(0, x.size - n + 1, hop)
    return np.array([np.sqrt(np.mean(x[i:i + n] ** 2)) for i in idx])


def mix_stats(path: str) -> dict:
    sr, x = read(path)
    secs = int(x.size // sr)
    per = []
    for s in range(secs):
        seg = x[s * sr:(s + 1) * sr]
        per.append({"s": s, "rms": db(np.sqrt(np.mean(seg ** 2))), "peak": db(np.abs(seg).max() if seg.size else 0.0)})
    w100 = win_rms(x, sr // 10, sr // 10)
    floor = float(np.percentile(w100, 10)) if w100.size else 0.0
    act = float(np.percentile(w100, 95)) if w100.size else 0.0
    bed_only = 0
    for s in range(secs):
        ws = w100[s * 10:(s + 1) * 10]
        if ws.size and db(ws.max()) <= db(floor) + 10.0:
            bed_only += 1
    w10 = win_rms(x, sr // 100, sr // 100)
    onsets = 0
    for i in range(5, w10.size):
        prev = np.mean(w10[i - 5:i])
        if w10[i] > max(prev, 1e-6) * 2.8 and w10[i] > 1e-4:
            onsets += 1
    total = np.sqrt(np.mean(x ** 2)) if x.size else 0.0
    return {"file": path, "seconds": round(x.size / sr, 2), "rms_total": db(total), "peak": db(np.abs(x).max() if x.size else 0.0),
            "floor_p10": db(floor), "action_p95": db(act), "bed_only_share": round(bed_only / max(1, secs), 2),
            "onsets_per_s": round(onsets / max(1.0, x.size / sr), 2), "silent_s": sum(1 for p in per if p["rms"] < -70.0), "per_second": per}


def file_stats(path: str) -> dict:
    sr, x = read(path)
    r50 = win_rms(x, int(sr * 0.05), int(sr * 0.025))
    return {"file": Path(path).name, "sec": round(x.size / sr, 3), "peak": db(np.abs(x).max()), "rms50": db(float(r50.max()))}


def main() -> int:
    argv = sys.argv[1:]
    if argv and argv[0] == "--files":
        import glob
        for pat in argv[1:]:
            for f in sorted(glob.glob(pat)):
                s = file_stats(f)
                print(f"{s['file']:<34} {s['sec']:>6} s  peak {s['peak']:>6}  rms50 {s['rms50']:>6}")
        return 0
    opts = dict(a[2:].split("=", 1) for a in argv if a.startswith("--") and "=" in a)
    wavs = [a for a in argv if not a.startswith("--")]
    res = [mix_stats(w) for w in wavs]
    voices = {}
    if opts.get("voices") and Path(opts["voices"]).exists():
        voices = json.loads(Path(opts["voices"]).read_text(encoding="utf-8"))
    keys = ["seconds", "rms_total", "peak", "floor_p10", "action_p95", "bed_only_share", "onsets_per_s", "silent_s"]
    head = "measure".ljust(16) + "".join(Path(r["file"]).parent.name[-14:].rjust(16) for r in res)
    print(head)
    for k in keys:
        print(k.ljust(16) + "".join(str(r[k]).rjust(16) for r in res))
    if voices:
        print("voices (render log):", json.dumps({k: v for k, v in voices.items() if k != "per_second"}))
    if opts.get("json"):
        Path(opts["json"]).write_text(json.dumps({"mix": res, "voices": voices}, indent=1), encoding="utf-8", newline="\n")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
