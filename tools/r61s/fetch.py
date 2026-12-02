#!/usr/bin/env python3
"""Run 61 lane S: fetch PixelLab clips (CDN links, curl: urllib gets 403) into the raw folder and print each clip's numbers.

  python tools/r61s/fetch.py <urls.json>      {"<event>_<take>": "<https://backblaze.pixellab.ai/... .wav>", ...}
Raw folder: C:/Users/gaige/calamity-r61s-raw/ (outside git). Never reads or prints an API key.
"""
from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
RAW = Path("C:/Users/gaige/calamity-r61s-raw")
sys.path.insert(0, str(ROOT / "tools" / "r60s"))
import sfx_tool  # noqa: E402


def main() -> int:
    urls = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
    RAW.mkdir(parents=True, exist_ok=True)
    bad = 0
    for name, url in urls.items():
        if not str(url).startswith("https://backblaze.pixellab.ai/"):
            print(f"SKIP {name}: not a PixelLab CDN link")
            bad += 1
            continue
        p = RAW / f"{name}.wav"
        if not p.exists():
            r = subprocess.run(["curl", "-s", "-f", "-o", str(p), str(url)], capture_output=True, timeout=90)
            if r.returncode != 0 or not p.exists():
                print(f"FAIL {name}: curl exit {r.returncode}")
                bad += 1
                continue
        s = sfx_tool.stats(p)
        quiet = " SILENT?" if s["rms50"] < -50 else ""
        print(f"{name}: {s['sec']} s, peak {s['peak']} dBFS, rms50 {s['rms50']} dBFS{quiet}")
    return 1 if bad else 0


if __name__ == "__main__":
    raise SystemExit(main())
