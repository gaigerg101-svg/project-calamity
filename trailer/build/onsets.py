"""Run 62 R / Run 64 TR: the music's onsets, beats and RMS (read-only on the music file: it is decoded to a temp wav in captures/).
python trailer/build/onsets.py                      -> Run 62's track (A2)      -> trailer/build/onsets.json
python trailer/build/onsets.py <music file> <out>   -> e.g. trailer/music/trailer_v4_crown_of_ashes.wav trailer/build/onsets_crown.json
It prints the strongest onsets, the beat grid and the percussive onsets (HPSS), so every cut can snap to a measured number."""
import json, subprocess, sys
from pathlib import Path
import numpy as np
import librosa

ROOT = Path(__file__).resolve().parents[2]
MP3 = ROOT / "trailer" / "music" / "trailer_cutA2_hook_edit.mp3"
OUT = ROOT / "trailer" / "build" / "onsets.json"
if len(sys.argv) >= 3:
    MP3 = Path(sys.argv[1]).resolve()
    OUT = Path(sys.argv[2]).resolve()
WAV = ROOT / "captures" / ("music_decoded.wav" if MP3.name.startswith("trailer_cutA2") else MP3.stem + "_decoded.wav")

if not WAV.exists():
    WAV.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(MP3), "-ac", "2", "-ar", "48000", "-c:a", "pcm_s16le", str(WAV)], check=True)
y, sr = librosa.load(str(WAV), sr=48000, mono=True)
hop = 240  # 5 ms
env = librosa.onset.onset_strength(y=y, sr=sr, hop_length=hop)
on_f = librosa.onset.onset_detect(onset_envelope=env, sr=sr, hop_length=hop, backtrack=False, units="frames")
on_t = librosa.frames_to_time(on_f, sr=sr, hop_length=hop)
strength = env[on_f]
med = float(np.median(strength))
tempo, beats = librosa.beat.beat_track(onset_envelope=env, sr=sr, hop_length=hop, units="time")
rms = librosa.feature.rms(y=y, frame_length=4800, hop_length=4800)[0]
# percussive onsets (HPSS): the drum hits a cut should land on
_h, yp = librosa.effects.hpss(y)
penv = librosa.onset.onset_strength(y=yp, sr=sr, hop_length=hop)
p_f = librosa.onset.onset_detect(onset_envelope=penv, sr=sr, hop_length=hop, backtrack=False, units="frames")
p_t = librosa.frames_to_time(p_f, sr=sr, hop_length=hop)
pmed = float(np.median(penv[p_f])) if len(p_f) else 1.0
data = {
    "file": MP3.name,
    "duration": float(len(y) / sr),
    "tempo": float(np.atleast_1d(tempo)[0]),
    "beats": [round(float(b), 3) for b in beats],
    "onsets": [{"t": round(float(t), 3), "s": round(float(s) / med, 2)} for t, s in zip(on_t, strength)],
    "perc": [{"t": round(float(t), 3), "s": round(float(s) / pmed, 2)} for t, s in zip(p_t, penv[p_f])],
    "rms_db_0p1s": [round(float(20 * np.log10(max(r, 1e-6))), 1) for r in rms],
}
OUT.write_text(json.dumps(data, indent=0))
print("%s: duration %.3f tempo %.1f beats %d onsets %d perc %d" % (MP3.name, data["duration"], data["tempo"], len(beats), len(on_t), len(p_t)))
print("BEATS " + " ".join("%.3f" % b for b in data["beats"]))
strong = sorted(data["onsets"], key=lambda o: -o["s"])[:70]
print("STRONG ONSETS")
for o in sorted(strong, key=lambda o: o["t"]):
    print("%7.3f  x%.1f" % (o["t"], o["s"]))
pstrong = sorted(data["perc"], key=lambda o: -o["s"])[:60]
print("PERCUSSIVE")
for o in sorted(pstrong, key=lambda o: o["t"]):
    print("%7.3f  x%.1f" % (o["t"], o["s"]))
