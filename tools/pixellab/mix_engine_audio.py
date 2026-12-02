#!/usr/bin/env python3
"""mix_engine_audio: put the ENGINE's own sound calls on an engine capture (Run 05 lane A, A-s2).

    python -I tools/pixellab/mix_engine_audio.py <capture_log.json> <in.mp4> <out.mp4>

Godot's Movie Maker audio track is unusable (lane B measured it saturated at 0 dBFS), so the sound is rebuilt from what the engine logged:
HeroPLVisual reports every SoundCues.play_id call of a tick in its Bridge "Visual" row ("sound": id, the files it picked, the event's dB). The layer gains come from
data/attack_sounds.json (layer dB + event dB), the time is the physics tick (60 Hz) of the row, the files are the wavs under audio/sfx. Pitch variation (+/- 5%)
is not applied. Ids without a stream (cloth_jump, cloth_land today) are listed and stay silent.
"""
from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent


def find_wav(stem: str) -> Path | None:
    for p in (ROOT / "audio" / "sfx").rglob(stem + ".wav"):
        return p
    return None


def main() -> int:
    log, src, dst = (Path(a) for a in sys.argv[1:4])
    d = json.loads(log.read_text(encoding="utf-8"))
    reg = json.loads((ROOT / "data" / "attack_sounds.json").read_text(encoding="utf-8"))["sounds"]
    events: list[tuple[float, Path, float]] = []
    silent: dict[str, int] = {}
    for i, r in enumerate(d["rows"]):
        for s in r.get("Visual", {}).get("sound", []):
            layers = reg.get(s["id"], {}).get("layers", [])
            if not layers or not s["files"]:
                silent[s["id"]] = silent.get(s["id"], 0) + 1
                continue
            for k, f in enumerate(s["files"]):
                w = find_wav(f)
                if w is None or k >= len(layers):
                    continue
                events.append((int(r.get("f", i)) / 60.0, w, float(layers[k].get("db", 0.0)) + float(s["db"])))
    if not events:
        print("no sound layer to mix (silent ids: %s); the video is copied as it is" % silent)
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(src), "-c", "copy", str(dst)], check=True)
        return 0
    ins, filt, labels = [], [], []
    for j, (t, w, db) in enumerate(events):
        ins += ["-i", str(w)]
        ms = int(round(t * 1000))
        filt.append(f"[{j + 1}:a]volume={db:.1f}dB,adelay={ms}|{ms}[a{j}]")
        labels.append(f"[a{j}]")
    dur = float(subprocess.check_output(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", str(src)]).decode().strip())
    fc = ";".join(filt) + ";" + "".join(labels) + f"amix=inputs={len(labels)}:normalize=0,apad=whole_dur={dur:.3f}[mix]"
    cmd = ["ffmpeg", "-y", "-loglevel", "error", "-i", str(src)] + ins + ["-filter_complex", fc, "-map", "0:v", "-map", "[mix]", "-c:v", "copy", "-c:a", "aac", "-b:a", "160k", "-t", f"{dur:.3f}", "-movflags", "+faststart", str(dst)]
    subprocess.run(cmd, check=True)
    print(f"{len(events)} sound layers mixed onto {dst.name}; silent ids (no stream yet): {silent}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
