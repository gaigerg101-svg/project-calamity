#!/usr/bin/env python3
"""Run 60 lane S (A2): render a walk's MIX to a WAV with Godot's Movie Maker (headless), the game muted everywhere else, and print the mix table.

  python tools/r60s/render_mix.py --start=forest_edge --secs=120 [--hear=Master,SFX] [--dmg=1] [--f2.r60_sfx=on|off] [--out=<abs dir>] [--timeout=300]
  python tools/r60s/render_mix.py --table=<dir>      the table again from a finished render

The render unmutes ONLY the buses in --hear, in its own process (tools/r60s/render_mix.gd); data/config.json is never written.
Writes <out>/out.wav, voices.json (every player start + SoundCues ids), mix.json (the numbers) and prints a markdown table.
Measures: integrated loudness (EBU R128, ffmpeg ebur128), true peak, sample peak, short-term max; voices (most players sounding at once, and of one
stream); events: starts a second per stream (footsteps apart), any stream over 3 a second, SoundCues ids by count, the voice gate's drops.
"""
from __future__ import annotations

import json
import os
import re
import subprocess
import sys
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
os.environ.setdefault("CALAMITY_RUN_DIR", "r60")
os.environ.setdefault("CALAMITY_USER_TAG", "calamity-demo-3-r60s")
os.environ.setdefault("CALAMITY_GODOT_SLOT", "Local\\CalamityGodotR60DSM")
from godot_slot import run_godot  # noqa: E402


def ebur(wav: Path) -> dict:
    r = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-v", "verbose", "-i", str(wav), "-af", "ebur128=peak=true:framelog=verbose", "-f", "null", "-"],
                       capture_output=True, text=True, errors="replace")
    txt = r.stderr
    out: dict = {}
    m = re.search(r"Integrated loudness:\s+I:\s+(-?[\d.]+|-inf) LUFS", txt)
    out["lufs_i"] = float(m.group(1)) if m and m.group(1) != "-inf" else None
    m = re.search(r"True peak:\s+Peak:\s+(-?[\d.]+|-inf) dBFS", txt)
    out["true_peak"] = float(m.group(1)) if m and m.group(1) != "-inf" else None
    st = [float(x) for x in re.findall(r"S:\s*(-?[\d.]+)", txt) if x not in ("-inf",)]
    st = [v for v in st if v > -120]
    out["short_term_max"] = max(st) if st else None
    return out


def sample_stats(wav: Path) -> dict:
    import numpy as np
    from scipy.io import wavfile
    sr, d = wavfile.read(str(wav))
    x = d.astype(np.float64) / 32768.0 if d.dtype == np.int16 else d.astype(np.float64)
    a = np.abs(x).max(axis=1) if x.ndim > 1 else np.abs(x)
    x = x.mean(axis=1) if x.ndim > 1 else x
    pk = float(a.max()) if a.size else 0.0
    clips = int((a >= 0.999).sum())
    n = sr // 10
    rms = [float(np.sqrt(np.mean(x[i:i + n] ** 2))) for i in range(0, x.size - n, n)]
    silent = sum(1 for v in rms if v < 10 ** (-60 / 20))
    return {"sample_peak": round(20 * np.log10(max(pk, 1e-9)), 2), "clipped_samples": clips, "seconds": round(x.size / sr, 2),
            "silent_share": round(silent / max(1, len(rms)), 3)}


def music_split(out: Path, v: dict) -> dict:
    """Music under the effects from one render: the Music bus stem (pre-fader) scaled by the Music + Master bus dB; effects = mix power minus music
    power per 400 ms (the two are uncorrelated), as loudness: LUFS(mix) + 10 log10(effects energy / mix energy); the same for the music."""
    import numpy as np
    from scipy.io import wavfile
    stem, mixf = out / "music_stem.wav", out / "out.wav"
    if not stem.exists() or not mixf.exists():
        return {}
    def mono(p: Path) -> tuple:
        sr, d = wavfile.read(str(p))
        x = d.astype(np.float64) / (32768.0 if d.dtype == np.int16 else 1.0)
        return sr, (x.mean(axis=1) if x.ndim > 1 else x)
    sr, mx = mono(mixf)
    sr2, mu = mono(stem)
    if sr2 != sr:
        from scipy.signal import resample
        mu = resample(mu, int(mu.size * sr / sr2))
    mu = mu * 10 ** (float(v.get("music_gain_db", 0.0)) / 20)
    n = int(sr * 0.4)
    k = min(mx.size, mu.size) // n
    pm = np.array([np.mean(mx[i * n:(i + 1) * n] ** 2) for i in range(k)])
    pu = np.array([np.mean(mu[i * n:(i + 1) * n] ** 2) for i in range(k)])
    pf = np.maximum(pm - pu, 0.0)
    lufs = ebur(mixf).get("lufs_i")
    if lufs is None or pm.sum() <= 0:
        return {}
    fx = lufs + 10 * np.log10(max(pf.sum(), 1e-12) / pm.sum())
    music = lufs + 10 * np.log10(max(pu.sum(), 1e-12) / pm.sum())
    w = min(k, 75)  # the busiest 30 s (by the mix's power): what a player hears in the thick of it
    best = max(range(0, k - w + 1), key=lambda i: pm[i:i + w].sum()) if k >= w else 0
    busy = 10 * np.log10(max(pf[best:best + w].sum(), 1e-12) / max(pu[best:best + w].sum(), 1e-12))
    return {"effects_lufs": round(float(fx), 1), "music_lufs": round(float(music), 1), "music_under_db": round(float(fx - music), 1),
            "busiest_30s_from_s": round(best * 0.4, 1), "music_under_db_busiest_30s": round(float(busy), 1)}


def table(out: Path) -> int:
    v = json.loads((out / "voices.json").read_text(encoding="utf-8"))
    wav = out / "out.wav"
    mix = {**ebur(wav), **sample_stats(wav)} if wav.exists() else {}
    starts = v.get("starts", [])
    per_sec: dict = defaultdict(Counter)
    totals: Counter = Counter()
    bus_of: dict = {}
    heard = set(v.get("hear", []))
    muted_bus = {b["name"] for b in v.get("buses", []) if b.get("mute_in_render")}
    if v.get("ship_flags"):
        print(f"| buses at the end (muted?) | {', '.join(b['name'] + (' MUTED' if b.get('mute_in_render') else ' on') for b in v.get('buses', []))} |")
    starts = [s for s in starts if s["bus"] not in muted_bus]  # only what the render could hear (Blips / Music stay muted)
    for s in starts:
        name = Path(s["stream"]).stem if s["stream"] else "(no stream)"
        per_sec[name][int(s["t"]) // 60] += 1
        totals[name] += 1
        bus_of[name] = s["bus"]
    over3 = {k: max(c.values()) for k, c in per_sec.items() if max(c.values()) > 3}
    over3_nofoot = {k: n for k, n in over3.items() if "foot" not in k and "step" not in k}
    ids = Counter(e["id"] for e in v.get("ids", []))
    by_sec_all: Counter = Counter()
    for s in starts:
        by_sec_all[int(s["t"]) // 60] += 1
    res = {"mix": mix, "starts": len(starts), "streams": len(totals), "live_max": v.get("live_max"),
           "one_stream_live_max": max(v.get("live_by_stream_max", {}).values() or [0]),
           "streams_over_2_live": {Path(k).stem: n for k, n in v.get("live_by_stream_max", {}).items() if n > 2},
           "over_3_per_s": over3, "over_3_per_s_not_steps": over3_nofoot, "busiest_second_starts": max(by_sec_all.values() or [0]),
           "gate_drops": v.get("dropped"), "flags": {k: v.get(k) for k in ("mute_all", "music_off", "r60_sfx", "hear")},
           "top_streams": totals.most_common(15), "top_ids": ids.most_common(15), "buses": v.get("buses")}
    (out / "mix.json").write_text(json.dumps(res, indent=1), encoding="utf-8")
    m = mix
    print(f"| render | {out.name} ({v.get('seconds')} s game time, heard: {','.join(v.get('hear', []))}) |")
    print("|---|---|")
    print(f"| integrated loudness | {m.get('lufs_i')} LUFS |")
    print(f"| true peak / sample peak | {m.get('true_peak')} / {m.get('sample_peak')} dBFS (clipped samples {m.get('clipped_samples')}) |")
    print(f"| short-term max | {m.get('short_term_max')} LUFS |")
    print(f"| silent share (100 ms < -60 dBFS) | {m.get('silent_share')} |")
    print(f"| player starts / streams | {len(starts)} / {len(totals)} |")
    print(f"| most players sounding at once | {v.get('live_max')} |")
    print(f"| most voices of ONE stream at once | {res['one_stream_live_max']} {res['streams_over_2_live'] or ''} |")
    print(f"| busiest second (all starts) | {res['busiest_second_starts']} |")
    print(f"| streams > 3 a second (footsteps apart) | {over3_nofoot or 'none'} |")
    print(f"| footsteps > 3 a second | { {k: n for k, n in over3.items() if k not in over3_nofoot} or 'none'} |")
    print(f"| voice-gate drops (SoundCues) | {v.get('dropped')} |")
    print(f"| top streams | {', '.join(f'{k} {n}' for k, n in totals.most_common(8))} |")
    print(f"| top SoundCues ids | {', '.join(f'{k} {n}' for k, n in ids.most_common(8))} |")
    r60 = v.get("r60_log", [])
    if r60:
        r60c = Counter(e["id"] for e in r60)
        r60s: dict = defaultdict(Counter)
        for e in r60:
            r60s[e["id"]][int(e["tick"]) // 60] += 1
        r60max = {k: max(c.values()) for k, c in r60s.items()}
        drops = Counter(d["why"] for d in v.get("r60_dropped", []))
        print(f"| R60 SFX plays (id: count, most in one second) | {', '.join(f'{k} {n} ({r60max[k]}/s)' for k, n in r60c.most_common())} |")
        print(f"| R60 SFX gate drops | {dict(drops) or 'none'} |")
        res["r60"] = {"plays": dict(r60c), "max_per_s": r60max, "drops": dict(drops)}
        (out / "mix.json").write_text(json.dumps(res, indent=1), encoding="utf-8")
    hits = [h for h in v.get("hits", []) if h.get("kind")]
    if hits:
        lat = []
        for h in hits:
            near = [int(s["t"]) - int(h["t"]) for s in v.get("starts", []) if 0 <= int(s["t"]) - int(h["t"]) <= 6 and ("hit" in Path(s["stream"]).stem or "hurt" in Path(s["stream"]).stem)]
            lat.append(min(near) if near else None)
        got = [x for x in lat if x is not None]
        print(f"| hits on enemies / with a hit sound within 2 ticks | {len(hits)} / {sum(1 for x in got if x <= 2)} (latencies seen: {sorted(set(got))}; none within 6 ticks: {lat.count(None)}) |")
        res["m8"] = {"hits": len(hits), "within_2": sum(1 for x in got if x <= 2), "none": lat.count(None)}
        (out / "mix.json").write_text(json.dumps(res, indent=1), encoding="utf-8")
    split = music_split(out, v)
    if split:
        print(f"| effects / music (estimated) | {split['effects_lufs']} / {split['music_lufs']} LUFS: music {split['music_under_db']} dB under the effects over the clip; "
              f"{split['music_under_db_busiest_30s']} dB in the busiest 30 s (from {split['busiest_30s_from_s']} s) |")
        res["split"] = split
        (out / "mix.json").write_text(json.dumps(res, indent=1), encoding="utf-8")
    if v.get("ship_flags"):
        print(f"| flags in the render | SHIP: mute_all {v.get('mute_all')}, music_off {v.get('music_off')} in memory, the game's own mute rule (no bus forced); rows sfx {v.get('r60_sfx')}, music {v.get('r60_music')}, opening {v.get('r60_opening')}, frame {v.get('r60_frame')} |")
    else:
        print(f"| flags in the render | mute_all {v.get('mute_all')}, music_off {v.get('music_off')}, r60_sfx {v.get('r60_sfx')} (the render unmutes only {v.get('hear')}) |")
    return 0


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    if "table" in args:
        return table(Path(args["table"]))
    start = args.get("start", "forest_edge")
    secs = float(args.get("secs", "120"))
    out = Path(args.get("out", str(ROOT / "proofs" / "r60" / "s" / f"mix_{start}")))
    out.mkdir(parents=True, exist_ok=True)
    for old in ("out.avi", "out.wav", "voices.json", "mix.json"):
        if (out / old).exists():
            (out / old).unlink()
    f2 = [f"--{k}={v}" for k, v in args.items() if k.startswith("f2.")] + (["--flags=ship"] if args.get("flags") == "ship" else []) + (["--keys"] if args.get("keys") == "1" else [])
    head = ["--headless"] if args.get("headless", "1") == "1" else ["--resolution", "640x360", "--windowed"]
    cmd = head + ["--path", str(ROOT), "--write-movie", str(out / "out.avi"), "--fixed-fps", "60",
                  "res://tools/r60s/render_mix.tscn", "--", f"--start={start}", f"--max={secs + 10}", f"--dmg={args.get('dmg', '1')}", "--nocap",
                  f"--secs={secs}", f"--out={out}", f"--hear={args.get('hear', 'Master,SFX')}"] + f2
    r = run_godot(cmd, timeout_s=int(args.get("timeout", "300")))
    (out / "godot.txt").write_text(r.stdout or "", encoding="utf-8", errors="replace")
    errs = [ln for ln in (r.stdout or "").splitlines() if "SCRIPT ERROR" in ln or "Parse Error" in ln]
    avi = out / "out.avi"
    if not avi.exists():
        print(f"FAIL: no movie written (exit {r.returncode}, timed out {r.timed_out}); see {out / 'godot.txt'}")
        return 1
    wav = out / "out.wav"
    x = subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(avi), "-vn", "-acodec", "pcm_s16le", str(wav)], capture_output=True, text=True)
    avi.unlink()
    if x.returncode != 0:
        print("FAIL: ffmpeg", x.stderr[:300])
        return 1
    print(f"rendered {wav} (godot exit {r.returncode}, timed out {r.timed_out}); SCRIPT ERRORs: {len(errs)}")
    for e in errs[:5]:
        print("  ", e[:200])
    if not (out / "voices.json").exists():
        print("FAIL: no voices.json (the render did not reach --secs)")
        return 1
    table(out)
    return 0 if not errs else 2


if __name__ == "__main__":
    raise SystemExit(main())
