#!/usr/bin/env python3
"""Run 63 lane S (the add-on's proof): a boss clip from its arena to its death with GG's el63 set, and the numbers beside it.

  python tools/r63s/boss_render.py --start=<JUMP TO beat> --secs=60 --name=<boss> [--dmg=10] [--f2.<row>=on|off ...] [--timeout=400]

Movie Maker (windowed, writes its audio to FILE: nothing sounds from the speakers), the shipped flags in memory (mute_all TRUE, music_off FALSE),
SOUND > R61 SFX and SOUND > R63 SFX ON. Out: proofs/r63/s/bosses/<name>/: Run 60 M's mix table (LUFS, true peak, clipped, the music under the
effects), sounds.json (every sound sent, with its second), moments.md (each el63 sound: the mix's loudest 50 ms in the 0.5 s after it over
the 2 s before; the effects over the music), spectrogram.png (the whole clip, every el63 sound marked). The movie and the WAVs are deleted after
the meters are read (keep=1 keeps them). Sound judged by meters and spectrograms only.
"""
from __future__ import annotations

import json
import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
sys.path.insert(0, str(ROOT / "tools" / "r60m"))
sys.path.insert(0, str(ROOT / "tools" / "r61s"))
os.environ.setdefault("CALAMITY_RUN_DIR", "r63")
from godot_slot import run_godot  # noqa: E402
import render_seam  # noqa: E402

SR = 48000


def r63_moments(out: Path) -> dict:
    import numpy as np
    sj = json.loads((out / "sounds.json").read_text(encoding="utf-8"))
    snd = sj["sounds"]
    x = render_seam._read(out / "mix.wav")
    m = render_seam._read(out / "music_stem.wav") if (out / "music_stem.wav").exists() else None
    x = x.mean(axis=1) if x.ndim == 2 else x  # the movie's stereo mix as one channel for the meters and the spectrogram
    if m is not None and m.ndim == 2:
        m = m.mean(axis=1)
    meta = json.loads((out / "music.json").read_text(encoding="utf-8"))
    master_db = next((float(b.get("db", 0.0)) for b in meta.get("buses", []) if b.get("name") == "Master"), 0.0)
    if m is not None:
        m = m * (10 ** ((float(meta.get("music_bus_db", 0.0)) + master_db) / 20.0))
    W = int(SR * 0.05)

    def peak50(a, s0, s1):
        i0, i1 = max(0, int(s0 * SR)), min(len(a), int(s1 * SR))
        best = 0.0
        for i in range(i0, max(i0 + 1, i1 - W), W // 2):
            seg = a[i:i + W]
            if len(seg):
                best = max(best, float(np.mean(seg ** 2)))
        return best

    def rms(a, s0, s1):
        s0, s1 = max(0, int(s0 * SR)), min(len(a), int(s1 * SR))
        return float(np.mean(a[s0:s1] ** 2)) if s1 > s0 else 0.0

    rows, counts = [], {}
    for e in snd:
        if e["layer"] != "r63":
            continue
        key = e["what"] + (" (held: " + e.get("why", "") + ")" if not e.get("went", True) else "")
        counts[key] = counts.get(key, 0) + 1
        if not e.get("went", True):
            continue
        t = float(e["s"])
        px = peak50(x, t, t + 0.5)
        before = rms(x, t - 2.0, t)
        row = {"s": t, "id": e["id"], "what": e["what"], "after_db": round(10 * np.log10(max(px, 1e-12)), 1),
               "stands_out_db": round(10 * np.log10(max(px, 1e-12) / max(before, 1e-12)), 1)}
        if m is not None:
            pm = rms(m, t, t + 0.5)
            row["fx_over_music_db"] = round(10 * np.log10(max(px - pm, 1e-12) / max(pm, 1e-12)), 1)
        rows.append(row)
    lines = ["| s | sound | moment | mix loudest 50 ms in the 0.5 s after (dBFS) | over the 2 s before (dB) | effects over the music (dB) |", "|---|---|---|---|---|---|"]
    for r in rows:
        lines.append(f"| {r['s']} | {r['id']} | {r['what']} | {r['after_db']} | {r['stands_out_db']} | {r.get('fx_over_music_db')} |")
    lines.append("")
    lines.append("el63 requests by moment: " + ", ".join(f"{k} {v}" for k, v in sorted(counts.items())))
    (out / "moments.md").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(lines[-1])
    # the spectrogram with every el63 sound marked
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    fig, ax = plt.subplots(figsize=(14, 4.2))
    ax.specgram(x + 1e-9, NFFT=1024, Fs=SR, noverlap=512, cmap="magma", vmin=-110)
    ax.set_ylim(0, 12000)
    col = {"hit": "#00e5ff", "hurt": "#ffd400", "stagger": "#ff3df0", "strike": "#7CFC00", "start": "#ffffff", "tell": "#ff6a00", "part": "#ff3df0"}
    for r in rows:
        ax.axvline(r["s"], color=col.get(r["what"], "#cccccc"), lw=0.7, alpha=0.8)
    ax.set_title(f"{out.name}: the mix (Movie Maker, to file). Lines: hit cyan, hurt yellow, stagger / part magenta, strike green, start white, tell orange", fontsize=8)
    ax.set_xlabel("s")
    fig.tight_layout()
    fig.savefig(out / "spectrogram.png", dpi=90)
    plt.close(fig)
    return {"rows": rows, "counts": counts}


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    if "table" in args:  # re-read a kept render's meters
        out = Path(args["table"])
        render_seam.table(out)
        r63_moments(out)
        if args.get("keep", "0") != "1":
            for big in ("mix.wav", "music_stem.wav", "fx_stem.wav", "music_on.wav", "out.avi"):
                if (out / big).exists():
                    (out / big).unlink()
        return 0
    name = args.get("name", "boss")
    out = Path(args.get("out", str(ROOT / "proofs" / "r63" / "s" / "bosses" / name)))
    out.mkdir(parents=True, exist_ok=True)
    for old in ("out.avi", "mix.wav", "music_stem.wav", "music.json", "mix.json", "clip.mp4", "sounds.json"):
        if (out / old).exists():
            (out / old).unlink()
    secs = float(args.get("secs", "60"))
    f2 = [f"--{k}={v}" for k, v in args.items() if k.startswith("f2.")]
    for row in ("r60_music", "r61_sfx", "r63_sfx"):
        if not any(a.startswith(f"--f2.{row}=") for a in f2):
            f2.append(f"--f2.{row}=on")
    cmd = ["--resolution", "640x360", "--windowed", "--path", str(ROOT), "--write-movie", str(out / "out.avi"), "--fixed-fps", "60",
           "res://tools/r63s/boss_render.tscn", "--", f"--start={args.get('start', 'snow_boss49')}", f"--max={secs + 10}", f"--dmg={args.get('dmg', '10')}", "--nocap",
           f"--secs={secs}", f"--out={out}", "--hear=Master,SFX,Music,MusicWorld", "--flags=ship"] + f2
    r = run_godot(cmd, timeout_s=int(args.get("timeout", "400")))
    (out / "godot.txt").write_text(r.stdout or "", encoding="utf-8", errors="replace")
    errs = [ln for ln in (r.stdout or "").splitlines() if "SCRIPT ERROR" in ln or "Parse Error" in ln]
    avi = out / "out.avi"
    if not avi.exists():
        print(f"FAIL: no movie (exit {r.returncode}, timed out {r.timed_out})")
        return 1
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(avi), "-vn", "-acodec", "pcm_s16le", str(out / "mix.wav")])
    if args.get("mp4", "0") == "1":
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(avi), "-c:v", "libx264", "-crf", "32", "-preset", "veryfast", "-pix_fmt", "yuv420p",
                        "-c:a", "aac", "-b:a", "128k", str(out / "clip.mp4")])
    avi.unlink()
    print(f"rendered {out} (godot exit {r.returncode}); SCRIPT ERRORs: {len(errs)}")
    render_seam.table(out)
    if (out / "sounds.json").exists():
        r63_moments(out)
    if args.get("keep", "0") != "1":
        for big in ("mix.wav", "music_stem.wav", "fx_stem.wav", "music_on.wav"):
            if (out / big).exists():
                (out / big).unlink()
    return 0 if not errs else 2


if __name__ == "__main__":
    raise SystemExit(main())
