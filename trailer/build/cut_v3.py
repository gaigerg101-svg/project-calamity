"""Run 64 TR: the v3.1 cut on GG's Crown of Ashes (trailer/music/trailer_v4_crown_of_ashes.wav: only read, never written).
Every cut lands on a measured music time (trailer/build/onsets.py -> onsets_crown.json) at the nearest 1/60 s frame; every shot is cut
from a native 640x360 lossless take (tools/record.ps1 -Bot -Native, Movie Maker, 60 fps); the cards are alagard capitals, white on black,
drawn at native size; the whole timeline is scaled x3 NEAREST once at the end. The game sounds of GG's plan section 5 (audio/sfx/el61, el63,
the locked parry) are laid under the music at -6 to -14 dB; the music ducks -3 dB for 250 ms under each; loudness is metered.

  python trailer/build/cut_v3.py [--shots=shots_v3.json] [--out=trailer/calamity_trailer.mp4] [--table] [--allow_hurt]
"""
from __future__ import annotations

import hashlib
import json
import re
import subprocess
import sys
import wave
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
CAP = ROOT / "captures"
SEG = CAP / "cut_v3"
MUSIC = ROOT / "trailer" / "music" / "trailer_v4_crown_of_ashes.wav"
MUSIC_SHA = "5151ac20ac4acab7fbda63f4a2ed67d7bf389c4b5d77e5d9d2d5fc25e603ee30"
FONT = ROOT / "assets" / "approved" / "fonts" / "alagard.ttf"
FPS = 60
END_S = 59.950  # the music is 60.000 s; the export stops 3 frames early so the container never reads over 60.0 s

# Named music times (s), measured on Crown of Ashes by onsets.py (beats every ~0.42 s, a bar 1.68 s; drums in at 21.215; THE HIT 55.540).
T: dict[str, float] = {
    "open": 0.0, "c2": 1.895, "f1": 3.505, "f2": 4.430, "home": 5.280, "t1": 6.120, "t2": 6.970, "y1": 7.805, "y2": 8.645, "y3": 9.485,
    "y4": 10.330, "y5": 11.580, "w1": 13.255, "w2": 14.505, "p1": 15.775, "p2": 17.025, "p3": 17.875, "p4": 18.715, "p5": 19.545,
    "p6": 20.380, "drums": 21.215, "fo1": 22.905, "fo2": 24.200, "fo3": 25.025, "fo4": 26.280, "mapS": 27.110, "sn1": 27.960,
    "sn2": 28.790, "sn3": 30.470, "sn4": 31.315, "mapW": 32.150, "wa1": 32.995, "wa2": 34.250, "wa3": 35.505, "wa4": 36.760,
    "wa5": 38.020, "mapC": 38.855, "ca1": 39.705, "ca2": 40.540, "b1": 41.800, "b2": 43.475, "b3": 45.155, "b4": 46.835,
    "b5": 48.515, "b6": 50.195, "b7": 51.035, "b8": 51.865, "b9": 52.710, "b10": 53.555, "breath": 54.410, "dark": 54.825,
    "hit": 55.540, "e2": 56.835, "e3": 58.090, "end": END_S,
}
SHOTS_FILE = Path(__file__).with_name("shots_v3.json")
OUT = ROOT / "trailer" / "calamity_trailer.mp4"
for a in sys.argv[1:]:
    if a.startswith("--shots="):
        SHOTS_FILE = Path(a.split("=", 1)[1]).resolve()
    elif a.startswith("--out="):
        OUT = Path(a.split("=", 1)[1]).resolve()

WHITE = (255, 255, 255)


def frame(t: float) -> int:
    return int(round(t * FPS))


def run(cmd: list[str]) -> subprocess.CompletedProcess:
    r = subprocess.run(cmd, capture_output=True, text=True)
    if r.returncode != 0:
        print(" ".join(cmd))
        print(r.stderr[-3000:])
        raise SystemExit("ffmpeg failed")
    return r


def count_frames(p: Path) -> int:
    r = subprocess.run(["ffprobe", "-v", "error", "-count_packets", "-select_streams", "v:0", "-show_entries", "stream=nb_read_packets",
                        "-of", "csv=p=0", str(p)], capture_output=True, text=True)
    return int(r.stdout.strip() or "0")


def take_path(take: str) -> Path:
    p = CAP / take
    return p if p.exists() else CAP / "r64" / take


def take_events(take: str) -> list[tuple[int, str]]:
    lg = take_path(take).with_suffix(".log")
    if not lg.exists():
        return []
    raw = lg.read_bytes()
    txt = raw.decode("utf-16") if raw[:2] in (bytes([255, 254]), bytes([254, 255])) else raw.decode("utf-8", "replace")
    start, ev = 0, []
    for line in txt.splitlines():
        if line.startswith("RECORD_START "):
            start = int(line.split()[1])
        elif line.startswith("R62R ") and line.split()[1].isdigit():
            parts = line.split(" ", 2)
            ev.append((int(parts[1]), parts[2] if len(parts) > 2 else ""))
    return [(f - start, e) for f, e in ev]


BLINK_F = 60


def clean_check(rows: list[dict]) -> int:
    bad = 0
    for r in rows:
        if r["kind"] not in ("clip", "freeze"):
            continue
        ev = take_events(r["take"])
        a = int(r["in"])
        b = a + (r["n"] if r["kind"] == "clip" else 1)
        hurt = [(f, e) for f, e in ev if a - BLINK_F <= f < b and (e.startswith("hero_hurt") or e.startswith("hero_died"))]
        if hurt:
            bad += 1
            print("  HURT in %s: %s" % (r["id"], hurt[:3]))
    print("CLEAN CHECK: %d shots with the hero hurt (0 = every shot clean)" % bad)
    return bad


def card_png(lines: list[dict], out: Path) -> Path:
    """White alagard capitals on black, native 640x360 (scaled x3 nearest with the rest). lines: {text, size (px, a multiple of 16), y}.
    Drawn without anti-aliasing (fontmode 1): every pixel is white or black."""
    im = Image.new("RGB", (640, 360), (0, 0, 0))
    d = ImageDraw.Draw(im)
    d.fontmode = "1"
    for ln in lines:
        f = ImageFont.truetype(str(FONT), int(ln.get("size", 16)))
        txt = str(ln["text"]).upper()
        w = d.textlength(txt, font=f)
        x = int(round((640 - w) / 2.0))
        d.text((x, int(ln["y"])), txt, font=f, fill=WHITE)
    im.save(out)
    return out


def build_segment(i: int, r: dict) -> Path:
    out = SEG / ("s%02d_%s.mkv" % (i, r["id"]))
    n = r["n"]
    enc = ["-c:v", "libx264rgb", "-preset", "veryfast", "-qp", "0", "-pix_fmt", "rgb24", "-r", str(FPS)]
    if r["kind"] == "clip":
        a = int(r["in"])
        vf = "trim=start_frame=%d:end_frame=%d,setpts=N/(%d*TB),format=rgb24" % (a, a + n, FPS)
        run(["ffmpeg", "-v", "error", "-y", "-i", str(take_path(r["take"])), "-vf", vf, "-frames:v", str(n)] + enc + [str(out)])
    elif r["kind"] == "freeze":
        a = int(r["in"])
        vf = "trim=start_frame=%d:end_frame=%d,setpts=N/(%d*TB),tpad=stop_mode=clone:stop=%d,format=rgb24" % (a, a + 1, FPS, n - 1)
        run(["ffmpeg", "-v", "error", "-y", "-i", str(take_path(r["take"])), "-vf", vf, "-frames:v", str(n)] + enc + [str(out)])
    elif r["kind"] == "black":
        run(["ffmpeg", "-v", "error", "-y", "-f", "lavfi", "-i", "color=c=black:s=640x360:r=%d" % FPS, "-frames:v", str(n),
             "-vf", "format=rgb24"] + enc + [str(out)])
    elif r["kind"] == "card":
        png = card_png(r["lines"], SEG / ("card_%02d_%s.png" % (i, r["id"])))
        run(["ffmpeg", "-v", "error", "-y", "-loop", "1", "-framerate", str(FPS), "-i", str(png), "-frames:v", str(n),
             "-vf", "format=rgb24"] + enc + [str(out)])
    got = count_frames(out)
    if got != n:
        raise SystemExit("segment %s: %d frames, wanted %d" % (out.name, got, n))
    return out


def sha(p: Path) -> str:
    return hashlib.sha256(p.read_bytes()).hexdigest()


# ------------------------------------------------------------------ the sound layer
def read_wav(p: Path, sr: int = 48000) -> np.ndarray:
    """float32 stereo at 48 kHz (ffmpeg decodes a copy into captures/cut_v3/; the source is only read)."""
    tmp = SEG / ("snd_" + p.stem + ".wav")
    if not tmp.exists():
        run(["ffmpeg", "-v", "error", "-y", "-i", str(p), "-ac", "2", "-ar", str(sr), "-c:a", "pcm_s16le", str(tmp)])
    with wave.open(str(tmp), "rb") as w:
        x = np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).astype(np.float32) / 32768.0
    return x.reshape(-1, 2)


def mix(sounds: list[dict], out: Path) -> dict:
    sr = 48000
    music = read_wav(MUSIC)
    n = int(round(END_S * sr))
    music = music[:n].copy()
    gain = np.ones(n, dtype=np.float32)
    layer = np.zeros_like(music)
    duck = 10 ** (-3.0 / 20.0)
    ramp = int(0.02 * sr)
    for s in sounds:
        t = float(s["t"]) if "t" in s else T[s["at"]] + float(s.get("off", 0.0))
        x = read_wav(ROOT / s["file"])
        g = 10 ** (float(s["db"]) / 20.0)
        a = int(round(t * sr))
        if a >= n:
            continue
        b = min(n, a + len(x))
        layer[a:b] += x[: b - a] * g
        d0, d1 = a, min(n, a + int(0.25 * sr))
        env = np.full(d1 - d0, duck, dtype=np.float32)
        k = min(ramp, len(env) // 2)
        if k > 0:
            env[:k] = np.linspace(1.0, duck, k)
            env[-k:] = np.linspace(duck, 1.0, k)
        gain[d0:d1] = np.minimum(gain[d0:d1], env)
    y = music * gain[:, None] + layer
    # a 20 ms fade-out at the very end (the ring-out is cut 50 ms early)
    f = int(0.02 * sr)
    y[-f:] *= np.linspace(1.0, 0.0, f)[:, None]
    pk = float(np.max(np.abs(y)))
    raw = SEG / "mix_raw.wav"
    with wave.open(str(raw), "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes((np.clip(y, -1.0, 1.0) * 32767.0).astype(np.int16).tobytes())
    # a true-peak limiter only where the sum goes over -1.5 dBFS (the music itself peaks at -0.9 dBTP): the music level is unchanged elsewhere
    run(["ffmpeg", "-v", "error", "-y", "-i", str(raw), "-af", "alimiter=limit=0.84:attack=1:release=50:level=disabled", "-ar", str(sr),
         "-c:a", "pcm_s16le", str(out)])
    return {"sample_peak_before_limiter_dbfs": round(20 * np.log10(max(pk, 1e-9)), 2), "sounds": len(sounds)}


def loudness(p: Path) -> str:
    r = subprocess.run(["ffmpeg", "-hide_banner", "-i", str(p), "-af", "ebur128=peak=true", "-f", "null", "-"], capture_output=True, text=True)
    txt = r.stderr
    i = re.findall(r"I:\s+(-?[\d.]+) LUFS", txt)
    tp = re.findall(r"Peak:\s+(-?[\d.]+) dBFS", txt)
    return "integrated %s LUFS, true peak %s dBTP" % (i[-1] if i else "?", tp[-1] if tp else "?")


def main() -> None:
    data = json.loads(SHOTS_FILE.read_text(encoding="utf-8"))
    shots = data["shots"]
    rows = []
    for s in shots:
        a, b = frame(T[s["from"]]), frame(T[s["to"]])
        rows.append({**s, "f0": a, "n": b - a})
    print("SHOTS (from-to s, frames, kind, take @in)")
    for r in rows:
        print("  %-12s %6.3f-%6.3f %4d f %.2f s  %-6s %s @%s  %s" % (r["id"], r["f0"] / FPS, (r["f0"] + r["n"]) / FPS, r["n"], r["n"] / FPS,
              r["kind"], r.get("take", "-"), r.get("in", "-"), r.get("note", "")))
    long21 = [r["id"] for r in rows if r["f0"] < frame(21.215) and r["kind"] != "card" and r["n"] > frame(1.7)]
    print("FIRST 21 s: shots over 1.7 s (cards excepted): %s" % (long21 or "none"))
    if "--table" in sys.argv:
        return
    assert sha(MUSIC) == MUSIC_SHA, "the music file changed"
    pos = 0
    for r in rows:
        assert r["f0"] == pos, "gap or overlap before %s (%d vs %d)" % (r["id"], r["f0"], pos)
        assert r["n"] > 0, r["id"]
        pos += r["n"]
    assert pos == frame(END_S), "the timeline is %d frames, the export %d" % (pos, frame(END_S))
    if clean_check(rows) and "--allow_hurt" not in sys.argv:
        raise SystemExit("a shot shows the hero hurt: move its in frame")
    SEG.mkdir(parents=True, exist_ok=True)
    segs = [build_segment(i, r) for i, r in enumerate(rows)]
    lst = SEG / "list.txt"
    lst.write_text("".join("file '%s'\n" % s.as_posix() for s in segs), encoding="utf-8")
    joined = SEG / "joined_native.mkv"
    run(["ffmpeg", "-v", "error", "-y", "-f", "concat", "-safe", "0", "-i", str(lst), "-c", "copy", str(joined)])
    audio = SEG / "mix.wav"
    info = mix(data.get("sounds", []), audio)
    print("MIX %s; %s" % (info, loudness(audio)))
    total = frame(END_S)
    vf = "scale=iw*3:ih*3:flags=neighbor,format=yuv420p"
    run(["ffmpeg", "-v", "error", "-y", "-i", str(joined), "-i", str(audio), "-map", "0:v:0", "-map", "1:a:0", "-vf", vf,
         "-frames:v", str(total), "-r", str(FPS), "-c:v", "libx264", "-preset", "slow", "-profile:v", "high", "-b:v", "11M",
         "-maxrate", "16M", "-bufsize", "32M", "-x264-params", "keyint=120:min-keyint=1", "-c:a", "aac", "-b:a", "192k", "-ar", "48000",
         "-t", "%.3f" % END_S, "-movflags", "+faststart", str(OUT)])
    assert sha(MUSIC) == MUSIC_SHA, "the music file changed"
    print("WROTE %s (%.1f MB); export audio: %s" % (OUT, OUT.stat().st_size / 1e6, loudness(OUT)))


if __name__ == "__main__":
    main()
