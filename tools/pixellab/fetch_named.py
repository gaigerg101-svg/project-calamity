#!/usr/bin/env python3
"""fetch_named: fetch PixelLab animations BY NAME from a saved get_character listing (Run 05 lane A).

    python -I tools/pixellab/fetch_named.py <listing.txt> <takes dir> NAME [NAME ...]

The listing is the text get_character printed (each animation: a name line, then an `east:` URL with {i}). Frames land in <takes dir>/<NAME>/raw/f00.png...
"""
from __future__ import annotations

import re
import sys
import urllib.error
import urllib.request
from pathlib import Path


def main() -> int:
    listing, out = Path(sys.argv[1]), Path(sys.argv[2])
    want = sys.argv[3:]
    lines = listing.read_text(encoding="utf-8", errors="replace").splitlines()
    urls: dict[str, str] = {}
    cur = ""
    for ln in lines:
        m = re.match(r"^  (\S+) — ", ln)
        if m:
            cur = m.group(1)
        m = re.match(r"^    east: (\S+) \(i=", ln)
        if m and cur:
            urls[cur] = m.group(1)
    for n in want:
        key = next((k for k in urls if k == n or k.startswith(n + "_")), None)
        if key is None:
            print("not found:", n)
            continue
        d = out / n / "raw"
        d.mkdir(parents=True, exist_ok=True)
        k = 0
        for i in range(40):
            try:
                req = urllib.request.Request(urls[key].replace("{i}", str(i)), headers={"User-Agent": "curl/8.0"})
                (d / f"f{i:02d}.png").write_bytes(urllib.request.urlopen(req, timeout=30).read())
                k += 1
            except urllib.error.HTTPError as e:
                if e.code in (403, 404):
                    break
                raise
        print(f"{n} ({key}): {k} frames -> {d}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
