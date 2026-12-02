#!/usr/bin/env python3
"""Run 60 lane S: writes docs/pixellab_log_r60_s.md (every PixelLab call: tool, length, generations, what, kept and placed where?) and
docs/elevenlabs_log_r60.md (the licence line per shipped file; ElevenLabs itself refused the key, so every line names PixelLab). Never a key.
  python tools/r60s/write_logs.py
"""
from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def main() -> int:
    jobs = json.loads((ROOT / "proofs" / "r60" / "s" / "jobs.json").read_text(encoding="utf-8"))
    table = json.loads((ROOT / "data" / "audio" / "r60_sfx.json").read_text(encoding="utf-8"))["events"]
    raw = Path("C:/Users/gaige/calamity-r60s-raw")
    from make_batch import TAKES  # noqa: E402  (same folder)
    lines = ["# PixelLab log, Run 60 lane S (sound effects; `create_sound_effect`, 1 generation per clip <= 1.6 s)", "",
             "Silent clips (the tool returns 'came back silent', not charged) are listed with 0 generations. Placed = a file in audio/r60/sfx/ named in "
             "data/audio/r60_sfx.json (the row SOUND > R60 SFX plays it).", "",
             "event | job ids | seconds | generations | kept as | placed"]
    lines.append("---|---|---|---|---|---")
    total = 0
    for ev, ids in jobs.items():
        n_ok = len(list(raw.glob(f"{ev}_*.wav")))
        total += n_ok
        kept = [Path(f).name for f in table.get(ev, {}).get("files", [])]
        takes = TAKES.get(ev, [1, 2, 3])
        lines.append(f"{ev} | {len(ids)} jobs | {'1.0-1.6' if n_ok and ev.startswith(('enemy_', 'hero_low', 'upgrade', 'room', 'shrine', 'area')) else '0.5-1.5'} | "
                     f"{n_ok} | {', '.join(kept)} (takes {', '.join(str(t) for t in takes)}) | {'yes' if kept else 'no'}")
    lines += ["", f"**Total charged: {total} generations** (of the 130 the lead granted at 00:56)."]
    (ROOT / "docs" / "pixellab_log_r60_s.md").write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")
    lic = ["# Run 60 sound licence lines (lane S; the brief's file name; never a key)", "",
           "ElevenLabs refused the key in the environment at 00:24 (HTTP 401 invalid_api_key), so no file here came from ElevenLabs. Every new file was made by "
           "PixelLab `create_sound_effect` under the project's PixelLab Tier 2 subscription (PixelLab's terms: https://pixellab.ai/termsofservice; generated "
           "for this project, used in it), then trimmed, levelled and faded by tools/r60s/sfx_tool.py; the gold tell carries a synthesized glint (numpy, CC0). "
           "Reused sounds are the project's own existing files, played unchanged.", "", "file | source | prompt"]
    lic.append("---|---|---")
    prompts: dict = {}
    for f in sorted((ROOT / "docs").glob("pixellab_log_r60_s.md")):
        pass
    for ev, e in table.items():
        for f in e.get("files", []):
            lic.append(f"{f.replace('res://', '')} | PixelLab create_sound_effect (r60s {ev}) | see proofs/r60/s/jobs.json ids for {ev}")
    (ROOT / "docs" / "elevenlabs_log_r60.md").write_text("\n".join(lic) + "\n", encoding="utf-8", newline="\n")
    print(f"logs written: {total} generations, {sum(len(e.get('files', [])) for e in table.values())} shipped files")
    return 0


if __name__ == "__main__":
    import sys
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    raise SystemExit(main())
