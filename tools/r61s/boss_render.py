#!/usr/bin/env python3
"""Run 61 lane S (the add-on's B3): a boss clip from its arena to its death with GG's sounds, and the numbers beside it.

  python tools/r61s/boss_render.py --start=<JUMP TO beat> --secs=150 --name=<boss> [--dmg=10] [--f2.<row>=on|off ...] [--timeout=500]
Movie Maker (windowed, writes its audio to file: silent on the speakers), the shipped flags in memory (mute_all TRUE, music_off FALSE), SOUND >
R61 SFX ON. Out: proofs/r61/s/bosses/<name>/: lane M's mix table (render_seam: LUFS, true peak, clipped, the music under the effects) + sounds.json
(every sound sent, with its second) + moments.md: for each GG boss moment (intro, strikes, rage, death, boom, name card): the mix's 400 ms RMS
after it minus the 2 s before it ("stands out" > +3 dB), and around every tell the effects stem over the music stem ("the music never masks a
tell": effects >= music + 3 dB in the 400 ms after the tell). Sound judged by meters only.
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
os.environ.setdefault("CALAMITY_RUN_DIR", "r61")
os.environ.setdefault("CALAMITY_GODOT_SLOT", "Local\\CalamityGodotR61FS")
from godot_slot import run_godot  # noqa: E402
import render_seam  # noqa: E402  (lane M's mix table)

SR = 48000


def moments(out: Path) -> list:
    import numpy as np
    sj = json.loads((out / "sounds.json").read_text(encoding="utf-8"))
    snd = sj["sounds"]
    # a physics tick is 1/60 s of GAME time; during a slow-mo (Engine.time_scale < 1, the physics rate dropped with it) it is 1/(60 x scale) s of the
    # movie's audio: map each sound's tick time to the audio's clock with the logged time scale (the first boss clips' deaths were read 0.5-1 s early)
    ts = sj.get("sfx_bus", [])
    def to_audio(t_phys: float) -> float:
        if not ts:
            return t_phys
        a, prev_t, prev_k = 0.0, 0.0, 1.0
        for row in ts:
            t, k = float(row[0]), max(0.05, float(row[2]))
            if t >= t_phys:
                break
            a += (t - prev_t) / prev_k
            prev_t, prev_k = t, k
        return a + (t_phys - prev_t) / prev_k
    for e in snd:
        e["s_phys"] = e["s"]
        e["s"] = round(to_audio(float(e["s"])), 2)
    x = render_seam._read(out / "mix.wav")
    m = render_seam._read(out / "music_stem.wav") if (out / "music_stem.wav").exists() else None
    meta = json.loads((out / "music.json").read_text(encoding="utf-8"))
    master_db = next((float(b.get("db", 0.0)) for b in meta.get("buses", []) if b.get("name") == "Master"), 0.0)
    bus_db = float(meta.get("music_bus_db", 0.0)) + master_db
    if m is not None:
        m = m * (10 ** (bus_db / 20.0))

    def rms_db(a, s0, s1):
        s0, s1 = max(0, int(s0 * SR)), min(len(a), int(s1 * SR))
        if s1 <= s0:
            return None
        v = float(np.sqrt(np.mean(a[s0:s1] ** 2)))
        return round(20 * np.log10(max(v, 1e-9)), 1)

    W = int(SR * 0.05)

    def peak50(a, s0, s1):  # the loudest 50 ms RMS (power) in [s0, s1]
        i0, i1 = max(0, int(s0 * SR)), min(len(a), int(s1 * SR))
        best = 0.0
        for i in range(i0, max(i0 + 1, i1 - W), W // 2):
            seg = a[i:i + W]
            if len(seg):
                best = max(best, float(np.mean(seg ** 2)))
        return best

    rows = []
    for e in snd:
        if e["layer"] != "r61" or not e.get("went", True):
            continue
        t = float(e["s"])
        before = rms_db(x, t - 2.0, t)
        px = peak50(x, t, t + 0.5)
        after = round(10 * np.log10(max(px, 1e-12)), 1)
        row = {"s": t, "id": e["id"], "kind": e["kind"], "what": e["what"], "mix_after_db": after, "mix_before_db": before,
               "stands_out_db": round(after - before, 1) if before is not None else None}
        if m is not None:
            pm = float(np.mean(m[max(0, int(t * SR)):int((t + 0.5) * SR)] ** 2)) if int(t * SR) < len(m) else 0.0
            row["music_db"] = round(10 * np.log10(max(pm, 1e-12)), 1)
            pf = max(px - pm, 1e-12)
            row["fx_over_music_db"] = round(10 * np.log10(pf / max(pm, 1e-12)), 1)
        rows.append(row)
    lines = ["| s | sound | kind / moment | mix loudest 50 ms in the 0.5 s after | 2 s before (RMS) | stands out | effects over music (loudest 50 ms vs the music then) |", "|---|---|---|---|---|---|---|"]
    for r in rows:
        lines.append(f"| {r['s']} | {r['id']} | {r['kind']} {r['what']} | {r['mix_after_db']} | {r['mix_before_db']} | {r['stands_out_db']} | {r.get('fx_over_music_db')} |")
    tells = [r for r in rows if r["what"] in ("tell",) and r.get("fx_over_music_db") is not None]
    big = [r for r in rows if r["what"] in ("intro", "die", "boom", "rage") and r.get("stands_out_db") is not None]
    lines.append("")
    lines.append(f"tells: {len(tells)}, masked by the music (effects < music + 3 dB in the loudest 50 ms of the 0.5 s after): {sum(1 for r in tells if r['fx_over_music_db'] < 3.0)}")
    lines.append(f"intros / rage / deaths / booms: {len(big)}, standing out by >= 3 dB over the 2 s before: {sum(1 for r in big if r['stands_out_db'] >= 3.0)}")
    (out / "moments.md").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print("\n".join(lines[-2:]))
    return rows


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    if "table" in args:
        out = Path(args["table"])
        render_seam.table(out)
        moments(out)
        return 0
    name = args.get("name", "boss")
    out = Path(args.get("out", str(ROOT / "proofs" / "r61" / "s" / "bosses" / name)))
    out.mkdir(parents=True, exist_ok=True)
    for old in ("out.avi", "mix.wav", "music_stem.wav", "music.json", "mix.json", "clip.mp4", "sounds.json"):
        if (out / old).exists():
            (out / old).unlink()
    secs = float(args.get("secs", "150"))
    f2 = [f"--{k}={v}" for k, v in args.items() if k.startswith("f2.")]
    for row in ("r60_music", "r61_sfx"):
        if not any(a.startswith(f"--f2.{row}=") for a in f2):
            f2.append(f"--f2.{row}=on")
    cmd = ["--resolution", "640x360", "--windowed", "--path", str(ROOT), "--write-movie", str(out / "out.avi"), "--fixed-fps", "60",
           "res://tools/r61s/boss_render.tscn", "--", f"--start={args.get('start', 'snow_boss49')}", f"--max={secs + 10}", f"--dmg={args.get('dmg', '10')}", "--nocap",
           f"--secs={secs}", f"--out={out}", "--hear=Master,SFX,Music,MusicWorld", "--flags=ship"] + f2
    r = run_godot(cmd, timeout_s=int(args.get("timeout", "500")))
    (out / "godot.txt").write_text(r.stdout or "", encoding="utf-8", errors="replace")
    errs = [ln for ln in (r.stdout or "").splitlines() if "SCRIPT ERROR" in ln or "Parse Error" in ln]
    avi = out / "out.avi"
    if not avi.exists():
        print(f"FAIL: no movie (exit {r.returncode}, timed out {r.timed_out})")
        return 1
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(avi), "-vn", "-acodec", "pcm_s16le", str(out / "mix.wav")])
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(avi), "-c:v", "libx264", "-crf", "32", "-preset", "veryfast", "-pix_fmt", "yuv420p",
                    "-c:a", "aac", "-b:a", "128k", str(out / "clip.mp4")])
    avi.unlink()
    print(f"rendered {out} (godot exit {r.returncode}); SCRIPT ERRORs: {len(errs)}")
    render_seam.table(out)
    if (out / "sounds.json").exists():
        moments(out)
    if args.get("keep", "0") != "1":
        for big in ("mix.wav", "music_stem.wav", "fx_stem.wav", "music_on.wav"):
            if (out / big).exists():
                (out / big).unlink()
    return 0 if not errs else 2


if __name__ == "__main__":
    raise SystemExit(main())
