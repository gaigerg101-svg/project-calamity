#!/usr/bin/env python3
"""Run 61 lane M (the lead 13:36, GG live "iterate, improve, polish"): the bar lines of the songs a danger swell joins, so the director can hand
over ON a bar line (the explore song's next bar, the danger song entering on its own bar) instead of two tempos fighting through a 1 s crossfade.
Offline only (no Godot): librosa beats on the decoded OGG, then the bar phase = the beat offset whose beats carry the most low-band onset
strength (downbeats are where the kick and the bass land). Writes ost.json "r61"."grid": {track: {"per_bar": n, "bars": [s, ...], "tempo": bpm}}.

  python tools/r61m/grid.py
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OST_JSON = ROOT / "data" / "music" / "ost.json"
# beats per bar from the prompts (docs/music/OST_BIBLE.md part 4): 18 is a 3/4 waltz; the rest are in 4 (6/8 songs track as 2 dotted beats x 2)
PER_BAR = {"ost_18_snow_explore": 3}
TRACKS = ["ost_17_deep_forest_el1", "ost_17_deep_forest_el2", "ost_16_forest_danger", "ost_18_snow_explore", "ost_19_snow_danger_el1",
          "ost_19_snow_danger_el2", "ost_20_wasteland_explore", "ost_21_wasteland_danger_el1", "ost_21_wasteland_danger_el2"]


def grid(ogg: Path, per_bar: int) -> dict:
    import numpy as np
    import librosa
    sys.path.insert(0, str(ROOT / "tools" / "r60m"))
    import prep as p60
    y, sr = p60._decode_mono(ogg)
    tempo, beats = librosa.beat.beat_track(y=y, sr=sr, units="time")
    beats = np.asarray(beats, dtype=float)
    S = np.abs(librosa.stft(y, n_fft=2048, hop_length=512))
    freqs = librosa.fft_frequencies(sr=sr, n_fft=2048)
    low = S[freqs < 200.0]
    flux = np.maximum(0.0, np.diff(low, axis=1)).sum(axis=0)
    flux = np.concatenate([[0.0], flux])
    def at(t: float) -> float:
        i = int(round(t * sr / 512))
        return float(flux[max(0, i - 1):i + 2].max()) if i < len(flux) else 0.0
    scores = [float(np.mean([at(b) for b in beats[p::per_bar]])) for p in range(per_bar)]
    phase = int(np.argmax(scores))
    bars = [round(float(b), 3) for b in beats[phase::per_bar]]
    ss = sorted(scores, reverse=True)
    sure = ss[0] >= 1.15 * ss[1]  # a clear downbeat (18, 19, 20, 21: 1.4-2.1x); 17 has no drums and 16's 6/8 is near even: no grid for them
    return {"per_bar": per_bar, "tempo": round(float(np.atleast_1d(tempo)[0]), 2), "phase_scores": [round(s, 2) for s in scores], "sure": bool(sure), "bars": bars}


def main() -> int:
    ost = json.loads(OST_JSON.read_text(encoding="utf-8"))
    g = ost["r61"].setdefault("grid", {})
    for t in TRACKS:
        f = ROOT / ost["tracks"][t]["file"].replace("res://", "")
        r = grid(f, PER_BAR.get(t, 4))
        g[t] = r
        bs = r["bars"]
        print(f"{t:30s} tempo {r['tempo']:6.1f} per bar {r['per_bar']} phase scores {r['phase_scores']} bars {len(bs)} median bar {sorted(b - a for a, b in zip(bs, bs[1:]))[len(bs) // 2 - 1]:.3f} s")
    ost["r61"]["_grid"] = "grid: the bar lines (downbeats, s) of the songs a danger swell joins (tools/r61m/grid.py: librosa beats, the bar phase by the low-band onset strength). A swell waits for the explore song's next bar line (at most one bar) and the danger song enters on its own bar line; a song with no grid keeps the 1.0 s crossfade."
    OST_JSON.write_text(json.dumps(ost, indent=1) + "\n", encoding="utf-8", newline="\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
