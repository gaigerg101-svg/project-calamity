"""Run 57 lane D: per-tick strips of an in-game look_d film, one block per pose, every tick a cell at 1x (a crop of the 640x360 shot), the tick
and the drawing index under it, a yellow frame on a tick whose drawing changed. Read the strip, not a GIF.
python tools/r57d/strip57.py <film dir> <out png> [--crop=x,y,w,h] [--wrap=20] [--poses=a,b] [--scale=1]"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageDraw


def main() -> None:
    d = Path(sys.argv[1])
    out = Path(sys.argv[2])
    opt = {a[2:].split("=")[0]: a.split("=", 1)[1] for a in sys.argv[3:] if a.startswith("--")}
    x, y, w, h = (int(v) for v in opt.get("crop", "130,120,280,210").split(","))
    wrap = int(opt.get("wrap", "20"))
    scale = int(opt.get("scale", "1"))
    want = opt.get("poses", "")
    rows = [ln.split() for ln in (d / "states.txt").read_text().splitlines() if ln.strip()]
    groups: dict[str, list[tuple[int, int]]] = {}
    for r in rows:
        if want and r[1] not in want.split(","):
            continue
        groups.setdefault(r[1], []).append((int(r[0]), int(r[2])))
    lines = sum((len(v) + wrap - 1) // wrap for v in groups.values())
    W = wrap * (w + 2) + 2
    H = lines * (h + 12) + 14 * len(groups) + 4
    g = Image.new("RGB", (W, H), (30, 28, 36))
    dr = ImageDraw.Draw(g)
    yy = 2
    for pose, ticks in groups.items():
        dr.text((4, yy), f"{pose}: {len(ticks)} ticks", fill=(240, 230, 120))
        yy += 14
        prev = None
        for i, (t, fr) in enumerate(ticks):
            if i and i % wrap == 0:
                yy += h + 12
            p = d / f"tick_{t:04d}.png"
            cx = 2 + (i % wrap) * (w + 2)
            if p.exists():
                g.paste(Image.open(p).convert("RGB").crop((x, y, x + w, y + h)), (cx, yy))
            if prev is not None and fr != prev:
                dr.rectangle([cx - 1, yy - 1, cx + w, yy + h], outline=(230, 210, 60))
            dr.text((cx + 2, yy + h), f"{t} d{fr}", fill=(200, 200, 200))
            prev = fr
        yy += h + 12
    if scale > 1:
        g = g.resize((g.width * scale, g.height * scale), Image.NEAREST)
    out.parent.mkdir(parents=True, exist_ok=True)
    g.save(out)
    print("strip", out, g.size)


if __name__ == "__main__":
    main()
