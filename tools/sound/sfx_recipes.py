"""Build layered combat sounds from the ElevenLabs stems (transient + body + sub + tail), several candidates each.

Run from the calamity-demo-3 folder, AFTER sort_downloads.py --go:
    python tools/sound/sfx_recipes.py            (renders every recipe)
    python tools/sound/sfx_recipes.py ferrum     (only recipes whose name contains "ferrum")
Output: audio/_source/layered/<recipe>/<recipe>_cNN.wav and audio/_source/layered/listen.html
(open listen.html in a browser, play the candidates, keep the best one or two per recipe).
Needs only Python 3 and numpy. Recipes live in tools/sound/recipes.json.
"""
import json
import zlib
import struct
import sys
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
STEMS = ROOT / "audio" / "_source" / "elevenlabs"
OUT = ROOT / "audio" / "_source" / "layered"
RECIPES = Path(__file__).resolve().parent / "recipes.json"
SR = 48000


def read_wav(p: Path) -> np.ndarray:
    data = p.read_bytes()
    if data[:4] != b"RIFF" or data[8:12] != b"WAVE":
        raise ValueError(f"not a wav: {p}")
    i, fmt, raw = 12, None, None
    while i + 8 <= len(data):
        cid, size = data[i:i + 4], struct.unpack("<I", data[i + 4:i + 8])[0]
        body = data[i + 8:i + 8 + size]
        if cid == b"fmt ":
            tag, ch, sr, _, _, bits = struct.unpack("<HHIIHH", body[:16])
            if tag == 0xFFFE and len(body) >= 26:
                tag = struct.unpack("<H", body[24:26])[0]
            fmt = (tag, ch, sr, bits)
        elif cid == b"data":
            raw = body
        i += 8 + size + (size & 1)
    tag, ch, sr, bits = fmt
    if tag == 3:
        x = np.frombuffer(raw, dtype="<f4" if bits == 32 else "<f8").astype(np.float64)
    elif bits == 16:
        x = np.frombuffer(raw[: len(raw) // 2 * 2], dtype="<i2") / 32768.0
    elif bits == 24:
        b = np.frombuffer(raw[: len(raw) // 3 * 3], dtype=np.uint8).reshape(-1, 3).astype(np.int32)
        v = b[:, 0] | (b[:, 1] << 8) | (b[:, 2] << 16)
        v = np.where(v >= 1 << 23, v - (1 << 24), v)
        x = v / float(1 << 23)
    elif bits == 32:
        x = np.frombuffer(raw[: len(raw) // 4 * 4], dtype="<i4") / float(1 << 31)
    else:
        raise ValueError(f"unsupported {bits}-bit: {p}")
    x = x[: len(x) // ch * ch].reshape(-1, ch).mean(axis=1)
    if sr != SR:
        t = np.arange(int(len(x) * SR / sr)) * sr / SR
        x = np.interp(t, np.arange(len(x)), x)
    return x


def write_wav(p: Path, x: np.ndarray) -> None:
    p.parent.mkdir(parents=True, exist_ok=True)
    pcm = (np.clip(x, -1, 1) * 32767).astype("<i2").tobytes()
    hdr = b"RIFF" + struct.pack("<I", 36 + len(pcm)) + b"WAVEfmt " + struct.pack("<IHHIIHH", 16, 1, 1, SR, SR * 2, 2, 16)
    p.write_bytes(hdr + b"data" + struct.pack("<I", len(pcm)) + pcm)


def strip_lead(x: np.ndarray, db: float = -36.0) -> np.ndarray:
    peak = np.max(np.abs(x)) or 1.0
    idx = np.nonzero(np.abs(x) > peak * 10 ** (db / 20))[0]
    return x[max(0, idx[0] - 24):] if len(idx) else x


def pitch(x: np.ndarray, r: float) -> np.ndarray:
    if abs(r - 1.0) < 1e-3:
        return x
    t = np.arange(0, len(x) - 1, r)
    return np.interp(t, np.arange(len(x)), x)


def fade_out(x: np.ndarray, ms: float) -> np.ndarray:
    n = min(len(x), int(SR * ms / 1000))
    if n > 1:
        x = x.copy()
        x[-n:] *= np.linspace(1, 0, n) ** 2
    return x


def variants(stem: str) -> list[Path]:
    d = STEMS / stem
    return sorted(d.glob("*.wav")) if d.is_dir() else []


def render(name: str, r: dict, rng: np.random.Generator, log: list[str]) -> np.ndarray | None:
    length = int(SR * r.get("len", 0.6))
    mix = np.zeros(length + SR)
    used = 0
    for L in r["layers"]:
        files = variants(L["stem"])
        if not files:
            log.append(f"  {name}: missing stem {L['stem']} (skipped)")
            continue
        x = strip_lead(read_wav(files[rng.integers(len(files))]))
        x = pitch(x, L.get("pitch", 1.0) * (1 + rng.uniform(-0.03, 0.03)))
        x = x[: int(SR * L.get("trim_ms", 600) / 1000)]
        x = fade_out(x, L.get("fade_ms", 30))
        peak = np.max(np.abs(x)) or 1.0
        g = 10 ** ((L.get("gain_db", 0) + rng.uniform(-1.5, 1.5)) / 20)
        o = int(SR * L.get("offset_ms", 0) / 1000)
        n = min(len(x), len(mix) - o)
        mix[o:o + n] += x[:n] / peak * g
        used += 1
    if used == 0:
        return None
    drive = r.get("drive", 1.5)
    y = np.tanh(drive * mix) / np.tanh(drive)
    y = fade_out(y[:length], r.get("end_fade_ms", 40))
    return y / (np.max(np.abs(y)) or 1.0) * 10 ** (-1 / 20)


def main() -> None:
    recipes = json.loads(RECIPES.read_text())["recipes"]
    only = sys.argv[1] if len(sys.argv) > 1 else ""
    log, made = [], {}
    for name, r in recipes.items():
        if only and only not in name:
            continue
        rng = np.random.default_rng(zlib.crc32(name.encode()))
        made[name] = []
        for c in range(1, r.get("candidates", 4) + 1):
            y = render(name, r, rng, log if c == 1 else [])
            if y is None:
                break
            p = OUT / name / f"{name}_c{c:02d}.wav"
            write_wav(p, y)
            made[name].append(p)
        print(f"{name}: {len(made[name])} candidates")
    for line in log:
        print(line)
    rows = []
    for name, files in made.items():
        r = recipes[name]
        players = "".join(f'<div><b>c{i + 1:02d}</b><br><audio controls src="{f.relative_to(OUT).as_posix()}"></audio></div>'
                          for i, f in enumerate(files))
        old = r.get("compare", "")
        oldp = f'<div><b>now in game</b><br><audio controls src="../../../{old}"></audio></div>' if old else ""
        rows.append(f"<section><h2>{name}</h2><p>{r.get('use', '')}</p><div class=row>{oldp}{players}</div></section>")
    html = ("<!doctype html><meta charset=utf-8><title>Calamity layered SFX</title><style>body{background:#16141f;color:#eee;"
            "font-family:sans-serif;margin:24px}section{border-top:1px solid #444;padding:8px 0}.row{display:flex;gap:16px;"
            "flex-wrap:wrap}h2{color:#f2a93b;margin:6px 0}</style><h1>Layered combat sounds</h1><p>Play each, note the best "
            "candidate per row. 'now in game' is the current sound for comparison.</p>" + "".join(rows))
    (OUT / "listen.html").write_text(html, encoding="utf-8")
    print(f"\nOpen {OUT / 'listen.html'}")


if __name__ == "__main__":
    main()
