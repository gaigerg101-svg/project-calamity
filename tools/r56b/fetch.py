#!/usr/bin/env python3
"""Run 56 lane B: fetch finished PixelLab images by job id (the no-auth download URL), one PNG per candidate.

    python tools/r56b/fetch.py <out_dir> <name>=<job_id> [<name>=<job_id> ...]

Writes <out_dir>/<name>_<i>.png for every candidate (index 0..n-1 until a 4xx); prints READY / PENDING per job. Never waits: a job still
running prints PENDING (HTTP 423) and is skipped; run it again later.
"""
from __future__ import annotations

import io
import sys
import urllib.error
import urllib.request
from pathlib import Path

from PIL import Image

URL = "https://api.pixellab.ai/mcp/images/%s/download"


def get(job: str, index: int) -> tuple[int, bytes]:
    u = URL % job + (f"?index={index}" if index else "")
    try:
        with urllib.request.urlopen(urllib.request.Request(u, headers={"User-Agent": "r56b-fetch"}), timeout=60) as r:
            return r.status, r.read()
    except urllib.error.HTTPError as e:
        return e.code, b""


def main() -> int:
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    for arg in sys.argv[2:]:
        name, job = arg.split("=", 1)
        n = 0
        for i in range(64):
            st, data = get(job, i)
            if st != 200 or not data:
                if i == 0:
                    print(f"{name}: PENDING ({st})")
                break
            try:
                im = Image.open(io.BytesIO(data))
            except Exception:  # noqa: BLE001 (a zip or json: write raw)
                (out / f"{name}_{i}.bin").write_bytes(data)
                n += 1
                continue
            im.save(out / f"{name}_{i}.png")
            n += 1
            if i == 0 and getattr(im, "n_frames", 1) > 1:
                break
        if n:
            print(f"{name}: READY {n} file(s)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
