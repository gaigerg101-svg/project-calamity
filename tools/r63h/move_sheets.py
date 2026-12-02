"""Run 63 H: one contact sheet per boss move from an IN-GAME film (the stage's --film=<dir>: one JPEG per tick) and that run's log (its "_starts").

    python tools/r63h/move_sheets.py <film dir> <stage log> <out dir> [--every=3] [--span=120] [--scale=1]

For the FIRST use of each move: the frames from its start to start + span, every `every` ticks, 8 a row, each frame cropped to 320 x 200 round the
boss's side of the screen centre (the camera keeps the fight in view) at `scale` (1 = 1x game pixels). Writes <out>/<move>.png and prints the paths.
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

from PIL import Image


def main() -> int:
    if len(sys.argv) < 4:
        print(__doc__)
        return 2
    film, log, out = Path(sys.argv[1]), Path(sys.argv[2]), Path(sys.argv[3])
    every, span, scale = 3, 120, 1
    for a in sys.argv[4:]:
        k, _, v = a.partition("=")
        if k == "--every":
            every = int(v)
        elif k == "--span":
            span = int(v)
        elif k == "--scale":
            scale = int(v)
    out.mkdir(parents=True, exist_ok=True)
    text = log.read_text(encoding="utf-8", errors="replace")
    m = re.search(r"R5\dB? BOSS 1 (\{.*\})", text) or re.search(r"R60B BOSS 1 (\{.*\})", text)
    if not m:
        print("no fight line in", log)
        return 1
    starts = json.loads(m.group(1)).get("_starts", [])
    seen: dict[str, int] = {}
    for s in starts:
        mv = str(s.get("move", ""))
        if mv and mv not in seen:
            seen[mv] = int(s.get("start", 0))
    frames = sorted(film.glob("f*.jpg"))
    if not frames:
        print("no frames in", film)
        return 1
    for mv, st in seen.items():
        ticks = list(range(st, st + span, every))
        tiles = []
        for t in ticks:
            p = film / f"f{t:05d}.jpg"
            if p.exists():
                im = Image.open(p).convert("RGB")
                w, h = im.size
                tiles.append(im.crop((w // 2 - 160, h // 2 - 120, w // 2 + 160, h // 2 + 80)))
        if not tiles:
            continue
        cols = 8
        rows = (len(tiles) + cols - 1) // cols
        tw, th = tiles[0].size
        sheet = Image.new("RGB", (cols * tw + (cols - 1) * 2, rows * th + (rows - 1) * 2), (20, 16, 26))
        for i, tl in enumerate(tiles):
            sheet.paste(tl, ((i % cols) * (tw + 2), (i // cols) * (th + 2)))
        if scale != 1:
            sheet = sheet.resize((sheet.width * scale, sheet.height * scale), Image.NEAREST)
        dst = out / f"{mv}.png"
        sheet.save(dst)
        print(f"{mv}: start {st}, {len(tiles)} frames -> {dst}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
