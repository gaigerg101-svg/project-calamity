#!/usr/bin/env python3
"""Run 61 lane M: tools/r60m/render_seam.py with r61 defaults (slot R61M, proofs/r61/m/seams) and an explicit --audio-driver Dummy (GG 10:38: nothing audible; Movie Maker writes the audio to the file). Run 60 lane M (M4): render a seam clip with the OST heard (Godot Movie Maker, windowed 640x360, the DSM slot) and print its mix table.

  python tools/r60m/render_seam.py --start=<JUMP TO beat or title> --secs=60 --name=<clip> [--hear=Master,SFX,Music,MusicWorld]
                                   [--dmg=1] [--f2.r60_music=on] [--f2.<row>=on|off ...] [--timeout=300] [--extra=--choice=spared]
  python tools/r60m/render_seam.py --table=<dir>     the table again from a finished render

Out: proofs/r60/m/seams/<name>/ : mix.wav (what a player hears), music_stem.wav (the Music bus alone, pre-fader: the table adds the bus dB),
clip.mp4 (the 60 s clip, video + sound, for the lead's ears), music.json (the director's switches), mix.json (the numbers).
Flags: the render process unmutes only --hear (tools/r60m/render_seam.gd); data/config.json keeps lead.mute_all / music_off as they are.
The numbers: integrated loudness (EBU R128), true peak, sample peak, clipped samples of the mix; the music stem's loudness at its bus level;
the effects estimated as mix power minus music power per 400 ms (uncorrelated), so "music under the effects" = LUFS(fx) - LUFS(music);
the largest drop of the music's 400 ms RMS at each logged switch (a gap) and the most it rose over the louder side (an overlap).
Credit: the Movie Maker pattern is lane S's tools/r60s/render_mix.* (S found the headless crash).
"""
from __future__ import annotations

import json
import os
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
os.environ.setdefault("CALAMITY_RUN_DIR", "r61")
os.environ.setdefault("CALAMITY_USER_TAG", "calamity-demo-3-r61m")
os.environ.setdefault("CALAMITY_GODOT_SLOT", "Local\\CalamityGodotR60DSM")
from godot_slot import run_godot  # noqa: E402


def ebur(wav: Path, gain_db: float = 0.0) -> dict:
    af = (f"volume={gain_db}dB," if gain_db else "") + "ebur128=peak=true"
    r = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", str(wav), "-af", af, "-f", "null", "-"],
                       capture_output=True, text=True, errors="replace")
    t = r.stderr[r.stderr.rfind("Summary:"):]
    m = re.search(r"I:\s+(-?[\d.]+|-inf) LUFS", t)
    p = re.search(r"Peak:\s+(-?[\d.]+|-inf) dBFS", t)
    return {"lufs": float(m.group(1)) if m and m.group(1) != "-inf" else None,
            "tp": float(p.group(1)) if p and p.group(1) != "-inf" else None}


def _read(wav: Path):
    import numpy as np
    r = subprocess.run(["ffmpeg", "-v", "error", "-i", str(wav), "-ac", "2", "-ar", "48000", "-f", "f32le", "-"], capture_output=True)
    return np.frombuffer(r.stdout, dtype=np.float32).reshape(-1, 2).astype(np.float64)


def _lag(a, b) -> int:
    """The lag (samples, |lag| <= 9600) that best lines the music stem b up with the mix a (FFT cross-correlation on the loudest 8 s)."""
    import numpy as np
    n = min(len(a), len(b), 48000 * 8)
    cs = np.concatenate([[0.0], np.cumsum(b ** 2)])
    e = cs[48000:] - cs[:-48000] if len(b) > 48000 else np.array([0.0])  # 1 s energy, by a running sum
    i0 = int(np.argmax(e[: max(1, len(b) - n)])) if len(b) > n else 0
    A = a[i0:i0 + n]
    B = b[i0:i0 + n]
    L = 1 << int(np.ceil(np.log2(2 * n)))
    c = np.fft.irfft(np.fft.rfft(A, L) * np.conj(np.fft.rfft(B, L)), L)
    c = np.concatenate([c[-9600:], c[:9601]])
    return int(np.argmax(c)) - 9600


def _write_wav(path: Path, y) -> None:
    import numpy as np
    p = subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", "48000", "-ac", "2", "-i", "-", str(path)],
                       input=np.asarray(y, dtype=np.float32).tobytes(), capture_output=True)
    if p.returncode != 0:
        raise RuntimeError(p.stderr[:200])


def table(out: Path) -> int:
    import numpy as np
    meta = json.loads((out / "music.json").read_text(encoding="utf-8")) if (out / "music.json").exists() else {}
    mix_w, stem_w = out / "mix.wav", out / "music_stem.wav"
    # the stem is recorded on the Music bus before its own fader: the music in the mix = stem x Music fader x Master fader
    master_db = next((float(b.get("db", 0.0)) for b in meta.get("buses", []) if b.get("name") == "Master"), 0.0)
    bus_db = float(meta.get("music_bus_db", 0.0)) + master_db
    res: dict = {"name": out.name, "seconds": meta.get("seconds"), "flags": {k: meta.get(k) for k in ("mute_all", "music_off", "r60_music", "r60_sfx", "hear", "ship_flags", "bus_mutes")},
                 "sliders": {k: meta.get(k) for k in ("master_slider", "music_slider", "sfx_slider")}, "music_bus_db": bus_db}
    mix = ebur(mix_w) if mix_w.exists() else {}
    res["mix"] = mix
    if mix_w.exists():
        x = _read(mix_w)
        a = np.abs(x)
        res["mix"]["sample_peak"] = round(float(20 * np.log10(max(a.max(), 1e-9))), 2)
        res["mix"]["clipped"] = int((a >= 0.999).sum())
    if stem_w.exists():
        res["music"] = ebur(stem_w, bus_db)
        m = _read(stem_w) * (10 ** (bus_db / 20.0))
        if mix_w.exists():
            n = min(len(m), len(x))
            w = 19200  # 400 ms
            k = n // w
            pm = (m[: k * w] ** 2).mean(axis=1).reshape(k, w).mean(axis=1)
            px = (x[: k * w] ** 2).mean(axis=1).reshape(k, w).mean(axis=1)
            pf = np.clip(px - pm, 1e-12, None)
            act = pf > 1e-7  # windows where effects sound at all
            if act.any():
                res["fx_minus_music_db_active"] = round(float(10 * np.log10(pf[act].mean() / max(pm[act].mean(), 1e-12))), 2)
            res["fx_minus_music_db_all"] = round(float(10 * np.log10(pf.mean() / max(pm.mean(), 1e-12))), 2)
            # the exact effects stem: mix - music (the stem is recorded inside the same mix; a small fixed lag found by FFT correlation),
            # then K-weighted loudness (EBU R128) of each over the stretch where the music sounds
            lag = _lag(x[:n, 0], m[:n, 0])
            mm = np.zeros_like(x[:n])
            if lag >= 0:
                mm[lag:] = m[: n - lag]
            else:
                mm[: n + lag] = m[-lag:n]
            fx = x[:n] - mm
            on = np.where(10 * np.log10((mm ** 2).mean(axis=1).reshape(-1)[: (n // w) * w].reshape(-1, w).mean(axis=1) + 1e-12) > -60)[0]
            res["stem_lag_samples"] = int(lag)
            if len(on):
                a0, a1 = int(on[0]) * w, int(on[-1] + 1) * w
                _write_wav(out / "fx_stem.wav", fx[a0:a1])
                _write_wav(out / "music_on.wav", mm[a0:a1])
                fl, ml = ebur(out / "fx_stem.wav"), ebur(out / "music_on.wav")
                res["while_music_sounds"] = {"from_s": round(a0 / 48000, 1), "to_s": round(a1 / 48000, 1), "fx_lufs": fl["lufs"], "music_lufs": ml["lufs"],
                                             "music_under_fx_db": round(fl["lufs"] - ml["lufs"], 1) if fl["lufs"] is not None and ml["lufs"] is not None else None}
            # gaps / overlaps at the director's switches (t in its clock: the render's clock starts with the director)
            sw = [e for e in (meta.get("ost", {}) or {}).get("track_log", []) if e.get("how") in ("start", "resume", "loop_start", "loop", "swell", "calm")]
            db = 10 * np.log10(pm + 1e-12)
            rows = []
            for e in sw:
                i = int(float(e["t"]) / 0.4)
                if 3 <= i < k - 8 and float(np.median(db[i - 3:i])) > -60.0:
                    before = float(np.median(db[i - 3:i]))
                    during = db[i:i + 8]
                    rows.append({"t": e["t"], "track": e["track"], "how": e["how"], "min_drop_db": round(float(during.min()) - before, 1),
                                 "max_rise_db": round(float(during.max()) - max(before, float(np.median(db[i + 8:i + 11])) if i + 11 < k else before), 1)})
            res["switches"] = rows
    res["ost"] = {k: (meta.get("ost") or {}).get(k) for k in ("cost_us_max", "cost_us_avg", "frames", "stream_waits_ms", "moments")}
    res["track_log"] = (meta.get("ost") or {}).get("track_log", [])
    (out / "mix.json").write_text(json.dumps(res, indent=1), encoding="utf-8")
    mu = res.get("music", {})
    print(f"| clip | {out.name} ({res['seconds']} s) |")
    print("|---|---|")
    print(f"| mix integrated / true peak / sample peak | {mix.get('lufs')} LUFS / {mix.get('tp')} dBTP / {mix.get('sample_peak')} dBFS, clipped {mix.get('clipped')} |")
    print(f"| music alone (at its level in the mix: Music + Master faders {bus_db:+.1f} dB) | {mu.get('lufs')} LUFS, {mu.get('tp')} dBTP |")
    wm = res.get("while_music_sounds", {})
    print(f"| while the music sounds ({wm.get('from_s')}-{wm.get('to_s')} s): effects / music / music under the effects | {wm.get('fx_lufs')} LUFS / {wm.get('music_lufs')} LUFS / **{wm.get('music_under_fx_db')} dB** (stem lag {res.get('stem_lag_samples')} samples) |")
    print(f"| power ratio fx / music (where effects sound / whole clip) | {res.get('fx_minus_music_db_active')} dB / {res.get('fx_minus_music_db_all')} dB |")
    print(f"| switches | {', '.join(str(r['t']) + ' ' + r['track'][4:] + ' ' + r['how'] + ' drop ' + str(r['min_drop_db']) for r in res.get('switches', []))} |")
    print(f"| director cost max / avg | {res['ost'].get('cost_us_max')} us / {res['ost'].get('cost_us_avg')} us, stream waits {res['ost'].get('stream_waits_ms')} ms |")
    print(f"| flags in the render | {res['flags']} sliders {res['sliders']} |")
    return 0


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    if "table" in args:
        return table(Path(args["table"]))
    start = args.get("start", "title")
    secs = float(args.get("secs", "60"))
    name = args.get("name", start)
    out = Path(args.get("out", str(ROOT / "proofs" / "r61" / "m" / "seams" / name)))
    out.mkdir(parents=True, exist_ok=True)
    for old in ("out.avi", "mix.wav", "music_stem.wav", "music.json", "mix.json", "clip.mp4"):
        if (out / old).exists():
            (out / old).unlink()
    f2 = [f"--{k}={v}" for k, v in args.items() if k.startswith("f2.")]
    if not any(a.startswith("--f2.r60_music=") for a in f2):
        f2.append("--f2.r60_music=on")
    extra = [e for e in args.get("extra", "").split(" ") if e]
    if args.get("flags") == "ship":
        extra.append("--flags=ship")  # lead.mute_all TRUE, lead.music_off FALSE in the render's memory; the game's own mute rule decides
    cmd = ["--audio-driver", "Dummy", "--resolution", "640x360", "--windowed", "--path", str(ROOT), "--write-movie", str(out / "out.avi"), "--fixed-fps", "60",
           "res://tools/r60m/render_seam.tscn", "--", f"--start={start}", f"--max={secs + 10}", f"--dmg={args.get('dmg', '1')}", "--nocap",
           f"--secs={secs}", f"--out={out}", f"--hear={args.get('hear', 'Master,SFX,Music,MusicWorld')}"] + f2 + extra
    r = run_godot(cmd, timeout_s=int(args.get("timeout", "300")))
    (out / "godot.txt").write_text(r.stdout or "", encoding="utf-8", errors="replace")
    errs = [ln for ln in (r.stdout or "").splitlines() if "SCRIPT ERROR" in ln or "Parse Error" in ln]
    avi = out / "out.avi"
    if not avi.exists():
        print(f"FAIL: no movie written (exit {r.returncode}, timed out {r.timed_out}); see {out / 'godot.txt'}")
        return 1
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(avi), "-vn", "-acodec", "pcm_s16le", str(out / "mix.wav")])
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(avi), "-c:v", "libx264", "-crf", "30", "-preset", "veryfast", "-pix_fmt", "yuv420p",
                    "-c:a", "aac", "-b:a", "160k", str(out / "clip.mp4")])
    avi.unlink()
    print(f"rendered {out} (godot exit {r.returncode}, timed out {r.timed_out}); SCRIPT ERRORs: {len(errs)}")
    for e in errs[:5]:
        print("  ", e[:200])
    table(out)
    if args.get("keep", "0") != "1":  # disk floor: keep the numbers and the clip; the stems are rebuilt by a new render
        for big in ("mix.wav", "music_stem.wav", "fx_stem.wav", "music_on.wav"):
            if (out / big).exists():
                (out / big).unlink()
        import shutil
        for d in ("stills", "spots", "sheets"):
            if (out / d).is_dir():
                shutil.rmtree(out / d, ignore_errors=True)
    return 0 if not errs else 2


if __name__ == "__main__":
    raise SystemExit(main())
