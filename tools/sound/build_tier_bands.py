"""Run 09 lane C (C5, brief A4): the weapon tier-up sound gets bigger with the tier. Four bands:
  b1 = tiers 2-3: the picked tier_up candidate (data/sfx_map.json "pick", A by default)
  b2 = tiers 4-5: + a low body (Helton Yan Pixel Combat "Bass Hit")
  b3 = tiers 6-7: + a shimmer tail (Pixel Combat "Shimmer Tone", 60 ms in)
  b4 = tier 8:    + a bell stinger (Kenney "impactBell_heavy") and a choir-like rise (Shonen "Ability Ready"), longer
Each band: 4 takes (round robin), peak -3 dBFS, onset trimmed to the game's rule (tools/sound/wire_r9_picks.game_trim), written to
audio/sfx/r9/r9_tier_up_b<n>_0<k>.wav and wired as data/sfx_map.json events tier_up_b1..b4. Prints loudness and length per band.

  python tools/sound/build_tier_bands.py
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
import soundfile as sf

sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_r9_sfx_pick import ROWS, SR, build, lufs, onset_ms, peak_db  # noqa: E402
from wire_r9_picks import game_trim  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
DST = ROOT / "audio" / "sfx" / "r9"
MAP = ROOT / "data" / "sfx_map.json"
ADD = {
    1: [],
    2: [["PC", "DSGNImpt_EXPLOSION-Bass Hit", -5, 0]],
    3: [["PC", "DSGNImpt_EXPLOSION-Bass Hit", -5, 0], ["PC", "MAGAngl_BUFF-Shimmer Tone", -7, 60]],
    4: [["PC", "DSGNImpt_EXPLOSION-Bass Hit", -4, 0], ["PC", "MAGAngl_BUFF-Shimmer Tone", -6, 60], ["KN", "impactBell_heavy", -3, 0],
        ["SH", "MAGSpel_Anime Ability Ready|5,6,7,8", -6, 120]],
}
LENGTH_MS = {1: 1500, 2: 1600, 3: 1900, 4: 2400}
STEP_LU = 1.5  ## each band is this much louder (loudest 100 ms), reached through a soft limiter whose ceiling is the -3 dBFS peak


def louder(x: np.ndarray, target: float) -> np.ndarray:
    ceil = 10 ** (-3.0 / 20.0)
    for _ in range(12):
        lu = lufs(x)
        if lu >= target - 0.2:
            break
        g = 10 ** ((target - lu + 0.3) / 20.0)
        x = ceil * np.tanh(x * g / ceil)
    return x


def main() -> int:
    data = json.loads(MAP.read_text(encoding="utf-8"))
    pick = str(data["events"]["tier_up"].get("pick", "A"))[:1]
    if pick not in "ABC":
        pick = "A"
    base = next(cells for ev, _, _, cells in ROWS if ev == "tier_up")[pick]
    ref: float | None = None
    for band, extra in ADD.items():
        names = []
        lus, lens = [], []
        for i in range(4):
            x, _ = build(base + extra, i, LENGTH_MS[band])
            x = game_trim(x, SR)
            x = x / max(np.abs(x).max(), 1e-9) * 10 ** (-3.0 / 20.0)
            if band > 1 and ref is not None:
                x = louder(x, ref + STEP_LU * (band - 1))
            name = f"r9_tier_up_b{band}_{i + 1:02d}"
            sf.write(DST / f"{name}.wav", x.astype(np.float32), SR, subtype="PCM_16")
            names.append(name)
            lus.append(lufs(x))
            lens.append(1000.0 * len(x) / SR)
            assert onset_ms(x) <= 5.0 and peak_db(x) <= -2.99, name
        data["events"][f"tier_up_b{band}"] = {"layers": [{"files": names, "db": 0.0}], "pitch": [1.0, 1.0],
                                              "pick": f"band {band} on tier_up {pick} (lead default, GG to confirm)"}
        if band == 1:
            ref = float(np.mean(lus))
        print(f"band {band}: loudness {np.mean(lus):6.1f} LUFS (takes {min(lus):.1f}..{max(lus):.1f}), length {np.mean(lens):5.0f} ms")
    data["events"]["tier_up"]["_note"] = "the upgrade plays tier_up_b1 (tiers 2-3), _b2 (4-5), _b3 (6-7), _b4 (8): SoundCues.tier_up_event(tier); tools/sound/build_tier_bands.py"
    with open(MAP, "w", encoding="utf-8", newline="\n") as fh:
        fh.write(json.dumps(data, indent=1) + "\n")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
