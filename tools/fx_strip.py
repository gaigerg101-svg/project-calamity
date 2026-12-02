#!/usr/bin/env python3
"""fx_strip: Run 06 lane B. A filmstrip of a sprite sheet (native pixels, integer zoom): N frames spread evenly over the animation, one row per angle,
on a dark floor, with the pivot marked. Proof image only (not a game asset).

    python -I tools/fx_strip.py ID [ID ...] [--n 8] [--zoom 1] [--src wip|approved] [--out DIR] [--cols 8]

Reads assets/<src>/fx/<ID>/<ID>.png + .json (default src: wip). Writes <out>/<ID>_strip.png (default out: proofs/r6/fx).
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]


def strip(gid: str, src: str, n: int, zoom: int, out: Path, cols: int) -> Path:
    d = ROOT / "assets" / src / "fx" / gid
    meta = json.loads((d / f"{gid}.json").read_text(encoding="utf-8"))
    px = meta["meta"]["pixelfx"]
    img = Image.open(d / f"{gid}.png").convert("RGBA")
    rects = [f["frame"] for f in meta["frames"]]
    cw, ch = px["frameSize"]
    frames = int(px["frames"])
    angles = px["angles"]
    pick = sorted({round(i * (frames - 1) / max(1, n - 1)) for i in range(n)}) if frames > 1 else [0]
    # one row per angle (first row only when there are many angles: the middle one)
    rows = [0] if len(angles) > 3 else list(range(len(angles)))
    bg = (30, 28, 42, 255)
    cols = min(cols, len(pick))
    nrows = rows.__len__() * ((len(pick) + cols - 1) // cols)
    pad = 4
    W = cols * (cw * zoom + pad) + pad
    H = nrows * (ch * zoom + pad + 10) + pad
    cv = Image.new("RGBA", (W, H), bg)
    dr = ImageDraw.Draw(cv)
    k = 0
    for r in rows:
        for f in pick:
            rect = rects[r * frames + f]
            cell = img.crop((rect["x"], rect["y"], rect["x"] + rect["w"], rect["y"] + rect["h"]))
            cell = cell.resize((cell.width * zoom, cell.height * zoom), Image.NEAREST)
            x = pad + (k % cols) * (cw * zoom + pad)
            y = pad + (k // cols) * (ch * zoom + pad + 10)
            cv.alpha_composite(cell, (x, y + 10))
            px0, py0 = x + px["pivot"][0] * zoom, y + 10 + px["pivot"][1] * zoom
            dr.rectangle([px0 - 1, py0 - 1, px0 + 1, py0 + 1], outline=(0, 255, 0, 255))
            dr.text((x + 1, y), f"{gid[:16]} f{f} a{angles[r]}", fill=(255, 255, 0, 255))
            k += 1
    out.mkdir(parents=True, exist_ok=True)
    p = out / f"{gid}_strip.png"
    cv.convert("RGB").save(p)
    return p


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("ids", nargs="+")
    ap.add_argument("--n", type=int, default=8)
    ap.add_argument("--zoom", type=int, default=1)
    ap.add_argument("--src", default="wip")
    ap.add_argument("--out", default=str(ROOT / "proofs" / "r6" / "fx"))
    ap.add_argument("--cols", type=int, default=8)
    a = ap.parse_args()
    for gid in a.ids:
        print(strip(gid, a.src, a.n, a.zoom, Path(a.out), a.cols))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
