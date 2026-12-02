#!/usr/bin/env python3
"""Run 63 lane S: the four route bosses rendered to FILE (Movie Maker, nothing from the speakers) with the boss lanes' rows and lane S's rows ON,
and one table of what sounded: docs/goal63/BOSS_SOUNDS.md (each el63 / el61 sound by id, held ones by why, the mix's loudness, true peak,
clipping, the music under the effects, SCRIPT ERRORs). The movies and WAVs are deleted after the meters; spectrograms kept.

  python tools/r63s/boss_reread.py [--tag=final]
"""
from __future__ import annotations

import json
import os
import subprocess
import sys
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
BOSSES = [  # name, JUMP TO, seconds, damage x, rows
    ("serpent", "sapheart", 50, 3, ["r63_boss_fs"]),
    ("rimefang", "snow_boss49", 60, 5, ["r63_boss_fs"]),
    ("iron", "wasteland_r57", 55, 3, ["r63_boss_wh"]),
    ("headmaster", "cairnspire_r59_hall", 55, 3, ["r63_boss_wh", "r63_grades"]),
]
MINE = ["r63_smooth", "r63_songs", "r63_sfx"]


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    tag = args.get("tag", "final")
    head = subprocess.run(["git", "rev-parse", "--short=9", "HEAD"], cwd=ROOT, capture_output=True, text=True).stdout.strip()
    rows = ["| boss | game s | el63 sounds that played (id x n) | held (why x n) | el61 / Run 61 that played | mix LUFS / true peak / clipped | music under the effects | SCRIPT ERRORs |",
            "|---|---|---|---|---|---|---|---|"]
    for name, start, secs, dmg, rws in BOSSES:
        out = ROOT / "proofs" / "r63" / "s" / "bosses" / f"{name}_{tag}"
        cmd = [sys.executable, str(ROOT / "tools" / "r63s" / "boss_render.py"), f"--start={start}", f"--secs={secs}", f"--name={name}_{tag}", f"--dmg={dmg}",
               "--timeout=420"] + [f"--f2.{r}=on" for r in rws + MINE]
        subprocess.run(cmd, cwd=ROOT)
        try:
            snd = json.loads((out / "sounds.json").read_text(encoding="utf-8-sig"))["sounds"]
            mix = json.loads((out / "mix.json").read_text(encoding="utf-8-sig"))
        except (OSError, ValueError, KeyError) as e:
            rows.append(f"| {name} | - | render failed: {e} | | | | | |")
            continue
        went = Counter(e["id"] for e in snd if e["layer"] == "r63" and e.get("went", True))
        held = Counter(e.get("why", "?") for e in snd if e["layer"] == "r63" and not e.get("went", True))
        r61 = Counter(e["id"] for e in snd if e["layer"] == "r61" and e.get("went", True))
        errs = sum(1 for ln in (out / "godot.txt").read_text(encoding="utf-8", errors="replace").splitlines() if "SCRIPT ERROR" in ln)
        m = mix.get("mix", {})
        rows.append(f"| {name} | {mix.get('seconds')} | {', '.join(f'{k} x{v}' for k, v in sorted(went.items()))} | {', '.join(f'{k} x{v}' for k, v in sorted(held.items()))} | "
                    f"{', '.join(f'{k} x{v}' for k, v in sorted(r61.items()))} | {m.get('lufs')} / {m.get('tp')} / {m.get('clipped')} | "
                    f"{mix.get('while_music_sounds', {}).get('music_under_fx_db')} dB | {errs} |")
        for big in ("mix.wav", "music_stem.wav", "fx_stem.wav", "music_on.wav", "out.avi", "clip.mp4"):
            if (out / big).exists():
                (out / big).unlink()
    doc = ROOT / "docs" / "goal63" / "BOSS_SOUNDS.md"
    text = [f"# The route bosses' sounds on code {head} ({tag})", "",
            "Run 63 lane S. Each boss rendered to FILE by Movie Maker (nothing from the speakers; GG asleep), the boss lanes' rows and lane S's three "
            "rows ON, x3-x5 damage, the person bot. **Judged by logs and meters only; nobody listened.** Spectrograms: "
            "`proofs/r63/s/bosses/<boss>_" + tag + "/spectrogram.png` (every el63 sound marked).", ""] + rows
    doc.write_text("\n".join(text) + "\n", encoding="utf-8")
    print("\n".join(rows))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
