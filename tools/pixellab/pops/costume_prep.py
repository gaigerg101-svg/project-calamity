#!/usr/bin/env python3
"""costume_prep: crops hero clip drawings to 64x64 cells (body centred) for a PixelLab outfit transfer, and writes the batch list (Run 10 lane A).

    python -I tools/pixellab/pops/costume_prep.py <batch> clip:i,j,.. [clip:..]
writes assets/wip/hero_pixellab/r10/costume/<batch>/in_NN.png + batch.json ({items: [{clip, i, ox, oy}]}, ox/oy = crop origin in the clip cell)
and prints a JSON list of data: URLs (frames) and the reference (the idle key drawing d0) for transfer_outfit.
"""
from __future__ import annotations

import base64
import io
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import clip_measure as cm  # noqa: E402

OUT = cm.ROOT / "assets" / "wip" / "hero_pixellab" / "r10" / "costume"
S = 64


def data_url(img: Image.Image) -> str:
    b = io.BytesIO()
    img.save(b, "PNG")
    return "data:image/png;base64," + base64.b64encode(b.getvalue()).decode()


def main() -> int:
    batch = sys.argv[1]
    d = OUT / batch
    d.mkdir(parents=True, exist_ok=True)
    items = []
    urls = []
    for spec in sys.argv[2:]:
        clip, _, idx = spec.partition(":")
        frs, info = cm.drawings(clip)
        ids = [int(v) for v in idx.split(",")] if idx else list(range(len(frs)))
        for i in ids:
            f = frs[i]
            ys, xs = np.nonzero(f[..., 3] > 127)
            cx = (xs.min() + xs.max() + 1) // 2
            by = ys.max()
            ox = int(cx - S // 2)
            oy = int(by + 4 - S)  # feet 4 px above the cell bottom
            cell = Image.new("RGBA", (S, S), (0, 0, 0, 0))
            src = Image.fromarray(f)
            cell.paste(src, (-ox, -oy))
            p = d / f"in_{len(items):02d}.png"
            cell.save(p)
            items.append({"clip": clip, "i": i, "ox": ox, "oy": oy, "file": p.name})
            urls.append(data_url(cell))
    (d / "batch.json").write_text(json.dumps({"items": items}, indent=1), encoding="utf-8")
    idle = Image.open(cm.STRIPS / "idle.png").convert("RGBA").crop((0, 0, 64, 64))
    (d / "urls.json").write_text(json.dumps({"frames": urls, "reference": data_url(idle)}), encoding="utf-8")
    print(f"{len(items)} frames -> {d}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
