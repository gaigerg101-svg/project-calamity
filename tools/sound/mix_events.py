#!/usr/bin/env python3
"""Put the game's REAL sound events onto a silent capture video (Run 05, lane B; lane A can reuse it).

Why: Godot's Movie Maker audio track is saturated (peak 0 dBFS, constant level), so a capture cannot be used to judge
sound. The game logs every sound it plays (frame, file, dB, pitch) into the Bridge log; this tool renders those events
OFFLINE with the real files and muxes the result onto the silent mp4. Nothing is placed by hand.

USAGE (simple English)
  1. Make a normal capture. It gives you a silent video and a log next to it:
         python tools/capture.py --scene res://rooms/combat/combat_lab.tscn --tape tests/tapes/r5/x.json --out proofs/r5/sound/x
     -> proofs/r5/sound/x.mp4 (no sound)   proofs/r5/sound/x_log.json (rows + events)
  2. Mix the sound onto it:
         python tools/sound/mix_events.py --video proofs/r5/sound/x.mp4 --log proofs/r5/sound/x_log.json \\
                --out proofs/r5/sound/x_sound.mp4 --table-html proofs/r5/sound.html
     Use a different --out name than the silent video (the silent file is read, never overwritten).
  3. You get next to --out:  x_sound.mp4 (with sound), x_sound_mix.wav (the sound alone), x_sound_events.json (every event with its
     time) and, with --table-html, a web page with a table: video frame, ms, id, file, dB, pitch.

  Options
    --offset N        video frame of log frame 0. Default: (frames in the video) - (rows in the log), the same rule as tools/filmstrip.py.
    --window A:B      only events whose video frame is in [A, B) are mixed and listed (the timeline is not shifted).
    --sfx-root DIR    where the sound files live (default audio/sfx; a file is found by its bare name, one folder level down).
    --title TEXT      heading for the table page.

What the mix does (it follows the game, MoveRunner.play_sfx)
  * Event row in the log: {"f": tape frame, "kind": "sfx", "tick": physics tick, "stem": bare file name, "db": gain, "pitch": scale, "id": event id}.
    Other kinds are ignored.
  * Time of an event = (f + offset) / 60 s. Gain = db. Pitch changes speed AND pitch (Godot pitch_scale), so pitch 1.05 plays 5 % faster.
  * The game has 8 sound players: a 9th sound cuts the oldest one (5 ms fade). The mix does the same ("stolen" in the summary).
  * If the sum is over 0.98, the WHOLE mix is turned down by one gain (reported in dB); nothing is clipped or compressed.
  * Sounds the game plays outside MoveRunner.play_sfx (music, projectile flight loops) are not in the log, so they are not in the mix.

Functions for tests and other tools: load_log, load_events, place_events, render_mix, mux, probe_video, main.
"""
from __future__ import annotations

import argparse
import html
import json
import math
import shutil
import subprocess
import sys
import tempfile
from fractions import Fraction
from math import gcd
from pathlib import Path
from typing import Any

import numpy as np
import soundfile as sf
from scipy.signal import resample_poly

ROOT = Path(__file__).resolve().parents[2]
SR = 48000
FPS = 60.0
POOL_VOICES = 8  # MoveRunner.SFX_POOL_MAX
STEAL_FADE_S = 0.005
MASTER_CEIL = 0.98
EXTS = (".wav", ".ogg", ".mp3")


# ------------------------------------------------------------------ log and events
def load_log(path: str | Path | dict) -> dict:
    """The Bridge log (dict or json path)."""
    if isinstance(path, dict):
        return path
    return json.loads(Path(path).read_text(encoding="utf-8"))


def load_events(log: str | Path | dict) -> list[dict]:
    """The sound events of a Bridge log: [{f, tick, id, stem, db, pitch}] in log order (kind == "sfx" only)."""
    d = load_log(log)
    out: list[dict] = []
    for e in d.get("events", []):
        if e.get("kind") != "sfx":
            continue
        stem = Path(str(e.get("stem", ""))).stem  # tolerate "name.wav"
        if not stem:
            continue
        out.append({
            "f": int(e.get("f", -1)),
            "tick": e.get("tick"),
            "id": str(e.get("id") or ""),
            "stem": stem,
            "db": float(e.get("db", 0.0)),
            "pitch": float(e.get("pitch", 1.0)) or 1.0,
        })
    return out


def place_events(events: list[dict], offset: int, fps: float = FPS, window: tuple[int, int] | None = None) -> list[dict]:
    """Adds video_frame (= f + offset) and time_ms; drops events before the video or outside the window; sorted by time, n = 1, 2, ..."""
    placed: list[dict] = []
    for e in events:
        vf = int(e["f"]) + int(offset)
        if vf < 0:
            continue
        if window is not None and not (window[0] <= vf < window[1]):
            continue
        p = dict(e)
        p["video_frame"] = vf
        p["time_ms"] = vf / fps * 1000.0
        placed.append(p)
    placed.sort(key=lambda p: (p["time_ms"], p["f"]))
    for i, p in enumerate(placed):
        p["n"] = i + 1
    return placed


# ------------------------------------------------------------------ sounds
def sfx_index(sfx_root: str | Path) -> dict[str, Path]:
    """bare file name -> path. Looks in sfx_root and one folder level down; the first match wins (folders sorted, wav before ogg before mp3)."""
    root = Path(sfx_root)
    idx: dict[str, Path] = {}
    if not root.is_dir():
        return idx
    dirs = [root] + sorted(p for p in root.iterdir() if p.is_dir())
    for d in dirs:
        for ext in EXTS:
            for f in sorted(d.glob("*" + ext)):
                idx.setdefault(f.stem, f)
    return idx


def _to_sr(mono: np.ndarray, sr_in: int, sr_out: int) -> np.ndarray:
    if sr_in == sr_out:
        return mono
    g = gcd(sr_in, sr_out)
    return resample_poly(mono, sr_out // g, sr_in // g)


def read_mono(path: Path, sr: int = SR) -> np.ndarray:
    """A sound file as mono float64 at `sr`. wav/ogg/mp3 through soundfile; anything else (or a read failure) through ffmpeg."""
    try:
        data, sr_in = sf.read(str(path), always_2d=True, dtype="float64")
    except Exception:
        with tempfile.TemporaryDirectory(prefix="mix_dec_") as td:
            tmp = Path(td) / "dec.wav"
            r = subprocess.run(["ffmpeg", "-y", "-hide_banner", "-loglevel", "error", "-i", str(path), "-ac", "1", "-ar", str(sr), str(tmp)],
                               capture_output=True, text=True)
            if r.returncode != 0:
                raise RuntimeError(f"cannot decode {path}: {r.stderr[-300:]}")
            data, sr_in = sf.read(str(tmp), always_2d=True, dtype="float64")
    return _to_sr(data.mean(axis=1), sr_in, sr)


def apply_pitch(buf: np.ndarray, pitch: float) -> np.ndarray:
    """Godot pitch_scale: play `pitch` times faster (and higher). Length becomes len / pitch."""
    if abs(pitch - 1.0) < 1e-6:
        return buf
    frac = Fraction(1.0 / pitch).limit_denominator(1000)
    return resample_poly(buf, frac.numerator, frac.denominator)


def render_mix(events: list[dict], sfx_root: str | Path, length_s: float, sr: int = SR) -> tuple[np.ndarray, dict]:
    """Sums the events (each needs time_ms, stem, db, pitch) into a mono float mix of `length_s` seconds.

    Returns (mix, info). info: events (mixed), stolen (voices cut by the 8-player pool), cut_events (indices into `events` of the cut
    ones), missing (stems with no file), outside (events past the end), peak (before scaling), scale_db (master gain applied, 0 = none), peak_out.
    """
    n_total = int(round(length_s * sr))
    index = sfx_index(sfx_root)
    cache: dict[tuple[str, float], np.ndarray] = {}
    order = sorted(range(len(events)), key=lambda i: (float(events[i]["time_ms"]), i))
    voices: list[dict[str, Any]] = []
    missing: list[str] = []
    cut_events: list[int] = []
    outside = 0
    stolen = 0
    fade = int(round(STEAL_FADE_S * sr))
    for i in order:
        ev = events[i]
        start = int(round(float(ev["time_ms"]) / 1000.0 * sr))
        if start < 0 or start >= n_total:
            outside += 1
            continue
        stem = str(ev["stem"])
        path = index.get(stem)
        if path is None:
            if stem not in missing:
                missing.append(stem)
            continue
        pitch = float(ev.get("pitch", 1.0)) or 1.0
        key = (stem, round(pitch, 6))
        if key not in cache:
            cache[key] = apply_pitch(read_mono(path, sr), pitch)
        buf = cache[key] * (10.0 ** (float(ev.get("db", 0.0)) / 20.0))
        active = [v for v in voices if not v["cut"] and v["start"] + len(v["buf"]) > start]
        if len(active) >= POOL_VOICES:
            old = min(active, key=lambda v: (v["start"], v["order"]))
            rel = start - old["start"]
            keep = min(len(old["buf"]), rel + fade)
            b = old["buf"][:keep].copy()
            m = keep - rel
            if m > 0:
                b[rel:keep] *= np.linspace(1.0, 0.0, m)
            old["buf"] = b
            old["cut"] = True
            cut_events.append(old["idx"])
            stolen += 1
        voices.append({"start": start, "buf": buf, "cut": False, "order": len(voices), "idx": i})
    mix = np.zeros(n_total, dtype=np.float64)
    for v in voices:
        end = min(n_total, v["start"] + len(v["buf"]))
        mix[v["start"]:end] += v["buf"][:end - v["start"]]
    peak = float(np.max(np.abs(mix))) if n_total else 0.0
    scale_db = 0.0
    if peak > MASTER_CEIL:
        scale = MASTER_CEIL / peak
        mix *= scale
        scale_db = 20.0 * math.log10(scale)
    info = {
        "events": len(voices), "stolen": stolen, "cut_events": cut_events, "missing": missing, "outside": outside,
        "peak": peak, "scale_db": scale_db, "peak_out": float(np.max(np.abs(mix))) if n_total else 0.0,
    }
    return mix, info


# ------------------------------------------------------------------ video
def probe_video(path: str | Path) -> tuple[int, float]:
    """(frame count, fps) of the first video stream."""
    def run(extra: list[str], entries: str) -> dict:
        r = subprocess.run(["ffprobe", "-v", "error", "-select_streams", "v:0", *extra, "-show_entries", "stream=" + entries, "-of", "json", str(path)],
                           capture_output=True, text=True)
        if r.returncode != 0:
            raise RuntimeError(f"ffprobe failed on {path}: {r.stderr[-300:]}")
        streams = json.loads(r.stdout).get("streams", [])
        if not streams:
            raise RuntimeError(f"{path} has no video stream")
        return streams[0]

    s = run([], "nb_frames,r_frame_rate")
    num, _, den = str(s.get("r_frame_rate", "60/1")).partition("/")
    fps = float(num) / float(den or 1) if float(den or 1) else FPS
    n = str(s.get("nb_frames", "N/A"))
    if not n.isdigit():
        n = str(run(["-count_frames"], "nb_read_frames").get("nb_read_frames", "0"))
    return int(n), fps


def mux(video: str | Path, wav: str | Path, out: str | Path) -> None:
    """Silent mp4 + wav -> mp4 with AAC sound (the picture is copied, not re-encoded)."""
    Path(out).parent.mkdir(parents=True, exist_ok=True)
    r = subprocess.run(["ffmpeg", "-y", "-hide_banner", "-loglevel", "error", "-i", str(video), "-i", str(wav), "-map", "0:v:0", "-map", "1:a:0",
                        "-c:v", "copy", "-c:a", "aac", "-b:a", "192k", "-shortest", str(out)], capture_output=True, text=True)
    if r.returncode != 0:
        raise RuntimeError(f"ffmpeg mux failed: {r.stderr[-500:]}")


# ------------------------------------------------------------------ table
_CSS = """:root{--bg:#14121a;--panel:#1d1a26;--ink:#e8e4f0;--dim:#9a94ab;--line:#322d40;--hot:#ffb347;--cut:#ff6b6b}
*{box-sizing:border-box}body{margin:0;padding:16px;background:var(--bg);color:var(--ink);font:14px/1.45 system-ui,Segoe UI,sans-serif}
h1{font-size:20px;margin:0 0 4px}p{color:var(--dim);margin:0 0 12px}
.wrap{overflow-x:auto;border:1px solid var(--line);border-radius:6px;background:var(--panel)}
table{border-collapse:collapse;width:100%;min-width:560px}th,td{padding:5px 9px;text-align:left;border-bottom:1px solid var(--line);white-space:nowrap}
th{color:var(--dim);font-weight:600;position:sticky;top:0;background:var(--panel)}td.n{text-align:right;font-variant-numeric:tabular-nums}
tr.cut td{color:var(--cut)}code{color:var(--hot)}"""


def write_table(path: str | Path, rows: list[dict], title: str, note: str) -> None:
    body: list[str] = []
    for r in rows:
        cls = ' class="cut"' if r.get("cut") else ""
        body.append(
            f"<tr{cls}><td class=n>{r['n']}</td><td class=n>{r['video_frame']}</td><td class=n>{r['time_ms']:.0f}</td><td>{html.escape(r['id'] or '-')}</td>"
            f"<td><code>{html.escape(r['stem'])}</code></td><td class=n>{r['db']:+.1f}</td><td class=n>{r['pitch']:.3f}</td></tr>")
    page = (
        "<!doctype html>\n<html lang=\"en\"><head><meta charset=\"utf-8\"><meta name=\"viewport\" content=\"width=device-width,initial-scale=1\">"
        f"<title>{html.escape(title)}</title><style>{_CSS}</style></head><body>\n<h1>{html.escape(title)}</h1><p>{html.escape(note)}</p>\n"
        "<div class=\"wrap\"><table><thead><tr><th>#</th><th>video frame</th><th>ms</th><th>event</th><th>file</th><th>dB</th><th>pitch</th></tr></thead><tbody>\n"
        + "\n".join(body) + "\n</tbody></table></div>\n</body></html>\n")
    Path(path).parent.mkdir(parents=True, exist_ok=True)
    Path(path).write_text(page, encoding="utf-8")


# ------------------------------------------------------------------ cli
def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description="Render the logged sound events of a capture onto its silent video (see the top of this file).")
    ap.add_argument("--video", required=True, help="silent mp4 from tools/capture.py")
    ap.add_argument("--log", required=True, help="the capture's _log.json (rows + events)")
    ap.add_argument("--out", required=True, help="mp4 to write (with sound); use a name different from --video")
    ap.add_argument("--table-html", default="", help="write a table of the events to this html page")
    ap.add_argument("--title", default="Sound events", help="heading of the table page")
    ap.add_argument("--offset", type=int, default=None, help="video frame of log frame 0 (default: video frames - log rows)")
    ap.add_argument("--window", default="", help="A:B, only events with a video frame in [A, B)")
    ap.add_argument("--sfx-root", default=str(ROOT / "audio" / "sfx"))
    a = ap.parse_args(argv)

    video, out = Path(a.video), Path(a.out)
    if video.resolve() == out.resolve():
        print("--out must differ from --video", file=sys.stderr)
        return 2
    log = load_log(a.log)
    n_frames, fps = probe_video(video)
    rows = len(log.get("rows", []))
    offset = a.offset if a.offset is not None else max(0, n_frames - rows)
    window: tuple[int, int] | None = None
    if a.window:
        lo, _, hi = a.window.partition(":")
        window = (int(lo or 0), int(hi) if hi else 10**9)
    length_s = n_frames / fps
    events = place_events(load_events(log), offset, fps, window)
    mix, info = render_mix(events, a.sfx_root, length_s)
    for i in info["cut_events"]:
        events[i]["cut"] = True

    out.parent.mkdir(parents=True, exist_ok=True)
    wav = out.with_name(out.stem + "_mix.wav")
    sf.write(str(wav), mix.astype(np.float32), SR, subtype="PCM_16")
    mux(video, wav, out)
    ev_rows = [{k: e.get(k) for k in ("n", "time_ms", "video_frame", "tick", "id", "stem", "db", "pitch")} | {"cut": bool(e.get("cut", False))} for e in events]
    for r in ev_rows:
        r["time_ms"] = round(float(r["time_ms"]), 3)
    out.with_name(out.stem + "_events.json").write_text(json.dumps(ev_rows, indent=1), encoding="utf-8")
    if a.table_html:
        note = (f"{len(events)} events from the game's own log, {n_frames} video frames at {fps:g} fps, log frame 0 = video frame {offset}. "
                f"Mix peak {20 * math.log10(max(info['peak'], 1e-9)):.1f} dBFS before the master gain ({info['scale_db']:+.1f} dB). "
                f"Red rows were cut by the 8-player pool.")
        write_table(a.table_html, events, a.title, note)

    print(f"events {info['events']} of {len(events)}  stolen {info['stolen']}  missing {info['missing'] or 'none'}  outside {info['outside']}")
    print(f"mix peak {info['peak']:.3f} ({20 * math.log10(max(info['peak'], 1e-9)):.1f} dBFS), master gain {info['scale_db']:+.2f} dB, out peak {info['peak_out']:.3f}")
    print(f"video {n_frames} frames = {length_s:.2f} s at {fps:g} fps, offset {offset}, rows {rows}")
    print(f"wrote {out}  {wav.name}  {out.stem}_events.json" + (f"  {a.table_html}" if a.table_html else ""))
    return 0


if __name__ == "__main__":
    sys.exit(main())
