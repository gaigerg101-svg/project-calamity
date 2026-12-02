#!/usr/bin/env python3
"""r7b_fetch: Run 07 lane B. Downloads the frames of PixelLab image jobs (animate_image_pixminimax) into assets/wip/hero_pl_b/r7/takes/<name>/fNN.png.

    python -I tools/r7b_fetch.py name=<job id> [name=<job id> ...] [--frames 9]

Frame 0 is the start frame, then the 8 generated ones (80x80, the hero's 64x64 cell at 8,8). A job that is not ready yet (HTTP 423) is retried for up to 4 minutes.
"""
from __future__ import annotations

import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets" / "wip" / "hero_pl_b" / "r7" / "takes"


def get(url: str) -> bytes | None:
    for _ in range(48):
        try:
            return urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "curl/8.0"}), timeout=30).read()
        except urllib.error.HTTPError as e:
            if e.code == 423:
                time.sleep(5)
                continue
            if e.code in (403, 404):
                return None
            raise
    return None


def main() -> int:
    args = sys.argv[1:]
    n = 9
    if "--frames" in args:
        i = args.index("--frames")
        n = int(args[i + 1])
        del args[i:i + 2]
    bad = 0
    for a in args:
        name, _, job = a.partition("=")
        d = OUT / name
        d.mkdir(parents=True, exist_ok=True)
        got = 0
        for i in range(n):
            data = get(f"https://api.pixellab.ai/mcp/images/{job}/download?index={i}")
            if data is None:
                break
            (d / f"f{i:02d}.png").write_bytes(data)
            got += 1
        print(f"{name}: {got} frames -> {d}")
        bad += got == 0
    return 1 if bad else 0


if __name__ == "__main__":
    raise SystemExit(main())
