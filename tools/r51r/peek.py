"""Run 51 R: a quick contact sheet of clip drawings (multi-row aware), each cell labelled, scaled x2, on a grey ground with the feet line.
  python tools/r51r/peek.py <out.png> clip:a-b [clip:a-b ...] [--dir=rimefang_r50] [--scale=2]
A clip is looked up in rimefang_r51, rimefang_r50, rimefang_r49, rimefang_r47, rimefang_r46 (first hit) unless --dir names one."""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
DIRS = ["rimefang_r51", "rimefang_r50", "rimefang_r49", "rimefang_r47", "rimefang_r46"]


def find(name: str, only: str = "") -> Path | None:
    for d in ([only] if only else DIRS):
        p = ROOT / "assets/bosses" / d / f"{name}.json"
        if p.exists():
            return p
    return None


def cells(name: str, a: int, b: int, only: str = "") -> list[tuple[str, Image.Image, dict]]:
    p = find(name, only)
    if p is None:
        raise SystemExit(f"no clip {name}")
    d = json.loads(p.read_text(encoding="utf-8"))
    im = Image.open(p.with_suffix(".png")).convert("RGBA")
    cw, ch = d["cell"]
    cols = max(1, im.width // cw)
    out = []
    for f in range(a, min(b, int(d["frames"]) - 1) + 1):
        c = im.crop(((f % cols) * cw, (f // cols) * ch, (f % cols + 1) * cw, (f // cols + 1) * ch))
        out.append((f"{p.parent.name[9:]}/{name} d{f} h{d['holds'][f]}", c, d))
    return out


def main() -> None:
    out = Path(sys.argv[1])
    only = next((a.split("=", 1)[1] for a in sys.argv if a.startswith("--dir=")), "")
    sc = int(next((a.split("=", 1)[1] for a in sys.argv if a.startswith("--scale=")), "2"))
    wrap = int(next((a.split("=", 1)[1] for a in sys.argv if a.startswith("--wrap=")), "8"))
    items = []
    for spec in [a for a in sys.argv[2:] if not a.startswith("--")]:
        nm, rg = spec.split(":")
        a, b = (int(x) for x in rg.split("-"))
        items += cells(nm, a, b, only)
    cw = max(c.width for _, c, _ in items)
    ch = max(c.height for _, c, _ in items)
    rows = (len(items) + wrap - 1) // wrap
    W, H = min(wrap, len(items)) * (cw * sc + 4), rows * (ch * sc + 16)
    sheet = Image.new("RGBA", (W, H), (60, 64, 72, 255))
    dr = ImageDraw.Draw(sheet)
    for k, (lab, c, d) in enumerate(items):
        x, y = (k % wrap) * (cw * sc + 4), (k // wrap) * (ch * sc + 16)
        bg = Image.new("RGBA", c.size, (96, 100, 110, 255))
        gy = int(d.get("ground_y", c.height - 1))
        ImageDraw.Draw(bg).line([(0, gy), (c.width, gy)], fill=(140, 90, 90, 255))
        bg.alpha_composite(c)
        sheet.paste(bg.resize((c.width * sc, c.height * sc), Image.NEAREST), (x, y + 14))
        dr.text((x + 2, y + 1), lab, fill=(255, 255, 255, 255))
    sheet.save(out)
    print(out, sheet.size)


if __name__ == "__main__":
    main()
