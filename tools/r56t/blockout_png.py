#!/usr/bin/env python3
"""Run 56 lane T: the Mill Yard's grey blockout as ONE picture at 1x (6880 x 360) for lanes B, P and A, read straight from
rooms/story/spaces/training56.tscn (every ColorRect at its node's world place, the visible ones only, z order kept roughly), with the
lesson zones' names and x along the top. A second file cuts it in 640 px screens on a sheet (for a quick look).

  python tools/r56t/blockout_png.py [--out=proofs/r56/t/millyard]
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
SCENE = ROOT / "rooms" / "story" / "spaces" / "training56.tscn"


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    out = ROOT / args.get("out", "proofs/r56/t/millyard")
    out.mkdir(parents=True, exist_ok=True)
    text = SCENE.read_text(encoding="utf-8")
    blocks = re.split(r"\n(?=\[node )", text)
    pos: dict[str, tuple[float, float]] = {".": (0.0, 0.0)}
    rects: list[tuple[int, tuple[float, float, float, float], tuple[int, int, int]]] = []
    zones: list[tuple[float, float, str]] = []
    room_w = 6880
    for b in blocks:
        m = re.match(r'\[node name="([^"]+)" type="([^"]+)"(?: parent="([^"]+)")?', b)
        if not m:
            continue
        name, typ, parent = m.group(1), m.group(2), m.group(3)
        path = "." if parent is None else (name if parent == "." else f"{parent}/{name}")
        rw = re.search(r"room_w = (\d+)", b)
        if parent is None and rw:
            room_w = int(rw.group(1))
        ppos = pos.get(parent or ".", (0.0, 0.0)) if parent is not None else (0.0, 0.0)
        pm = re.search(r"\nposition = Vector2\(([-\d.]+), ([-\d.]+)\)", b)
        here = (ppos[0] + float(pm.group(1)), ppos[1] + float(pm.group(2))) if pm else ppos
        pos[path] = here
        if parent == "Zones":
            x1 = re.search(r"metadata/x1 = ([-\d.]+)", b)
            what = re.search(r'metadata/what = "([^"]*)"', b)
            zones.append((here[0], float(x1.group(1)) if x1 else here[0], what.group(1) if what else ""))
        if typ == "ColorRect" and "visible = false" not in b and "BlockoutSky" not in (parent or ""):
            o = [float(re.search(rf"offset_{k} = ([-\d.]+)", b).group(1)) for k in ("left", "top", "right", "bottom")]
            c = re.search(r"color = Color\(([-\d.]+), ([-\d.]+), ([-\d.]+)", b)
            col = tuple(int(round(float(c.group(i)) * 255)) for i in (1, 2, 3)) if c else (128, 128, 128)
            z = int(re.search(r"z_index = (-?\d+)", b).group(1)) if "z_index" in b else 0
            rects.append((z, (ppos[0] + o[0], ppos[1] + o[1], ppos[0] + o[2], ppos[1] + o[3]), col))
    im = Image.new("RGB", (room_w, 360), (0x3a, 0x35, 0x50))
    d = ImageDraw.Draw(im)
    for z, (x0, y0, x1, y1), col in sorted(rects, key=lambda r: r[0]):
        d.rectangle([int(x0), int(y0), int(x1) - 1, int(y1) - 1], fill=col)
    for x0, x1, what in zones:
        d.line([(int(x0), 0), (int(x0), 12)], fill=(220, 210, 180))
        d.text((int(x0) + 3, 2), f"{int(x0)} {what}", fill=(220, 210, 180))
    im.save(out / "millyard_blockout_1x.png")
    screens = [im.crop((x, 0, x + 640, 360)) for x in range(0, room_w, 640)]
    cols = 3
    rows = (len(screens) + cols - 1) // cols
    sheet = Image.new("RGB", (640 * cols, 360 * rows), (0, 0, 0))
    for i, s in enumerate(screens):
        sheet.paste(s, ((i % cols) * 640, (i // cols) * 360))
    sheet.save(out / "millyard_blockout_screens.png")
    print(f"{out / 'millyard_blockout_1x.png'} ({room_w}x360, {len(rects)} greys); {out / 'millyard_blockout_screens.png'}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
