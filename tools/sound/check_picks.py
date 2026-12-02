"""Check data/attack_sounds.json against the wavs in audio/sfx/**.

Verifies: every referenced bare file name exists exactly once under audio/sfx/<dir>/<name>.wav, every pool is
non-empty, every layer has a numeric db, no referenced wav is silent or clipping, bare names are unique across
audio/sfx/** (the game finds a sound by bare name), and every wav in audio/sfx/sword and audio/sfx/impact is used
by the registry. Prints a summary and exits non-zero on any failure.

  python tools/sound/check_picks.py [--registry data/attack_sounds.json]
"""
from __future__ import annotations

import argparse
import json
import sys
from collections import defaultdict
from pathlib import Path

import numpy as np
import soundfile as sf

sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_sword_picks import ONSET_MAX_MS, onset_ms  # noqa: E402  (the same onset the builder trims to)

ROOT = Path(__file__).resolve().parents[2]
SFX = ROOT / "audio" / "sfx"
REQUIRED_ATTACKS = [
    "ferrum_slash_1",
    "ferrum_slash_2",
    "ferrum_slash_3",
    "ferrum_air_slash",
    "ferrum_up_slash",
    "ferrum_pogo",
    "ferrum_dash_slash",
]
MIN_POOL_FOR_ROUND_ROBIN = 3


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--registry", default=str(ROOT / "data" / "attack_sounds.json"))
    args = ap.parse_args()

    errors: list[str] = []
    warns: list[str] = []
    reg = json.loads(Path(args.registry).read_text(encoding="utf-8"))
    sounds: dict = reg.get("sounds", {})

    # bare-name index over audio/sfx/<dir>/ (one level deep, like MoveRunner.sfx_path)
    index: dict[str, list[Path]] = defaultdict(list)
    for d in sorted(p for p in SFX.iterdir() if p.is_dir()):
        for f in sorted(d.iterdir()):
            if f.suffix.lower() in (".wav", ".ogg", ".mp3"):
                index[f.stem].append(f)
    for stem, paths in index.items():
        if len(paths) > 1:
            errors.append(f"duplicate bare name {stem}: " + ", ".join(str(p.relative_to(ROOT)) for p in paths))

    for attack in REQUIRED_ATTACKS:
        for pre in ("whoosh_", "hit_"):
            if pre + attack not in sounds:
                errors.append(f"missing id {pre}{attack}")

    used: set[str] = set()
    checked: dict[str, tuple[float, float, float]] = {}
    n_layers = 0
    small_pools: list[str] = []
    for sid, entry in sounds.items():
        layers = entry.get("layers", [])
        if not layers:
            errors.append(f"{sid}: no layers")
        for li, layer in enumerate(layers):
            n_layers += 1
            files = layer.get("files", [])
            if not files:
                errors.append(f"{sid} layer {li}: empty pool")
            if len(files) < MIN_POOL_FOR_ROUND_ROBIN and not layer.get("loop", False):
                small_pools.append(f"{sid}[{li}]={len(files)}")
            if not isinstance(layer.get("db"), (int, float)):
                errors.append(f"{sid} layer {li}: db is not a number")
            if len(set(files)) != len(files):
                errors.append(f"{sid} layer {li}: duplicate file in pool")
            is_loop = bool(layer.get("loop", False))  # a flight loop has no event to land on and may be long
            for name in files:
                used.add(name)
                if name not in index:
                    errors.append(f"{sid}: file {name} not found under audio/sfx/*/")
                    continue
                if name in checked:
                    continue
                path = index[name][0]
                if path.suffix.lower() != ".wav":
                    checked[name] = (0.0, 0.0, 0.0)
                    continue
                data, sr = sf.read(str(path), always_2d=True, dtype="float64")
                pk = float(np.max(np.abs(data))) if data.size else 0.0
                rms = float(np.sqrt(np.mean(data**2))) if data.size else 0.0
                dur = len(data) / sr
                checked[name] = (dur, 20 * np.log10(max(pk, 1e-9)), 20 * np.log10(max(rms, 1e-9)))
                if pk < 0.01:  # below -40 dBFS peak = silent for our purposes
                    errors.append(f"{name}: silent (peak {checked[name][1]:.1f} dBFS)")
                if pk >= 0.999:
                    errors.append(f"{name}: clipping (peak {checked[name][1]:.2f} dBFS)")
                if not is_loop and (dur < 0.05 or dur > 1.5):
                    errors.append(f"{name}: odd duration {dur:.3f}s")
                # B-s2: the transient lands on the event frame: onset (whoosh -6 dB, anything else -12 dB) within one frame of the file start
                on = onset_ms(data.mean(axis=1), sr, "whoosh" if any(t in name for t in ("_whoosh_", "_cast_", "_cloth_jump")) else "hit")
                if not is_loop and on > ONSET_MAX_MS:
                    errors.append(f"{name}: onset at {on:.1f} ms is later than {ONSET_MAX_MS:.0f} ms (rebuild with build_sword_picks.py)")

    # every file in sword/ and impact/ must be a pick in use
    for sub in ("sword", "impact", "dagger", "magic", "ranged"):
        d = SFX / sub
        if not d.is_dir():
            errors.append(f"audio/sfx/{sub}/ missing")
            continue
        for f in sorted(d.glob("*.wav")):
            if f.stem not in used:
                errors.append(f"{f.relative_to(ROOT)} is not referenced by the registry (only picks may live there)")

    print(f"registry: {len(sounds)} ids, {n_layers} layers, {len(used)} distinct files used")
    if checked:
        durs = [v[0] for v in checked.values()]
        peaks = [v[1] for v in checked.values()]
        print(f"wavs checked: {len(checked)}  dur {min(durs):.2f}-{max(durs):.2f} s  peak {min(peaks):.1f} to {max(peaks):.1f} dBFS")
    if small_pools:
        warns.append("pools under 3 files (round robin weak): " + ", ".join(small_pools))
    for w in warns:
        print("WARN:", w)
    if errors:
        for e in errors:
            print("ERROR:", e)
        print(f"FAILED ({len(errors)} errors)")
        return 1
    print("OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())
