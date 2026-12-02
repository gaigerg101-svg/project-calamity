#!/usr/bin/env python3
"""Contact sheet ("filmstrip") from captured frames + a Bridge log (kickoff 10.5).

Picks key frames (every state change of the hero, plus every --every frames),
crops a window around the hero, upscales by a whole number with nearest only,
draws the hero's recent path as a 1-px trail (in game pixels, before upscale),
and labels each cell with the frame number and state.

Run:  python tools/filmstrip.py --frames <dir of f########.png> --log <log.json>
        --out proofs/x_filmstrip.png [--every 12] [--max 48] [--crop 192x128] [--scale 2]
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path

from PIL import Image, ImageDraw

VIEW_W, VIEW_H = 640, 360
TRAIL = (255, 214, 64, 255)
LABEL_BG = (12, 10, 16, 255)
LABEL_FG = (240, 236, 228, 255)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--frames", required=True)
    ap.add_argument("--log", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--actor", default="Hero")
    ap.add_argument("--every", type=int, default=12)
    ap.add_argument("--max", type=int, default=48)
    ap.add_argument("--crop", default="192x128")
    ap.add_argument("--scale", type=int, default=2)
    ap.add_argument("--cols", type=int, default=8)
    ap.add_argument("--from-frame", type=int, default=0)
    ap.add_argument("--to-frame", type=int, default=10**9)
    a = ap.parse_args()

    rows = json.loads(Path(a.log).read_text(encoding="utf-8"))["rows"]
    pngs = sorted(Path(a.frames).glob("f*.png"))
    # Movie Maker writes one PNG per rendered frame; the Bridge logs one row per tick.
    # With --fixed-fps 60 they line up after the frames rendered before the tape began.
    offset = max(0, len(pngs) - len(rows))
    cw, ch = (int(v) for v in a.crop.split("x"))
    picks: list[int] = []
    last_state = None
    for i, r in enumerate(rows):
        if i < a.from_frame or i > a.to_frame:
            continue
        st = r.get(a.actor, {}).get("state")
        if st != last_state or i % a.every == 0:
            picks.append(i)
        last_state = st
    if len(picks) > a.max:
        step = len(picks) / a.max
        picks = [picks[int(k * step)] for k in range(a.max)]
    cells: list[Image.Image] = []
    for i in picks:
        fi = i + offset
        if fi >= len(pngs):
            break
        frame = Image.open(pngs[fi]).convert("RGBA")
        hero = rows[i].get(a.actor, {})
        cam = rows[i].get("Camera", {"x": hero.get("x", 0), "y": hero.get("y", 0)})
        to_screen = lambda x, y: (x - cam["x"] + VIEW_W / 2, y - cam["y"] + VIEW_H / 2)
        d = ImageDraw.Draw(frame)
        pts = []
        for j in range(max(0, i - 30), i + 1):
            h = rows[j].get(a.actor, {})
            if "x" in h:
                sx, sy = to_screen(h["x"], h["y"] - 24)
                pts.append((round(sx), round(sy)))
        for p in pts:
            d.point(p, fill=TRAIL)
        hx, hy = to_screen(hero.get("x", 0), hero.get("y", 0) - 24)
        x0 = int(min(max(hx - cw / 2, 0), VIEW_W - cw))
        y0 = int(min(max(hy - ch / 2, 0), VIEW_H - ch))
        cell = frame.crop((x0, y0, x0 + cw, y0 + ch)).resize((cw * a.scale, ch * a.scale), Image.NEAREST)
        cd = ImageDraw.Draw(cell)
        label = f"f{i} {hero.get('state', '')}"
        cd.rectangle((0, 0, 6 * len(label) + 4, 11), fill=LABEL_BG)
        cd.text((2, 0), label, fill=LABEL_FG)
        cells.append(cell)
    if not cells:
        raise SystemExit("no cells")
    cols = min(a.cols, len(cells))
    rws = (len(cells) + cols - 1) // cols
    W, H = cells[0].size
    sheet = Image.new("RGBA", (cols * (W + 2) + 2, rws * (H + 2) + 2), (40, 40, 48, 255))
    for k, c in enumerate(cells):
        sheet.paste(c, (2 + (k % cols) * (W + 2), 2 + (k // cols) * (H + 2)))
    Path(a.out).parent.mkdir(parents=True, exist_ok=True)
    sheet.save(a.out)
    print(f"filmstrip: {len(cells)} cells -> {a.out}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
