#!/usr/bin/env python3
"""Run 25 lane C: before / after stills of a Trials room without Godot (the three layers composed as the game's IntroBackdrop shows them).
Row 1 = Run 24 (<layer>_r24.png), row 2 = now, at the room's left, middle and right camera; 1x, or --2x.

    python tools/r25/c_shots.py <room>|all [--out proofs/r25/c/stills] [--2x] [--cams=0,440,880]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
TR = ROOT / "art" / "arenas" / "trials"


def compose(rid: str, suffix: str, rw: int, cam_x: int) -> Image.Image:
    out = Image.new("RGBA", (640, 360), (18, 18, 26, 255))
    span = max(1, rw - 640)
    k = min(max(cam_x / span, 0.0), 1.0)
    for layer in ("far", "mid", "play"):
        p = TR / rid / f"{layer}{suffix}.png"
        if not p.exists():
            p = TR / rid / f"{layer}.png"
        im = Image.open(p).convert("RGBA")
        if layer == "play":
            out.alpha_composite(im.crop((cam_x, 0, cam_x + 640, 360)), (0, 0))
        else:
            px = round(cam_x - k * (im.width - 640))
            canvas = Image.new("RGBA", (640, 360), (0, 0, 0, 0))
            canvas.alpha_composite(im, (px - cam_x, 0)) if px - cam_x > -im.width else None
            out.alpha_composite(canvas, (0, 0))
    return out


def sheet(rid: str, out_dir: Path, x2: bool, cams: list[int] | None = None) -> Path:
    rooms = {r["id"]: r for r in json.loads((ROOT / "data" / "trials.json").read_text(encoding="utf-8"))["rooms"]}
    rw = int(rooms[rid]["width"])
    cams = cams or [0, (rw - 640) // 2, rw - 640]
    sh = Image.new("RGB", (640 * len(cams), 360 * 2 + 16), (0, 0, 0))
    d = ImageDraw.Draw(sh)
    for row, suf in enumerate(("_r24", "")):
        for i, cx in enumerate(cams):
            sh.paste(compose(rid, suf, rw, cx).convert("RGB"), (640 * i, row * (360 + 16)))
    d.text((4, 362), f"{rid}: above Run 24, below Run 25 (cams {cams})", fill=(255, 255, 255))
    if x2:
        sh = sh.resize((sh.width * 2, sh.height * 2), Image.NEAREST)
    out_dir.mkdir(parents=True, exist_ok=True)
    p = out_dir / f"{rid}_before_after.png"
    sh.save(p)
    return p


def main() -> None:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    out = ROOT / "proofs" / "r25" / "c" / "stills"
    cams = None
    for a in sys.argv[1:]:
        if a.startswith("--out="):
            out = ROOT / a.split("=", 1)[1]
        if a.startswith("--cams="):
            cams = [int(v) for v in a.split("=", 1)[1].split(",")]
    rooms = ["yard", "gallery", "cistern", "loft", "chapel", "processional"] if not args or args[0] == "all" else args
    for r in rooms:
        print(sheet(r, out, "--2x" in sys.argv, cams))


if __name__ == "__main__":
    main()
