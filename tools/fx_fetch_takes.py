#!/usr/bin/env python3
"""fx_fetch_takes: Run 06 lane B. Fetch PixelLab animations BY NAME from a saved get_character listing into assets/wip/hero_pl_b/takes/<name>/fNN.png.

    python -I tools/fx_fetch_takes.py <listing.txt> NAME [NAME ...]

Takes with fewer than 9 frames (still running) are reported and not kept. Only the east direction is fetched (all lane B takes are east only).
"""
from __future__ import annotations

import re
import sys
import urllib.error
import urllib.request
from pathlib import Path

OUT = Path(__file__).resolve().parents[1] / "assets" / "wip" / "hero_pl_b" / "takes"


def main() -> int:
    listing = Path(sys.argv[1])
    urls: dict[str, str] = {}
    cur = ""
    for ln in listing.read_text(encoding="utf-8", errors="replace").splitlines():
        m = re.match(r"^  (\S+) \u2014 ", ln)
        if m:
            cur = m.group(1)
        m = re.match(r"^    east: (\S+) \(i=", ln)
        if m and cur:
            urls[cur] = m.group(1)
    bad = 0
    for n in sys.argv[2:]:
        if n not in urls:
            print("not in listing:", n)
            bad += 1
            continue
        d = OUT / n
        got: list[tuple[int, bytes]] = []
        for i in range(12):
            try:
                req = urllib.request.Request(urls[n].replace("{i}", str(i)), headers={"User-Agent": "curl/8.0"})
                got.append((i, urllib.request.urlopen(req, timeout=30).read()))
            except urllib.error.HTTPError as e:
                if e.code in (403, 404):
                    break
                raise
        if len(got) < 9:
            print(f"{n}: only {len(got)} frames (not done yet)")
            bad += 1
            continue
        d.mkdir(parents=True, exist_ok=True)
        for i, data in got:
            (d / f"f{i:02d}.png").write_bytes(data)
        print(f"{n}: {len(got)} frames -> {d}")
    return 1 if bad else 0


if __name__ == "__main__":
    raise SystemExit(main())
