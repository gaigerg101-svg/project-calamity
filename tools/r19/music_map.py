"""Run 19 lane C: the music map of GG's songs.

python tools/r19/music_map.py [--song audio/mus/mus_finale_lullaby.mp3] [--out data/music/finale_map.json]
                              [--png proofs/r19/music/finale_map.png] [--sections-seed data/music/finale_sections.json]

Finds the tempo and the beat grid (one constant grid fitted to librosa's beats: Suno songs keep a steady tempo), the bars
(4/4, the downbeat phase picked by low-end onset strength), the onsets, the RMS loudness per beat and per second, and a
novelty curve (Foote checkerboard on a beat-synchronous chroma + MFCC self-similarity). The brief's first-pass sections are
snapped to bar lines, each to the strongest novelty peak within +-2 bars when one is there. Every section gets a loop-seam
score: how much the loudness and the tone jump from its last bar back to its first (lower is better).

The JSON is what the conductor (game/autoload/music.gd) reads. GG's `finale_sections.json` wins over the analysis in game.
"""
from __future__ import annotations

import argparse
import json
import os
import sys

import numpy as np

SR = 22050
HOP = 512

# The brief's first-pass table (V3_RUN_19 section 2): name, start s, use. The analysis snaps these to bars.
FIRST_PASS: list[tuple[str, float, str]] = [
    ("intro", 0.0, "the entrance cutscene opens: the doors, the rain"),
    ("rise", 7.0, "the first big hit (~0:12) = Desire's reveal and its name card"),
    ("a", 12.0, "the rest of the entrance, then the Hall (phase 1); loops on bars"),
    ("lift", 80.0, "the bridge into phase 1's lower-health stage"),
    ("b", 87.0, "the Hall below ~50% (Rose Dance, Last Snatch); loops on bars"),
    ("breakdown", 143.0, "the transformation: the window shatters on the drop into quiet"),
    ("rebuild", 155.0, "the monster crashes out; the Cloister begins"),
    ("climax", 176.0, "the Cloister (phase 2), and the Fall until song 2; loops on bars"),
    ("final_hit", 222.0, "the edge finisher (and the ride until song 2)"),
    ("outro", 225.0, "the drop into the Fall; the spare ending"),
]
LOOPING = {"a", "b", "climax"}

# Run 19 (GG's MUSIC_PLAN.md): "The Golden Invitation", Desire's theme, scores the whole final fight, played out of order.
FIRST_PASS_DESIRE: list[tuple[str, float, str]] = [
    ("entrance", 0.0, "the entrance cutscene: the quiet intro from the start"),
    ("reveal", 13.0, "the first big hit (motif ~0:14) = Desire's reveal and its name card"),
    ("p1_early", 17.0, "phase 1 early (the golden opening); loops on bars"),
    ("p1_late", 49.0, "phase 1 later stages (rising, richer, motif ~1:05); loops on bars"),
    ("transform", 104.0, "the transformation: a duck to near-silence on the window break, the slam back on the next section"),
    ("p2", 111.0, "phase 2, the academy breaks (the heaviest); loops on bars"),
    ("p3", 144.0, "phase 3, the Fall: the climax (peak ~2:40-2:50, motif ~2:46); loops on bars"),
    ("p3_tail", 190.0, "the climax's tail (not used by the fight)"),
    ("edge", 197.0, "the edge, the drag, the drop, the rain: the quiet section (jumped to out of order)"),
    ("ride", 212.0, "the ride down: a build, played through"),
    ("choice", 223.0, "the choice: near-silence, held (loops) until the player chooses"),
    ("impact", 230.0, "the final blow: one massive impact; the blade lands on its first beat"),
    ("fade", 231.0, "the fade after the impact (the kill)"),
]
LOOPING_DESIRE = {"p1_early", "p1_late", "p2", "p3", "choice"}


def analyse(path: str, table: list | None = None, looping: set | None = None) -> dict:
    table = table or FIRST_PASS
    looping = looping if looping is not None else LOOPING
    import librosa

    y, sr = librosa.load(path, sr=SR, mono=True)
    dur = float(len(y)) / sr
    onset_env = librosa.onset.onset_strength(y=y, sr=sr, hop_length=HOP)
    # tempo: compare 144 against 72 (the brief asks); the tempogram's autocorrelation at both lags
    tempo_free, beats_free = librosa.beat.beat_track(onset_envelope=onset_env, sr=sr, hop_length=HOP, units="time")
    tempo_free = float(np.atleast_1d(tempo_free)[0])
    ac = librosa.autocorrelate(onset_env, max_size=4 * sr // HOP)
    fps = sr / HOP

    def ac_at(bpm: float) -> float:
        lag = int(round(60.0 / bpm * fps))
        return float(ac[lag]) / float(ac[0]) if 0 < lag < len(ac) else 0.0

    cands = {}
    for bpm in (tempo_free, tempo_free * 2.0, tempo_free / 2.0, 144.0, 72.0):
        if 50.0 <= bpm <= 200.0:
            cands[round(bpm, 2)] = ac_at(bpm)
    # the beat grid: librosa's tracked beats (tight, seeded at 144) on a finer hop, then smoothed by a local linear fit over
    # +-4 beats. A Suno song's tempo is steady locally (beat-to-beat jitter ~10 ms) but its phase wanders by up to ~100 ms
    # between sections, so one constant grid for the whole song would be a beat off in places: the conductor uses this list.
    HOP2 = 128
    oe2 = librosa.onset.onset_strength(y=y, sr=sr, hop_length=HOP2)
    _, bt = librosa.beat.beat_track(onset_envelope=oe2, sr=sr, hop_length=HOP2, units="time", start_bpm=144.0, tightness=400)
    bt = np.asarray(bt, dtype=float)
    # fill a skipped beat (gap > 1.5 periods) by even subdivision
    med = float(np.median(np.diff(bt)))
    filled = [bt[0]]
    for b in bt[1:]:
        a = filled[-1]
        k = max(1, int(round((b - a) / med)))
        for j in range(1, k):
            filled.append(a + (b - a) * j / k)
        filled.append(b)
    bt = np.asarray(filled)
    sm = bt.copy()
    W = 4
    for i in range(len(bt)):
        a0, a1 = max(0, i - W), min(len(bt), i + W + 1)
        ii = np.arange(a0, a1)
        cf = np.polyfit(ii, bt[a0:a1], 1)
        sm[i] = cf[0] * i + cf[1]
    resid = (bt - sm) * 1000.0
    period = float(np.median(np.diff(sm)))
    # extend the grid back to the song start and on to its end at the local period
    pre = []
    t = sm[0] - period
    while t > 0.0:
        pre.insert(0, t)
        t -= period
    post = []
    t = sm[-1] + float(np.median(np.diff(sm[-16:])))
    while t < dur:
        post.append(t)
        t += float(np.median(np.diff(sm[-16:])))
    beats = np.concatenate([np.asarray(pre), sm, np.asarray(post)])
    phase = float(beats[0])
    # drift of the tracked grid against one constant tempo (why a constant grid is not used)
    idx = np.arange(len(sm))
    cf = np.polyfit(idx, sm, 1)
    drift = (sm - (cf[0] * idx + cf[1])) * 1000.0
    # bars: 4/4; the downbeat phase is the beat offset (0..3) with the most low-end onset strength
    S = np.abs(librosa.stft(y, hop_length=HOP, n_fft=2048))
    freqs = librosa.fft_frequencies(sr=sr, n_fft=2048)
    low = librosa.onset.onset_strength(S=librosa.amplitude_to_db(S[freqs < 200.0]), sr=sr, hop_length=HOP)
    rms_frames = librosa.feature.rms(S=S)[0]
    bfr = np.clip(np.round(beats * fps).astype(int), 0, len(low) - 1)
    offs_score = []
    for o in range(4):
        sel = bfr[o::4]
        offs_score.append(float(low[sel].mean() + 0.5 * onset_env[sel].mean()))
    down_off = int(np.argmax(offs_score))
    # a 3/4 check: does a period of 3 beats explain the accents better than 4?
    acc = onset_env[bfr] + low[bfr]
    def meter_strength(n: int) -> float:
        return max(float(acc[o::n].mean()) for o in range(n)) / float(acc.mean())
    meter = {"4": meter_strength(4), "3": meter_strength(3)}
    bars = beats[down_off::4]
    # onsets
    onsets = librosa.onset.onset_detect(onset_envelope=onset_env, sr=sr, hop_length=HOP, units="time", backtrack=False)
    # loudness per beat and per second (dBFS of RMS)
    rms_t = librosa.times_like(rms_frames, sr=sr, hop_length=HOP)
    def rms_window(a: float, b: float) -> float:
        m = (rms_t >= a) & (rms_t < b)
        v = float(np.sqrt(np.mean(rms_frames[m] ** 2))) if m.any() else 0.0
        return 20.0 * np.log10(max(v, 1e-6))
    beat_db = [rms_window(beats[i], beats[i + 1] if i + 1 < len(beats) else dur) for i in range(len(beats))]
    sec_db = [rms_window(float(s), float(s + 1)) for s in range(int(np.ceil(dur)))]
    # novelty: beat-synchronous chroma + MFCC, Foote kernel over the self-similarity
    chroma = librosa.feature.chroma_cqt(y=y, sr=sr, hop_length=HOP)
    mfcc = librosa.feature.mfcc(y=y, sr=sr, hop_length=HOP, n_mfcc=13)
    feat = np.vstack([librosa.util.normalize(chroma, axis=0), librosa.util.normalize(mfcc[1:], axis=1) * 0.5,
                      (librosa.util.normalize(rms_frames[np.newaxis, :len(chroma[0])], axis=1) * 2.0)])
    sync = librosa.util.sync(feat, bfr.tolist() + [feat.shape[1] - 1], aggregate=np.mean)
    sync = sync[:, : len(beats)]
    X = librosa.util.normalize(sync, axis=0)
    SSM = X.T @ X
    L = 16  # half kernel in beats (4 bars)
    g = np.outer(np.hanning(2 * L), np.hanning(2 * L))
    sign = np.ones((2 * L, 2 * L))
    sign[:L, L:] = -1
    sign[L:, :L] = -1
    K = g * sign
    n = SSM.shape[0]
    pad = np.pad(SSM, L, mode="edge")
    nov = np.array([float((pad[i:i + 2 * L, i:i + 2 * L] * K).sum()) for i in range(n)])
    nov = np.maximum(nov, 0.0)
    nov = nov / (nov.max() + 1e-9)
    # peaks of novelty (candidate boundaries), at beat resolution
    peaks = [i for i in range(2, n - 2) if nov[i] >= nov[i - 1] and nov[i] >= nov[i + 1] and nov[i] > 0.2]
    # snap the first-pass sections to bars: the nearest strong novelty peak within +-2 bars, else the nearest bar
    bar_list = bars.tolist()
    sections = []
    for name, t, use in table:
        if t <= 0.0:
            start = 0.0
            how = "song start"
        else:
            near_peaks = [p for p in peaks if abs(beats[p] - t) <= 8 * period]
            cand_bars = [b for b in bar_list if abs(b - t) <= 8 * period]
            start = None
            how = ""
            if near_peaks and cand_bars:
                p = max(near_peaks, key=lambda q: nov[q])
                start = min(cand_bars, key=lambda b: abs(b - beats[p]))
                how = "novelty peak %.2f at %.2fs, snapped to bar" % (nov[p], beats[p])
            if start is None:
                start = min(bar_list, key=lambda b: abs(b - t))
                how = "nearest bar to the first pass"
        sections.append({"name": name, "start_s": round(float(start), 4), "use": use, "how": how})
    # monotonic + end times
    for i, s in enumerate(sections):
        if i > 0 and s["start_s"] <= sections[i - 1]["start_s"]:
            later = [b for b in bar_list if b > sections[i - 1]["start_s"] + 1e-3]
            s["start_s"] = round(float(later[0]), 4)
            s["how"] += " (pushed past the previous section)"
    for i, s in enumerate(sections):
        s["end_s"] = round(float(sections[i + 1]["start_s"]), 4) if i + 1 < len(sections) else round(dur, 4)
        s["bars"] = round((s["end_s"] - s["start_s"]) / (4 * period), 2)
        s["loop"] = s["name"] in looping
        s["energy_db"] = round(rms_window(s["start_s"], s["end_s"]), 2)
        s["start_bar"] = int(np.argmin(np.abs(bars - s["start_s"]))) if s["start_s"] > 0 else -1
    # the loop seam of each looping section: compare the last bar with the first (loudness + chroma)
    chroma_t = librosa.times_like(chroma, sr=sr, hop_length=HOP)
    def window_feat(a: float, b: float) -> tuple[float, np.ndarray]:
        m = (chroma_t >= a) & (chroma_t < b)
        c = chroma[:, m].mean(axis=1) if m.any() else np.zeros(12)
        return rms_window(a, b), c / (np.linalg.norm(c) + 1e-9)
    for s in sections:
        if not s["loop"]:
            continue
        # try every bar line in the section's first 8 bars as the loop start and in its last 4 bars as the loop end
        in_bars = [b for b in bar_list if s["start_s"] - 1e-3 <= b <= s["end_s"] + 1e-3]
        starts = in_bars[:9]
        ends = [b for b in in_bars[-5:]] + ([s["end_s"]] if s["end_s"] not in in_bars else [])
        best_seam = None
        for ls in starts:
            for le in ends:
                if le - ls < 8 * 4 * period:
                    continue
                db_end, c_end = window_feat(le - 0.6, le)
                db_start, c_start = window_feat(ls, ls + 0.6)
                jump = abs(db_end - db_start)
                tone = 1.0 - float(np.dot(c_end, c_start))
                score = jump / 6.0 + tone + 0.01 * (ls - s["start_s"])
                cand = {"loop_start_s": round(float(ls), 4), "loop_end_s": round(float(le), 4), "db_jump": round(float(jump), 2),
                        "tone_dist": round(float(tone), 3), "score": round(float(score), 3)}
                if best_seam is None or cand["score"] < best_seam["score"]:
                    best_seam = cand
        s["loop_start_s"] = best_seam["loop_start_s"] if best_seam else s["start_s"]
        s["loop_end_s"] = best_seam["loop_end_s"] if best_seam else s["end_s"]
        s["seam"] = best_seam
    energy_curve = [{"t": i, "db": round(v, 2)} for i, v in enumerate(sec_db)]
    return {
        "song": os.path.basename(path),
        "duration_s": round(dur, 4),
        "tempo_bpm": round(60.0 / period, 3),
        "grid": "tracked beats, smoothed (+-4 beats linear fit); not one constant grid",
        "beat_period_s": round(period, 6),
        "first_beat_s": round(float(phase), 6),
        "beats_per_bar": 4,
        "downbeat_offset_beats": down_off,
        "first_bar_s": round(float(bars[0]), 6),
        "tempo_check": {"librosa_free_bpm": round(tempo_free, 2), "autocorr_at": {str(k): round(v, 3) for k, v in cands.items()},
                        "beat_jitter_ms": {"median_abs": round(float(np.median(np.abs(resid))), 2),
                                           "p90_abs": round(float(np.percentile(np.abs(resid), 90)), 2)},
                        "constant_grid_drift_ms": {"max_abs": round(float(np.max(np.abs(drift))), 1)},
                        "meter_strength": {k: round(v, 3) for k, v in meter.items()},
                        "downbeat_scores": [round(v, 3) for v in offs_score]},
        "beats": [round(float(b), 4) for b in beats],
        "bars": [round(float(b), 4) for b in bars],
        "onsets": [round(float(o), 4) for o in onsets],
        "beat_db": [round(v, 2) for v in beat_db],
        "energy": energy_curve,
        "novelty": [round(float(v), 3) for v in nov],
        "novelty_peaks_s": [round(float(beats[p]), 3) for p in peaks],
        "sections": sections,
    }


def draw(m: dict, path_audio: str, png: str) -> None:
    import librosa
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt

    y, sr = librosa.load(path_audio, sr=4000, mono=True)
    t = np.arange(len(y)) / sr
    fig, axes = plt.subplots(3, 1, figsize=(22, 9), sharex=True, gridspec_kw={"height_ratios": [2, 1.4, 1]})
    cols = ["#6b7aa1", "#b07aa1", "#7aa17a", "#a1a17a", "#a17a7a", "#7aa1a1", "#a18f7a", "#d0566e", "#e6b84d", "#5f6b8a"]
    for ax in axes:
        for i, s in enumerate(m["sections"]):
            ax.axvspan(s["start_s"], s["end_s"], color=cols[i % len(cols)], alpha=0.18, lw=0)
    ax = axes[0]
    ax.plot(t, y, lw=0.3, color="#333")
    for s in m["sections"]:
        ax.axvline(s["start_s"], color="k", lw=1.2)
        ax.text(s["start_s"] + 0.5, 0.92 * np.abs(y).max(), s["name"], fontsize=10, weight="bold", va="top")
        if s.get("loop"):
            ax.axvline(s["loop_end_s"], color="#d0566e", lw=1.2, ls="--")
    ax.set_title("%s  |  %.2f BPM  |  4/4, first bar %.3f s  |  sections snapped to bars (dashed red = loop end)" %
                 (m["song"], m["tempo_bpm"], m["first_bar_s"]))
    ax.set_ylabel("waveform")
    ax = axes[1]
    e = m["energy"]
    ax.plot([p["t"] + 0.5 for p in e], [p["db"] for p in e], color="#222", lw=1.2, label="RMS dB / s")
    bt = np.asarray(m["beats"])
    ax.plot(bt, m["beat_db"], color="#d0566e", lw=0.5, alpha=0.7, label="RMS dB / beat")
    ax.set_ylabel("loudness dB")
    ax.legend(loc="lower right", fontsize=8)
    ax = axes[2]
    ax.plot(bt[: len(m["novelty"])], m["novelty"], color="#3a5", lw=1)
    for b in m["bars"]:
        ax.axvline(b, color="#999", lw=0.25)
    for p in m["novelty_peaks_s"]:
        ax.axvline(p, color="#3a5", lw=0.6, alpha=0.6)
    ax.set_ylabel("novelty / bars")
    ax.set_xlabel("seconds")
    ax.set_xlim(0, m["duration_s"])
    fig.tight_layout()
    os.makedirs(os.path.dirname(png), exist_ok=True)
    fig.savefig(png, dpi=80)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--song", default="audio/mus/mus_finale_lullaby.mp3")
    ap.add_argument("--out", default="data/music/finale_map.json")
    ap.add_argument("--png", default="proofs/r19/music/finale_map.png")
    ap.add_argument("--sections-seed", default="data/music/finale_sections.json")
    ap.add_argument("--res", default="res://audio/mus/mus_finale_lullaby.mp3")
    ap.add_argument("--table", default="lullaby", choices=["lullaby", "desire"])
    a = ap.parse_args()
    if a.table == "desire":
        m = analyse(a.song, FIRST_PASS_DESIRE, LOOPING_DESIRE)
    else:
        m = analyse(a.song)
    m["res_path"] = a.res
    os.makedirs(os.path.dirname(a.out), exist_ok=True)
    with open(a.out, "w", encoding="utf-8") as f:
        json.dump(m, f, indent=1)
    draw(m, a.song, a.png)
    if a.sections_seed and not os.path.exists(a.sections_seed):
        seed = {
            "_about": "GG's override of the finale's sections (wins over finale_map.json). Times in seconds; keep them on bar lines "
                      "(the map's 'bars' list). Delete a row to fall back to the analysis. loop_end_s: where a looping section jumps back.",
            "song": m["song"],
            "sections": [{k: s[k] for k in ("name", "start_s", "end_s", "loop") if k in s} |
                         ({"loop_start_s": s["loop_start_s"], "loop_end_s": s["loop_end_s"]} if s.get("loop") else {}) for s in m["sections"]],
        }
        with open(a.sections_seed, "w", encoding="utf-8") as f:
            json.dump(seed, f, indent=1)
    print(json.dumps({k: m[k] for k in ("tempo_bpm", "first_bar_s", "downbeat_offset_beats", "tempo_check")}, indent=1))
    for s in m["sections"]:
        print("%-10s %7.2f-%7.2f  %5.1f bars  %6.1f dB  %s %s" % (s["name"], s["start_s"], s["end_s"], s["bars"], s["energy_db"],
              ("loop %.2f->%.2f seam %s" % (s["loop_start_s"], s["loop_end_s"], s["seam"])) if s.get("loop") else "", s["how"]))
    return 0


if __name__ == "__main__":
    sys.exit(main())
