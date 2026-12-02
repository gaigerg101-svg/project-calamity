#!/usr/bin/env python3
"""Run 45 W: download every candidate of PixelLab jobs and lay them on one labelled sheet (3x, nearest, index at the corner).
  python tools/r45w/pl_fetch.py <name>=<job_id>[:n] [--bg=RRGGBB] ...
Writes proofs/r45/w/pl/<name>/<name>_<i>.png (native) and proofs/r45/w/pl/sheet_<name>.png. The download urls need no auth."""
from __future__ import annotations

import sys
import urllib.request
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "proofs" / "r45" / "w" / "pl"


def get(job: str, i: int) -> bytes:
    url = "https://api.pixellab.ai/mcp/images/%s/download?index=%d" % (job, i)
    with urllib.request.urlopen(url, timeout=40) as r:
        return r.read()


def main() -> int:
    bg = (24, 38, 52, 255)
    for a in sys.argv[1:]:
        if a.startswith("--bg="):
            h = a[5:]
            bg = (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255)
    for arg in sys.argv[1:]:
        if arg.startswith("--"):
            continue
        name, rest = arg.split("=", 1)
        job, _, n = rest.partition(":")
        n_i = int(n) if n else 4
        d = OUT / name
        d.mkdir(parents=True, exist_ok=True)
        ims: list[Image.Image] = []
        for i in range(n_i):
            p = d / ("%s_%d.png" % (name, i))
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
        sheet = Image.new("RGBA", (cols * (w * 3 + 6), rows * (h * 3 + 6)), bg)
        dr = ImageDraw.Draw(sheet)
        for i, im in enumerate(ims):
            x, y = (i % cols) * (w * 3 + 6), (i // cols) * (h * 3 + 6)
            sheet.alpha_composite(im.resize((w * 3, h * 3), Image.NEAREST), (x, y))
            dr.text((x + 2, y + 1), str(i), fill=(255, 255, 0, 255))
        sheet.save(OUT / ("sheet_%s.png" % name))
        print("  %s: %d candidates %dx%d -> %s" % (name, len(ims), w, h, OUT / ("sheet_%s.png" % name)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
