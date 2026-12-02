#!/usr/bin/env python3
"""Run 60 lane M (the music), M1 + M2's loop windows. Offline only: no Godot.

  python tools/r60m/prep.py loud      # each audio/mus/ost/*.mp3 -> audio/mus/ost/norm/<name>.ogg (Vorbis),
                                      # ffmpeg loudnorm TWO-PASS to -16 LUFS integrated, true peak -1.5 dBFS (linear gain
                                      # when the track allows it), then the output is measured again (ebur128, true peak).
                                      # The MP3 originals are never touched.
  python tools/r60m/prep.py loops     # each norm/*.ogg: the loop window (intro skipped on repeat, cut before the outro's
                                      # fade), snapped to the beat grid so loop length = whole bars, and the 10-loop seam
                                      # simulation with the game's exact equal-power crossfade law (RMS dip at the seam).
  python tools/r60m/prep.py all       # both
  python tools/r60m/prep.py table     # print the measured table (from data/music/ost_measure.json)

Writes data/music/ost_measure.json (the measured numbers) and fills "loop_start" / "loop_end" / "xfade" per track in
data/music/ost.json (only those keys; the map and gains in ost.json are written by hand).
"""
from __future__ import annotations

import json
import re
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "audio" / "mus" / "ost"
OUT = SRC / "norm"
MEASURE = ROOT / "data" / "music" / "ost_measure.json"
OST_JSON = ROOT / "data" / "music" / "ost.json"
TARGET_I = -16.0
TARGET_TP = -1.5
TARGET_LRA = 11.0
RATE = 48000
XFADE_S = 2.5


def _ff(args: list[str]) -> str:
    r = subprocess.run(["ffmpeg", "-hide_banner", "-nostats"] + args, capture_output=True, text=True,
                       encoding="utf-8", errors="replace", timeout=600)
    if r.returncode != 0:
        raise RuntimeError(f"ffmpeg failed {args[:4]}: {r.stderr[-800:]}")
    return r.stderr


def _loudnorm_json(text: str) -> dict:
    m = re.findall(r"\{[^{}]*\"input_i\"[^{}]*\}", text, re.S)
    if not m:
        raise RuntimeError("no loudnorm json in ffmpeg output")
    return json.loads(m[-1])


def measure(path: Path) -> dict:
    """Integrated loudness (LUFS), loudness range, true peak (dBFS) by ffmpeg's ebur128."""
    t = _ff(["-i", str(path), "-af", "ebur128=peak=true", "-f", "null", "-"])
    summ = t[t.rfind("Summary:"):]
    i = float(re.search(r"I:\s*(-?[\d.]+) LUFS", summ).group(1))
    lra = float(re.search(r"LRA:\s*(-?[\d.]+) LU", summ).group(1))
    tp = float(re.search(r"Peak:\s*(-?[\d.]+|-inf) dBFS", summ).group(1))
    return {"lufs": i, "lra": lra, "tp": tp}


def loud_one(mp3: Path) -> dict:
    OUT.mkdir(parents=True, exist_ok=True)
    name = mp3.stem
    before = measure(mp3)
    p1 = _loudnorm_json(_ff(["-i", str(mp3), "-af",
                             f"loudnorm=I={TARGET_I}:TP={TARGET_TP}:LRA={TARGET_LRA}:print_format=json", "-f", "null", "-"]))
    filt = (f"loudnorm=I={TARGET_I}:TP={TARGET_TP}:LRA={TARGET_LRA}:measured_I={p1['input_i']}:"
            f"measured_TP={p1['input_tp']}:measured_LRA={p1['input_lra']}:measured_thresh={p1['input_thresh']}:"
            f"offset={p1['target_offset']}:linear=true:print_format=json")
    ogg = OUT / f"{name}.ogg"
    p2 = _loudnorm_json(_ff(["-y", "-i", str(mp3), "-af", filt, "-ar", str(RATE), "-c:a", "libvorbis", "-q:a", "6",
                             "-map_metadata", "-1", str(ogg)]))
    after = measure(ogg)
    return {"name": name, "src": f"res://audio/mus/ost/{mp3.name}", "ogg": f"res://audio/mus/ost/norm/{ogg.name}",
            "before": before, "after": after, "normalization": p2.get("normalization_type", "?"),
            "duration_s": round(float(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of",
                                                       "csv=p=0", str(ogg)], capture_output=True, text=True).stdout.strip()), 3),
            "bytes": ogg.stat().st_size}


def _decode_mono(path: Path, rate: int = 22050):
    import numpy as np
    r = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-ac", "1", "-ar", str(rate), "-f", "f32le", "-"],
                       capture_output=True, timeout=300)
    return np.frombuffer(r.stdout, dtype=np.float32).copy(), rate


def _decode_stereo(path: Path, rate: int = 22050):
    import numpy as np
    r = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-ac", "2", "-ar", str(rate), "-f", "f32le", "-"],
                       capture_output=True, timeout=300)
    return np.frombuffer(r.stdout, dtype=np.float32).copy().reshape(-1, 2), rate


def _rms_db(x, rate: int, win_s: float):
    import numpy as np
    n = max(1, int(rate * win_s))
    k = len(x) // n
    seg = x[: k * n].reshape(k, n) if x.ndim == 1 else x[: k * n].reshape(k, n, x.shape[1])
    ms = (seg.astype(np.float64) ** 2).mean(axis=tuple(range(1, seg.ndim)))
    return 10.0 * np.log10(ms + 1e-12)


def loop_one(ogg: Path, one_shot: bool) -> dict:
    """The loop window. Intro = the first stretch quieter than the body (median - 4 dB on a 1 s RMS); outro = from the
    last second at body level on (the fade). Both snapped to the beat grid, and the length rounded DOWN to whole bars
    (4 beats), so the crossfade back lands on the same place in the bar."""
    import numpy as np
    import librosa
    y, sr = _decode_mono(ogg)
    dur = len(y) / sr
    db = _rms_db(y, sr, 0.1)
    sm = np.convolve(db, np.ones(10) / 10.0, mode="same")  # 1 s smoothing
    body = float(np.median(sm[sm > -60.0]))
    thr_in = body - 4.0
    thr_out = body - 6.0
    above_in = np.where(sm >= thr_in)[0]
    above_out = np.where(sm >= thr_out)[0]
    intro_end = float(above_in[0]) * 0.1 if len(above_in) else 0.0
    body_end = float(above_out[-1] + 1) * 0.1 if len(above_out) else dur
    tempo, beats = librosa.beat.beat_track(y=y, sr=sr, units="time")
    tempo = float(np.atleast_1d(tempo)[0])
    beats = np.asarray(beats, dtype=float)
    res = {"duration_s": round(dur, 3), "body_db": round(body, 2), "intro_end_raw": round(intro_end, 2),
           "outro_start_raw": round(body_end, 2), "tempo": round(tempo, 2), "beats": int(len(beats))}
    if one_shot:
        res.update({"loop_start": 0.0, "loop_end": round(dur, 3), "loop": False})
        return res
    ls, le, mode, est = _search_window(y, sr, beats, intro_end, body_end, dur, body)
    res.update({"loop_start": round(ls, 3), "loop_end": round(le, 3), "loop": True, "seam_mode": mode, "seam_est_db": round(est, 2)})
    # the 10-loop seam simulation: the game's law (old voice out with cos, new voice in with sin over XFADE_S, the new
    # voice starting at loop_start when the old one reaches loop_end - XFADE_S)
    st, sr2 = _decode_stereo(ogg)
    le = min(le, len(st) / sr2)
    a = int((le - XFADE_S) * sr2)
    b = int(le * sr2)
    s0 = int(ls * sr2)
    n = b - a
    t = np.linspace(0.0, 1.0, n, endpoint=False)
    g_out = np.cos(t * np.pi / 2.0)[:, None]
    g_in = np.sin(t * np.pi / 2.0)[:, None]
    seam = st[a:b] * g_out + st[s0:s0 + n] * g_in
    body_seg = st[s0 + n:a]
    # 10 loops: the body is identical each loop; the seam is the only new audio, so 10 seams = 10 x this window
    w = 0.4
    seam_db = _rms_db(seam, sr2, w)
    ref_db = float(np.median(_rms_db(body_seg, sr2, w))) if len(body_seg) > sr2 else body
    pre_db = _rms_db(st[a - int(2 * sr2):a], sr2, w)
    post_db = _rms_db(st[s0 + n:s0 + n + int(2 * sr2)], sr2, w)
    res["seam_min_db_vs_body"] = round(float(seam_db.min()) - ref_db, 2)
    res["seam_max_db_vs_body"] = round(float(seam_db.max()) - ref_db, 2)
    res["seam_min_db_vs_neighbours"] = round(float(seam_db.min()) - float(np.median(np.concatenate([pre_db, post_db]))), 2)
    res["seam_peak"] = round(float(np.abs(seam).max()), 4)
    res["loops_simulated"] = 10
    return res


def _search_window(y, sr, beats, intro_end: float, body_end: float, dur: float, body: float):
    """The best bar-aligned window. Candidates: loop start on any of the first 16 beats from the intro's end, loop end on any beat in the
    last 50 s of the body with (end - start) whole bars (4 beats). Score = the seam's lowest 0.4 s power vs the body (an equal-power
    crossfade of uncorrelated parts: cos^2 P_old + sin^2 P_new, from the 0.1 s RMS envelope) + 4 x the chroma likeness of what WOULD
    have played after the end and what plays (the same music = no seam heard). A window whose seam dips > 6 dB is refused; if none passes,
    "outro": the whole file plays to its end once and crossfades back to the loop start (the lead, 00:59)."""
    import numpy as np
    import librosa
    hop = 0.1
    n = int(sr * hop)
    k = len(y) // n
    p = (y[: k * n].reshape(k, n).astype(np.float64) ** 2).mean(axis=1) + 1e-12
    chroma = librosa.feature.chroma_stft(y=y, sr=sr, hop_length=2048)
    ch_t = 2048.0 / sr
    xf = int(round(XFADE_S / hop))
    th = (np.arange(xf) + 0.5) / xf * (np.pi / 2.0)
    c2, s2 = np.cos(th) ** 2, np.sin(th) ** 2
    w = 4  # 0.4 s windows
    body_p = 10.0 ** (body / 10.0)

    def seam_db(ls: float, le: float) -> float:
        a = int(round((le - XFADE_S) / hop))
        b0 = int(round(ls / hop))
        if a < 0 or b0 + xf > k or a + xf > k:
            return -99.0
        mix = c2 * p[a:a + xf] + s2 * p[b0:b0 + xf]
        m = len(mix) // w
        win = mix[: m * w].reshape(m, w).mean(axis=1)
        return float(10.0 * np.log10(win.min() / body_p))

    def like(ls: float, le: float) -> float:
        i0, j0 = int(le / ch_t), int(ls / ch_t)
        L = int(XFADE_S / ch_t)
        if i0 + L > chroma.shape[1] or j0 + L > chroma.shape[1]:
            return 0.0
        u = chroma[:, i0:i0 + L].mean(axis=1)
        v = chroma[:, j0:j0 + L].mean(axis=1)
        return float(np.dot(u, v) / (np.linalg.norm(u) * np.linalg.norm(v) + 1e-9))

    best = None
    if len(beats) >= 16:
        starts = [i for i, b in enumerate(beats) if b >= max(0.5, intro_end - 0.05)][:16]
        for i_ls in starts:
            ls = float(beats[i_ls])
            for i_le in range(len(beats) - 1, i_ls, -1):
                le = float(beats[i_le])
                if le > body_end:
                    continue
                if le < body_end - 50.0 or le < ls + 30.0:
                    break
                if (i_le - i_ls) % 4 != 0:
                    continue
                sd = seam_db(ls, le)
                if sd < -6.0:
                    continue
                sc = sd + 4.0 * like(ls, le) + 0.06 * (le - ls)  # a longer loop is worth 0.6 dB of seam per 10 s (fewer repeats)
                if best is None or sc > best[0]:
                    best = (sc, ls, le, sd)
    if best is not None:
        return best[1], best[2], "bars", best[3]
    ls = float(beats[0]) if len(beats) else 0.0
    return ls, dur, "outro", seam_db(ls, dur)


ONE_SHOT = {"ost_10_awakening", "ost_13_game_over", "ost_32_victory", "ost_14_credits"}


def cmd_loud() -> list[dict]:
    mp3s = sorted(SRC.glob("*.mp3"))
    with ThreadPoolExecutor(max_workers=4) as ex:
        rows = list(ex.map(loud_one, mp3s))
    return rows


def main() -> int:
    what = sys.argv[1] if len(sys.argv) > 1 else "all"
    data = json.loads(MEASURE.read_text(encoding="utf-8")) if MEASURE.exists() else {"tracks": {}}
    tracks = data.setdefault("tracks", {})
    if what in ("loud", "all"):
        for r in cmd_loud():
            tracks.setdefault(r["name"], {}).update(r)
            print(f"{r['name']:28s} before {r['before']['lufs']:6.1f} LUFS {r['before']['tp']:5.1f} TP  ->  "
                  f"{r['after']['lufs']:6.1f} LUFS {r['after']['tp']:5.1f} TP  ({r['normalization']})", flush=True)
    if what in ("loops", "all"):
        names = sorted(tracks.keys())
        with ThreadPoolExecutor(max_workers=4) as ex:
            res = list(ex.map(lambda nm: (nm, loop_one(OUT / f"{nm}.ogg", nm in ONE_SHOT)), names))
        for nm, r in res:
            tracks[nm]["loop_window"] = r
            print(f"{nm:28s} {r['duration_s']:7.1f}s tempo {r['tempo']:6.1f} loop {r['loop_start']:6.2f}-{r['loop_end']:7.2f}"
                  f" {r.get('seam_mode', '-'):5s} seam min {r.get('seam_min_db_vs_body', 0):+5.1f} dB (vs neighbours "
                  f"{r.get('seam_min_db_vs_neighbours', 0):+5.1f}) max {r.get('seam_max_db_vs_body', 0):+5.1f}", flush=True)
        if OST_JSON.exists():
            ost = json.loads(OST_JSON.read_text(encoding="utf-8"))
            for nm, r in res:
                t = ost.get("tracks", {}).get(nm)
                if t is not None:
                    t["loop_start"] = r["loop_start"]
                    t["loop_end"] = r["loop_end"]
                    t["loop"] = r["loop"]
            OST_JSON.write_text(json.dumps(ost, indent=1) + "\n", encoding="utf-8")
    data["target"] = {"lufs": TARGET_I, "tp": TARGET_TP, "lra": TARGET_LRA, "rate": RATE, "xfade_s": XFADE_S}
    MEASURE.parent.mkdir(parents=True, exist_ok=True)
    MEASURE.write_text(json.dumps(data, indent=1) + "\n", encoding="utf-8")
    if what == "table" or what == "all" or what == "loud":
        print("\n| track | before LUFS / TP | after LUFS / TP | dur s |")
        for nm in sorted(tracks):
            t = tracks[nm]
            if "after" in t:
                print(f"| {nm} | {t['before']['lufs']:.1f} / {t['before']['tp']:.1f} | {t['after']['lufs']:.1f} / "
                      f"{t['after']['tp']:.1f} | {t['duration_s']:.0f} |")
    return 0


if __name__ == "__main__":
    sys.exit(main())
