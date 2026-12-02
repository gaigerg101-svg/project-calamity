#!/usr/bin/env python3
"""Run 26 lane C: offline before/after previews of a room's pictures (no lights, no actors): Run 25 (top) over the R26 ROOM POLISH take
(bottom), at the four GG-frame camera stops, 2x. A quick look before a GG frames set; the judge sees only GG frames.
    python tools/r26/c_preview.py <room> [...]   -> proofs/r26/c/preview_<room>.png
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
TR = ROOT / "art" / "arenas" / "trials"


def layer(room: str, name: str, r26: bool) -> Image.Image:
    p = TR / room / f"{name}_r26.png"
    if not (r26 and p.exists()):
        p = TR / room / f"{name}.png"
    return Image.open(p).convert("RGBA")


def view(room: str, r26: bool, cam: int, rw: int) -> Image.Image:
    out = Image.new("RGBA", (640, 360), (0, 0, 0, 255))
    for nm in ("far", "mid", "play"):
        im = layer(room, nm, r26)
        shift = cam if nm == "play" else cam * (im.width - 640) / max(1, rw - 640)
        out.alpha_composite(im, (-int(round(shift)), 0))
    return out


def main() -> None:
    rooms = sys.argv[1:]
    data = json.loads((ROOT / "data" / "trials.json").read_text(encoding="utf-8"))
    for room in rooms:
        rd = next(r for r in data["rooms"] if r["id"] == room)
        rw = int(rd["width"])
        cams = [0, (rw - 640) // 3, 2 * (rw - 640) // 3, rw - 640]
        S = Image.new("RGB", (640 * 4, 720), (0, 0, 0))
        for i, cam in enumerate(cams):
            S.paste(view(room, False, cam, rw).convert("RGB"), (i * 640, 0))
            S.paste(view(room, True, cam, rw).convert("RGB"), (i * 640, 360))
        out = ROOT / "proofs" / "r26" / "c" / f"preview_{room}.png"
        out.parent.mkdir(parents=True, exist_ok=True)
        S.save(out)
        print("wrote", out)


if __name__ == "__main__":
    main()
