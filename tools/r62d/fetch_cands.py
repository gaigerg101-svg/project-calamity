"""Run 62 D: download every candidate of a PixelLab job into a folder (no auth: the job's download URL).

python tools/r62d/fetch_cands.py <job_id> <out_dir> [count]
Writes <out_dir>/c00.png ... and prints how many came back. A job that is not ready answers 423: nothing is written.
"""
from __future__ import annotations

import concurrent.futures
import sys
import urllib.error
import urllib.request
from pathlib import Path

BASE = "https://api.pixellab.ai/mcp/images/%s/download?index=%d"


def fetch(job: str, i: int, out: Path) -> bool:
    try:
        with urllib.request.urlopen(BASE % (job, i), timeout=60) as r:
            data: bytes = r.read()
    except urllib.error.HTTPError:
        return False
    except urllib.error.URLError:
        return False
    if not data.startswith(b"\x89PNG"):
        return False
    (out / ("c%02d.png" % i)).write_bytes(data)
    return True


def main() -> None:
    job = sys.argv[1]
    out = Path(sys.argv[2])
    n = int(sys.argv[3]) if len(sys.argv) > 3 else 64
    out.mkdir(parents=True, exist_ok=True)
    with concurrent.futures.ThreadPoolExecutor(max_workers=8) as ex:
        ok = list(ex.map(lambda i: fetch(job, i, out), range(n)))
    print("%s: %d of %d" % (out.name, sum(ok), n))


if __name__ == "__main__":
    main()
