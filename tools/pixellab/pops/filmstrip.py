#!/usr/bin/env python3
"""filmstrip: every tick of a pop_probe tape as the body was drawn (hero-local, facing right), before and after, 3x (Run 10 lane A).

    python -I tools/pixellab/pops/filmstrip.py out.png <before dir> <after dir> scenario:first-last [scenario:first-last ...]
Each tick is a cell around the hero's origin (red cross = his position, green dot = body centroid); a tick whose centroid jumped more than 6 px
from the tick before gets a red frame. Rows: per scenario, BEFORE then AFTER.
"""
from __future__ import annotations

import json
import math
import sys
from functools import lru_cache
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[3]
STRIPS = ROOT / "assets" / "approved" / "hero_pl"
CLIPS = ROOT / "data" / "anim" / "hero_pl"
LAYERS = json.loads((CLIPS / "layers.json").read_text(encoding="utf-8")).get("clips", {})
W, H, OX, OY, K = 80, 66, 40, 60, 3


@lru_cache(maxsize=None)
def strip(path: str) -> Image.Image:
    return Image.open(path).convert("RGBA")


def frame(sprite: str, anim: str, fr: int) -> Image.Image | None:
    if sprite == "BodyLegs":
        key = "jump_rise_legs" if anim == "hold_apex" else f"{anim}_legs"
        if anim == "hold_apex":
            fr = len(LAYERS[key]["drawings"]) - 1
        if key not in LAYERS:
            return None
        cw, ch = LAYERS[key]["cell"]
        return strip(str(STRIPS / "layers" / f"{key}.png")).crop((fr * cw, 0, (fr + 1) * cw, ch))
    if anim.startswith("U_") and "@" not in anim:
        key = f"{anim[2:]}_up"
        if key not in LAYERS:
            return None
        cw, ch = LAYERS[key]["cell"]
        return strip(str(STRIPS / "layers" / f"{key}.png")).crop((fr * cw, 0, (fr + 1) * cw, ch))
    if anim == "hold_apex":
        anim = "jump_rise"
        fr = len(json.loads((CLIPS / "jump_rise.json").read_text(encoding="utf-8"))["holds"]) - 1
    p = CLIPS / f"{anim}.json"
    if not p.exists():
        return None
    cw, ch = json.loads(p.read_text(encoding="utf-8"))["cell"]
    return strip(str(STRIPS / f"{anim}.png")).crop((fr * cw, 0, (fr + 1) * cw, ch))


def cell(row: dict, pop: bool) -> Image.Image:
    c = Image.new("RGBA", (W, H), (70, 72, 88, 255))
    for name, anim, fr, x0, y0 in row.get("draw", []):
        f = frame(name, anim, int(fr))
        if f is not None:
            c.paste(f, (int(OX + x0), int(OY + y0)), f)
    c = c.resize((W * K, H * K), Image.NEAREST)
    d = ImageDraw.Draw(c)
    d.line([(OX * K - 6, OY * K), (OX * K + 6, OY * K)], fill=(255, 70, 70, 255))
    d.line([(OX * K, OY * K - 6), (OX * K, OY * K + 6)], fill=(255, 70, 70, 255))
    cx, cy = (OX + row["cx"]) * K, (OY + row["cy"]) * K
    d.ellipse([cx - 3, cy - 3, cx + 3, cy + 3], fill=(80, 255, 120, 255))
    if pop:
        d.rectangle([0, 0, W * K - 1, H * K - 1], outline=(255, 40, 40, 255), width=3)
    d.text((3, 2), f"{row['f']} {row['anim']}:{row['fr']}", fill=(255, 255, 255, 255))
    return c


def main() -> int:
    out, bdir, adir = Path(sys.argv[1]), Path(sys.argv[2]), Path(sys.argv[3])
    rows_img = []
    for spec in sys.argv[4:]:
        name, _, rng = spec.partition(":")
        a, b = (int(v) for v in rng.split("-"))
        for lab, d in (("BEFORE", bdir), ("AFTER", adir)):
            rows = json.loads((d / f"{name}.json").read_text(encoding="utf-8"))["rows"]
            byf = {r["f"]: r for r in rows}
            cells = []
            for f in range(a, b + 1):
                if f not in byf:
                    continue
                r, p = byf[f], byf.get(f - 1)
                pop = p is not None and math.hypot(r["cx"] - p["cx"], r["cy"] - p["cy"]) > 6.0
                cells.append(cell(r, pop))
            rows_img.append((f"{name} {lab} ticks {a}-{b}", cells))
    cw, ch = W * K + 2, H * K + 16
    img = Image.new("RGBA", (max(len(c) for _, c in rows_img) * cw + 4, len(rows_img) * ch + 4), (24, 24, 30, 255))
    d = ImageDraw.Draw(img)
    for i, (lab, cells) in enumerate(rows_img):
        d.text((4, i * ch + 2), lab, fill=(255, 230, 120, 255))
        for j, c in enumerate(cells):
            img.paste(c, (2 + j * cw, i * ch + 14))
    img.save(out)
    print(out, img.size)
    return 0


if __name__ == "__main__":
    sys.exit(main())
