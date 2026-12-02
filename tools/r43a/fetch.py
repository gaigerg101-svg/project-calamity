#!/usr/bin/env python3
"""Run 43 lane A: download every candidate of PixelLab jobs and lay them on one labelled 3x sheet.
  python tools/r43a/fetch.py <name>=<job_id>[:n] ...     (n = candidates, default 4; no auth needed for the download urls)
Writes assets/wip/r43a/cand/<name>_<i>.png (native) and proofs/r43/a/work/sheet_<name>.png (3x nearest, index drawn at the corner).
"""
from __future__ import annotations

import sys
import urllib.request
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
CAND = ROOT / "assets" / "wip" / "r43a" / "cand"
WORK = ROOT / "proofs" / "r43" / "a" / "work"


def get(job: str, i: int) -> bytes:
    url = "https://api.pixellab.ai/mcp/images/%s/download?index=%d" % (job, i)
    with urllib.request.urlopen(url, timeout=40) as r:
        return r.read()


def main() -> int:
    CAND.mkdir(parents=True, exist_ok=True)
    WORK.mkdir(parents=True, exist_ok=True)
    for arg in sys.argv[1:]:
        name, rest = arg.split("=", 1)
        job, _, n = rest.partition(":")
        n_i = int(n) if n else 4
        ims = []
        for i in range(n_i):
            p = CAND / ("%s_%d.png" % (name, i))
            try:
                p.write_bytes(get(job, i))
            except Exception as e:  # noqa: BLE001
                print("  %s_%d failed: %s" % (name, i, e))
                continue
            ims.append(Image.open(p).convert("RGBA"))
        if not ims:
            continue
        w, h = ims[0].size
        cols = min(len(ims), max(1, 1800 // (w * 3 + 6)))
        rows = (len(ims) + cols - 1) // cols
        sheet = Image.new("RGBA", (cols * (w * 3 + 6), rows * (h * 3 + 6)), (40, 40, 40, 255))
        d = ImageDraw.Draw(sheet)
        for i, im in enumerate(ims):
            x, y = (i % cols) * (w * 3 + 6), (i // cols) * (h * 3 + 6)
            sheet.alpha_composite(im.resize((w * 3, h * 3), Image.NEAREST), (x, y))
            d.rectangle([x, y, x + 20, y + 14], fill=(0, 0, 0, 255))
            d.text((x + 4, y + 2), str(i), fill=(255, 255, 0, 255))
        out = WORK / ("sheet_%s.png" % name)
        sheet.convert("RGB").save(out)
        print("%s: %d candidates -> %s" % (name, len(ims), out))
    return 0


if __name__ == "__main__":
    sys.exit(main())
