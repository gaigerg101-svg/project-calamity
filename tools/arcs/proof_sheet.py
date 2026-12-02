#!/usr/bin/env python3
"""Contact sheets for the arc/finisher sheets (proof images only, not game assets; integer x3 for viewing).

  python tools/arcs/proof_sheet.py ID [--row ANGLE] [--out FILE] [--zoom 3]      frames of one angle row side by side
  python tools/arcs/proof_sheet.py ID --angles [--frame N] [--out FILE]          every angle row at one frame
"""
from __future__ import annotations
import argparse, json, sys
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
BG = (22, 20, 30, 255)


def load(gid: str):
    d = ROOT / "assets" / "wip" / "fx" / gid
    meta = json.loads((d / f"{gid}.json").read_text(encoding="utf-8"))
    px = dict(meta["meta"]["pixelfx"]); px["_rects"] = [f["frame"] for f in meta["frames"]]
    return Image.open(d / f"{gid}.png").convert("RGBA"), px


def cell_of(img, px, row, f):
    r = px["_rects"][row * px["frames"] + f]
    return img.crop((r["x"], r["y"], r["x"] + r["w"], r["y"] + r["h"]))


def paste_cell(canvas: Image.Image, cell: Image.Image, x: int, y: int, zoom: int, pivot):
    c = cell.resize((cell.width * zoom, cell.height * zoom), Image.NEAREST)
    canvas.alpha_composite(c, (x, y))


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("id")
    ap.add_argument("--row", type=int, default=0, help="angle (degrees) of the row to show")
    ap.add_argument("--angles", action="store_true")
    ap.add_argument("--frame", type=int, default=-1)
    ap.add_argument("--out")
    ap.add_argument("--zoom", type=int, default=3)
    ap.add_argument("--cols", type=int, default=0)
    a = ap.parse_args()
    img, px = load(a.id)
    cw, ch = px["frameSize"]; n = px["frames"]; angles = px["angles"]
    z = a.zoom
    if a.angles:
        f = a.frame if a.frame >= 0 else hit_frame(px, n)
        cols = 5
        rows = (len(angles) + cols - 1) // cols
        W, H = cols * (cw * z + 6) + 6, rows * (ch * z + 6) + 6
        cv = Image.new("RGBA", (W, H), BG)
        for i, ang in enumerate(angles):
            cell = cell_of(img, px, i, f)
            x, y = 6 + (i % cols) * (cw * z + 6), 6 + (i // cols) * (ch * z + 6)
            paste_cell(cv, cell, x, y, z, px["pivot"])
            mark(cv, x + px["pivot"][0] * z, y + px["pivot"][1] * z, z)
        out = a.out or str(ROOT / "proofs" / "r5" / "arcs" / f"{a.id}_angles.png")
    else:
        ri = angles.index(a.row) if a.row in angles else 0
        cols = a.cols or min(n, 8)
        rows = (n + cols - 1) // cols
        W, H = cols * (cw * z + 4) + 4, rows * (ch * z + 4) + 4
        cv = Image.new("RGBA", (W, H), BG)
        for f in range(n):
            cell = cell_of(img, px, ri, f)
            x, y = 4 + (f % cols) * (cw * z + 4), 4 + (f // cols) * (ch * z + 4)
            paste_cell(cv, cell, x, y, z, px["pivot"])
            mark(cv, x + px["pivot"][0] * z, y + px["pivot"][1] * z, z)
        out = a.out or str(ROOT / "proofs" / "r5" / "arcs" / f"{a.id}_strip.png")
    Path(out).parent.mkdir(parents=True, exist_ok=True)
    cv.convert("RGB").save(out)
    print(out, cv.size)
    return 0


def hit_frame(px, n):
    act = px.get("act") or {}
    hits = act.get("hits") or []
    if hits:
        return min(n - 1, max(0, round(float(hits[0]["t"]) * px["fps"])))
    return min(n - 1, 2)


def mark(cv, x, y, z):
    # a 1-px green dot (proof only) at the pivot
    cv.putpixel((int(x), int(y)), (60, 255, 90, 255))


if __name__ == "__main__":
    sys.exit(main())
