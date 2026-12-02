#!/usr/bin/env python3
"""fetch: download the frames of one PixelLab animation (public file URLs printed by get_character).

    python -I tools/pixellab/fetch.py "<url with {i}>" <out dir> [--max 40]

Frames i = 0, 1, 2 ... are saved as f00.png ... until the server says not found. Nothing is written but the PNGs.
"""
from __future__ import annotations

import argparse
import sys
import urllib.error
import urllib.request
from pathlib import Path


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("url_template")
    ap.add_argument("out")
    ap.add_argument("--max", type=int, default=40)
    a = ap.parse_args()
    out = Path(a.out)
    out.mkdir(parents=True, exist_ok=True)
    n = 0
    for i in range(a.max):
        try:
            req = urllib.request.Request(a.url_template.replace("{i}", str(i)), headers={"User-Agent": "curl/8.0"})
            data = urllib.request.urlopen(req, timeout=30).read()
        except urllib.error.HTTPError as e:
            if e.code in (403, 404):
                break
            raise
        (out / f"f{i:02d}.png").write_bytes(data)
        n += 1
    print(f"{n} frames -> {out}")
    return 0 if n else 1


if __name__ == "__main__":
    raise SystemExit(main())
