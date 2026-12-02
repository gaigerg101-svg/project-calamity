#!/usr/bin/env python3
"""Run 18 lane B (copy of tools/r17b/fetch.py): download finished PixelLab jobs into assets/wip/desire_r17/raw/ (or --dir) by the names the builder reads.

  python -I tools/r17b/fetch.py tools/r17b/jobs.json [name ...]

The json is {name: [job id, count, kind]}: kind "chain" -> <name>_<i>.png for i in 0..count (frame 0 is the first key again, the last is the
second key); kind "key" -> <name><i>.png for i in 0..count-1 (the candidates). A frame that is not ready yet (HTTP 423) is retried for 3 minutes.
Files already on disk are kept. Every call is logged by hand in docs/pixellab_log_r18.md.
"""
from __future__ import annotations

import json
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
RAW = ROOT / "assets" / "wip" / "desire_r18" / "raw"


def get(job: str, index: int, dest: Path) -> bool:
    url = f"https://api.pixellab.ai/mcp/images/{job}/download?index={index}"
    for _try in range(36):
        try:
            with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "sprite-fetch"}), timeout=60) as r:
                data = r.read()
            if data[:4] == b"\x89PNG":
                dest.write_bytes(data)
                return True
        except urllib.error.HTTPError as e:
            if e.code not in (423, 425, 429, 500, 502, 503):
                print("  ", dest.name, "HTTP", e.code)
                return False
        except Exception as e:  # noqa: BLE001
            print("  ", dest.name, type(e).__name__)
        time.sleep(5)
    return False


def main() -> int:
    jobs = json.loads(Path(sys.argv[1]).read_text())
    only = set(sys.argv[2:])
    out_dir = RAW
    out_dir.mkdir(parents=True, exist_ok=True)
    bad = []
    for name, (job, count, kind) in jobs.items():
        if only and name not in only:
            continue
        rng = range(0, count + 1) if kind == "chain" else range(0, count)
        got = 0
        for i in rng:
            dest = out_dir / (f"{name}_{i}.png" if kind == "chain" else f"{name}{i}.png")
            if dest.exists() and dest.stat().st_size > 200:
                got += 1
                continue
            if get(job, i, dest):
                got += 1
            else:
                bad.append(dest.name)
        print(name, got, "of", len(rng))
    if bad:
        print("MISSING:", bad)
    return 1 if bad else 0


if __name__ == "__main__":
    raise SystemExit(main())
