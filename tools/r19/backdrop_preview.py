#!/usr/bin/env python3
"""Run 19 lane C: a still of a lane B CinemaBackdrop folder as game/story/cinema_backdrop.gd draws it (same formula), for looking.
    python tools/r19/backdrop_preview.py <folder> <cam_x> <cam_y> <out.png> [t] [rise]"""
import json
import sys
from pathlib import Path

from PIL import Image


def draw(folder: Path, cam: tuple, t: int = 0, rise: float = 0.0, w: int = 640, h: int = 360) -> Image.Image:
    conf = {}
    lj = folder / "layers.json"
    if lj.exists():
        for L in json.loads(lj.read_text(encoding="utf-8")).get("layers", []):
            conf[L["file"]] = L
    out = Image.new("RGBA", (w, h), (0, 0, 0, 255))
    for i, f in enumerate(sorted(p.name for p in folder.glob("*.png"))):
        tex = Image.open(folder / f).convert("RGBA")
        c = conf.get(f, {})
        par = float(c.get("parallax", 0.1 + 0.2 * i))
        x = float(c.get("x", 0.0)) - cam[0] * par + w * 0.5 * par + float(c.get("drift", 0.0)) * t
        y = float(c.get("y", 0.0)) - cam[1] * par + h * 0.5 * par - float(c.get("rise", 0.0)) * rise
        x, y = round(x), round(y)
        if c.get("tile_x", True):
            tw = tex.width
            xx = (x % tw) - tw
            while xx < w:
                out.alpha_composite(tex, (int(xx), int(y))) if -tex.height < y < h else None
                xx += tw
        else:
            out.alpha_composite(tex, (int(x), int(y)))
    return out


if __name__ == "__main__":
    a = sys.argv
    im = draw(Path(a[1]), (float(a[2]), float(a[3])), int(a[5]) if len(a) > 5 else 0, float(a[6]) if len(a) > 6 else 0.0)
    im.save(a[4])
