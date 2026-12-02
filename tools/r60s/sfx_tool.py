#!/usr/bin/env python3
"""Run 60 lane S: the sound files' one tool (no Godot). Never reads or prints an API key.

  python tools/r60s/sfx_tool.py locked                 the locked sounds (data/gg_locks.json "sounds" files): loudest-50 ms RMS + peak, the MEDIAN
                                                       (the A4 cap) -> proofs/r60/s/locked_loudness.json
  python tools/r60s/sfx_tool.py fetch <url> <raw.wav>  download one PixelLab clip (the CDN link) to audio/r60/raw/
  python tools/r60s/sfx_tool.py make <raw.wav> <out.wav> [--db=<rms50 target>] [--fade=0.02]
                                                       mono 44.1 kHz 16-bit, leading / trailing silence trimmed (-48 dBFS), a short fade-out, gain so
                                                       the loudest 50 ms RMS = min(target, locked median) and the peak <= -3 dBFS
  python tools/r60s/sfx_tool.py check <files...>       length, peak, rms50 against the caps (exit 1 if a cap fails)
  python tools/r60s/sfx_tool.py sheet <png> <files...> one spectrogram + waveform per file in a grid (the lead's eye), absolute path printed
"""
from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
SR = 44100
PEAK_CAP = -3.0
LOCKED_JSON = ROOT / "proofs" / "r60" / "s" / "locked_loudness.json"


def db(v: float) -> float:
    return round(20.0 * float(np.log10(max(v, 1e-9))), 2)


def decode(path: Path) -> np.ndarray:
    r = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True)
    if r.returncode != 0:
        raise RuntimeError(f"ffmpeg could not read {path}: {r.stderr[:200]!r}")
    return np.frombuffer(r.stdout, dtype=np.float32).astype(np.float64)


def rms50(x: np.ndarray) -> float:
    n = int(SR * 0.05)
    if x.size <= n:
        return float(np.sqrt(np.mean(x ** 2))) if x.size else 0.0
    hop = n // 2
    c = np.concatenate([[0.0], np.cumsum(x ** 2)])
    starts = np.arange(0, x.size - n + 1, hop)
    return float(np.sqrt(((c[starts + n] - c[starts]) / n).max()))


def stats(path: Path) -> dict:
    x = decode(path)
    return {"file": str(path.relative_to(ROOT)).replace("\\", "/") if path.is_relative_to(ROOT) else str(path),
            "sec": round(x.size / SR, 3), "peak": db(float(np.abs(x).max()) if x.size else 0.0), "rms50": db(rms50(x))}


def sfx_index() -> dict:
    idx: dict = {}
    for d in sorted((ROOT / "audio" / "sfx").iterdir()):
        if d.is_dir():
            for f in d.iterdir():
                if f.suffix.lower() in (".wav", ".ogg", ".mp3"):
                    idx[f.stem] = f
    st = ROOT / "audio" / "stingers"
    if st.is_dir():
        for f in st.iterdir():
            if f.suffix.lower() in (".wav", ".ogg", ".mp3") and f.stem not in idx:
                idx[f.stem] = f
    return idx


def locked() -> int:
    locks = json.loads((ROOT / "data" / "gg_locks.json").read_text(encoding="utf-8")).get("sounds", {})
    idx = sfx_index()
    stems: set = set()
    for k, v in locks.items():
        if k.startswith("_") or not isinstance(v, dict):
            continue
        val = v.get("value", v)
        for layer in (val.get("layers", []) if isinstance(val, dict) else []):
            for f in layer.get("files", []):
                stems.add(str(f))
    rows = []
    missing = []
    for s in sorted(stems):
        p = idx.get(s)
        if p is None:
            missing.append(s)
            continue
        rows.append(stats(p))
    r = np.array([row["rms50"] for row in rows])
    pk = np.array([row["peak"] for row in rows])
    out = {"files": len(rows), "missing": missing, "rms50_median": round(float(np.median(r)), 2), "rms50_p25": round(float(np.percentile(r, 25)), 2),
           "rms50_p75": round(float(np.percentile(r, 75)), 2), "peak_median": round(float(np.median(pk)), 2), "rows": rows}
    LOCKED_JSON.parent.mkdir(parents=True, exist_ok=True)
    LOCKED_JSON.write_text(json.dumps(out, indent=1), encoding="utf-8")
    print(f"locked files {len(rows)} (missing {len(missing)}): rms50 median {out['rms50_median']} dBFS (p25 {out['rms50_p25']}, p75 {out['rms50_p75']}),"
          f" peak median {out['peak_median']} -> {LOCKED_JSON}")
    return 0


def locked_median() -> float:
    if not LOCKED_JSON.exists():
        locked()
    return float(json.loads(LOCKED_JSON.read_text(encoding="utf-8"))["rms50_median"])


def fetch(url: str, out: str) -> int:
    if not url.startswith("https://backblaze.pixellab.ai/"):
        print("FAIL: only PixelLab CDN links")
        return 2
    p = Path(out) if Path(out).is_absolute() else ROOT / out
    p.parent.mkdir(parents=True, exist_ok=True)
    r = subprocess.run(["curl", "-s", "-f", "-o", str(p), url], capture_output=True, timeout=90)  # urllib gets 403 from the CDN; curl does not
    if r.returncode != 0 or not p.exists():
        print(f"FAIL: curl exit {r.returncode}")
        return 1
    print(f"OK {p} {p.stat().st_size} bytes")
    return 0


def write_wav(path: Path, x: np.ndarray) -> None:
    from scipy.io import wavfile
    path.parent.mkdir(parents=True, exist_ok=True)
    wavfile.write(str(path), SR, (np.clip(x, -1.0, 1.0) * 32767.0).astype(np.int16))


def make(src: str, dst: str, target: float | None, fade: float, maxlen: float = 0.0, glint: float = 0.0, rate: float = 1.0, onset: bool = False) -> int:
    sp = Path(src) if Path(src).is_absolute() else ROOT / src
    dp = Path(dst) if Path(dst).is_absolute() else ROOT / dst
    x = decode(sp)
    if x.size == 0:
        print("FAIL: empty")
        return 1
    x = x - float(np.mean(x))
    if abs(rate - 1.0) > 1e-4:  # a variant of one take: played faster (rate > 1: higher, shorter) or slower
        from scipy.signal import resample
        x = resample(x, max(8, int(round(x.size / rate))))
    thr = 10 ** (-48 / 20)
    env = np.abs(x)
    above = np.nonzero(env > thr)[0]
    if above.size:
        a = max(0, int(above[0]) - int(0.003 * SR))
        b = min(x.size, int(above[-1]) + int(0.02 * SR))
        x = x[a:b]
    if glint > 0.0:  # the gold tell: a soft rising bell glint over the breath (synthesized partials, CC0), so it never reads as the hall sweep
        t = np.arange(x.size) / SR
        rise = np.clip((t - 0.2 * t[-1]) / max(0.6 * t[-1], 1e-3), 0.0, 1.0) ** 2
        g = sum(a0 * np.sin(2 * np.pi * f0 * t + ph) for f0, a0, ph in ((1318.5, 1.0, 0.0), (1975.5, 0.6, 1.1), (2637.0, 0.35, 2.3), (3951.0, 0.2, 0.7)))
        g = g * rise * (1.0 + 0.15 * np.sin(2 * np.pi * 6.0 * t))
        x = x + g / max(float(np.abs(g).max()), 1e-9) * float(np.abs(x).max()) * glint
    if onset:  # an impact starts on its tick: cut everything before the envelope first reaches -20 dB of its peak (5 ms of lead kept)
        n5 = int(0.005 * SR)
        env = np.convolve(np.abs(x), np.ones(n5) / n5, mode="same")
        k = int(np.argmax(env > float(env.max()) * 0.1))
        x = x[max(0, k - n5):].copy()
    if maxlen > 0.0 and x.size > int(maxlen * SR):
        x = x[: int(maxlen * SR)].copy()  # a hurt or a pip is short: cut, then the fade below closes it
    nf = min(x.size, int(fade * SR))
    if nf > 0:
        x[-nf:] *= np.linspace(1.0, 0.0, nf) ** 2
    ni = min(x.size, int(0.002 * SR))
    if ni > 0:
        x[:ni] *= np.linspace(0.0, 1.0, ni)
    cap = locked_median()
    want = min(target if target is not None else cap, cap)
    g = 10 ** ((want - db(rms50(x))) / 20)
    pk = float(np.abs(x).max()) * g
    if pk > 10 ** (PEAK_CAP / 20):
        g *= 10 ** (PEAK_CAP / 20) / pk
    x = x * g
    write_wav(dp, x)
    s = stats(dp)
    print(f"{dp.name}: {s['sec']} s  peak {s['peak']}  rms50 {s['rms50']} (cap {cap})")
    return 0


def check(files: list) -> int:
    cap = locked_median()
    bad = 0
    for f in files:
        p = Path(f) if Path(f).is_absolute() else ROOT / f
        s = stats(p)
        ok = s["peak"] <= PEAK_CAP + 0.05 and s["rms50"] <= cap + 0.05
        bad += 0 if ok else 1
        print(f"{'OK ' if ok else 'BAD'} {p.name:<34} {s['sec']:>6} s  peak {s['peak']:>7}  rms50 {s['rms50']:>7}  (caps {PEAK_CAP} / {cap})")
    return 1 if bad else 0


def sheet(png: str, files: list) -> int:
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    n = len(files)
    cols = 3
    rows = (n + cols - 1) // cols
    fig, axes = plt.subplots(rows * 2, cols, figsize=(cols * 4.2, rows * 3.0), gridspec_kw={"height_ratios": [1, 2] * rows})
    axes = np.atleast_2d(axes)
    for i, f in enumerate(files):
        r, c = (i // cols) * 2, i % cols
        if f == "-":  # an empty cell (a row with fewer takes)
            axes[r, c].axis("off")
            axes[r + 1, c].axis("off")
            continue
        p = Path(f) if Path(f).is_absolute() else ROOT / f
        x = decode(p)
        t = np.arange(x.size) / SR
        axes[r, c].plot(t, x, lw=0.5, color="#333")
        axes[r, c].set_ylim(-1, 1)
        axes[r, c].set_title(f"{p.stem}  {x.size / SR:.2f}s pk {db(float(np.abs(x).max()))} rms50 {db(rms50(x))}", fontsize=7)
        axes[r, c].tick_params(labelsize=6)
        axes[r + 1, c].specgram(x + 1e-9, NFFT=512, Fs=SR, noverlap=384, cmap="magma", vmin=-120)
        axes[r + 1, c].set_ylim(0, 16000)
        axes[r + 1, c].tick_params(labelsize=6)
    for j in range(n, rows * cols):
        axes[(j // cols) * 2, j % cols].axis("off")
        axes[(j // cols) * 2 + 1, j % cols].axis("off")
    fig.tight_layout()
    out = Path(png) if Path(png).is_absolute() else ROOT / png
    out.parent.mkdir(parents=True, exist_ok=True)
    fig.savefig(out, dpi=90)
    print(f"sheet {out.resolve()}")
    return 0


def main() -> int:
    a = sys.argv[1:]
    if not a:
        print(__doc__)
        return 64
    opts = dict(x[2:].split("=", 1) for x in a if x.startswith("--") and "=" in x)
    pos = [x for x in a if not x.startswith("--")]
    cmd = pos[0]
    if cmd == "locked":
        return locked()
    if cmd == "fetch":
        return fetch(pos[1], pos[2])
    if cmd == "make":
        return make(pos[1], pos[2], float(opts["db"]) if "db" in opts else None, float(opts.get("fade", "0.02")), float(opts.get("max", "0")), float(opts.get("glint", "0")), float(opts.get("rate", "1")), opts.get("onset", "0") == "1")
    if cmd == "check":
        return check(pos[1:])
    if cmd == "sheet":
        return sheet(pos[1], pos[2:])
    if cmd == "separate":
        return separate(pos[1:])
    print(__doc__)
    return 64



def features(path: Path) -> np.ndarray:
    """24 log band energies (mean over time, 60 Hz-16 kHz, log-spaced), the envelope in 8 equal parts, spectral flatness: one vector, z-scored by the caller."""
    x = decode(path)
    n = 1024
    hop = 256
    frames = [x[i:i + n] * np.hanning(n) for i in range(0, max(1, x.size - n), hop)] or [np.pad(x, (0, n - x.size)) * np.hanning(n)]
    spec = np.abs(np.fft.rfft(np.array(frames), axis=1)) ** 2
    freqs = np.fft.rfftfreq(n, 1 / SR)
    edges = np.geomspace(60, 16000, 25)
    bands = np.array([spec[:, (freqs >= edges[i]) & (freqs < edges[i + 1])].sum(axis=1).mean() for i in range(24)])
    bands = 10 * np.log10(bands / max(bands.sum(), 1e-12) + 1e-9)
    env = np.sqrt((x ** 2)[: x.size - x.size % 8].reshape(8, -1).mean(axis=1)) if x.size >= 8 else np.zeros(8)
    env = env / max(env.max(), 1e-9)
    flat = float(np.exp(np.mean(np.log(spec.mean(axis=0) + 1e-12))) / (spec.mean(axis=0).mean() + 1e-12))
    return np.concatenate([bands / 10.0, env, [flat * 4.0, np.log2(max(x.size / SR, 0.05)) * 1.5]])  # length is heard too


def separate(files: list) -> int:
    """Leave-one-out nearest neighbour over the takes: a take 'tells apart' when its nearest other take is of the same event (name before _0N)."""
    names = [Path(f).stem.rsplit("_", 1)[0] for f in files]
    fv = np.array([features(Path(f) if Path(f).is_absolute() else ROOT / f) for f in files])
    fv = (fv - fv.mean(axis=0)) / (fv.std(axis=0) + 1e-9)
    d = np.sqrt(((fv[:, None, :] - fv[None, :, :]) ** 2).sum(axis=2))
    np.fill_diagonal(d, np.inf)
    ok = 0
    for i, f in enumerate(files):
        j = int(np.argmin(d[i]))
        good = names[j] == names[i]
        ok += 1 if good else 0
        print(f"{'OK ' if good else 'MIX'} {Path(f).stem:<34} nearest {Path(files[j]).stem:<34} d {d[i, j]:.2f}")
    print(f"tells apart: {ok} of {len(files)} takes have their nearest neighbour in their own event")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
