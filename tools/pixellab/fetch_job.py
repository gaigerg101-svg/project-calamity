#!/usr/bin/env python3
"""fetch_job: download every frame of one PixelLab raw-image job (Run 12 lane B).

    python -I tools/pixellab/fetch_job.py <job id> <out dir> [--max 41]

GET https://api.pixellab.ai/mcp/images/<job>/download?index=N for N = 0, 1, ... until the server says not found; saves f00.png ...
(index 0 of an animate_image_* job is the input frame unchanged). Nothing is written but the PNGs.
"""
from __future__ import annotations

import argparse
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("job")
    ap.add_argument("out")
    ap.add_argument("--max", type=int, default=41)
    a = ap.parse_args()
    out = Path(a.out)
    out.mkdir(parents=True, exist_ok=True)
    n = 0
    for i in range(a.max):
        url = f"https://api.pixellab.ai/mcp/images/{a.job}/download?index={i}"
        data = b""
        for _try in range(30):
            try:
                req = urllib.request.Request(url, headers={"User-Agent": "curl/8.0"})
                data = urllib.request.urlopen(req, timeout=30).read()
                break
            except urllib.error.HTTPError as e:
                if e.code == 423:
                    time.sleep(10)
                    continue
                if e.code in (400, 403, 404, 416, 422):
                    data = b""
                    break
                raise
        if not data or not data.startswith(b"\x89PNG"):
            break
        (out / f"f{i:02d}.png").write_bytes(data)
        n += 1
    print(f"{n} frames -> {out}")
    return 0 if n else 1


if __name__ == "__main__":
    sys.exit(main())
