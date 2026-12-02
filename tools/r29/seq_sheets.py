"""Run 29 (lead): the whole-sequence critic's input. From a walk's stills (2 fps: `walkthrough.py --lean=1 --still_ticks=30`), one
contact sheet per scene in play order, from the name to the Hall's door (the Desire fight is never shown: GG, 17 Nov 10:55).

  python tools/r29/seq_sheets.py <walk dir> <out dir> [--per=12] [--hall=1]

Scenes: the still's context with the forest screens merged (forest_s0..s6 -> forest) and the "_open" rooms folded into their room.
Stops at the first finale_* still after keeping --hall of them (the Hall's arrival). Writes <out>/NN_<scene>.png (3 columns, 1x tiles,
a 1 px gap, the time under each) and <out>/scenes.json.
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

from PIL import Image, ImageDraw


def scene_of(ctx: str) -> str:
    ctx = re.sub(r"_open$", "", ctx)
    if re.fullmatch(r"forest_s\d+", ctx):
        return "forest"
    return ctx


def main(argv: list[str]) -> int:
    pos = [a for a in argv if not a.startswith("--")]
    opts = dict(a[2:].split("=", 1) for a in argv if a.startswith("--") and "=" in a)
    walk, out = Path(pos[0]), Path(pos[1])
    per, hall_keep = int(opts.get("per", 12)), int(opts.get("hall", 1))
    out.mkdir(parents=True, exist_ok=True)
    stills = sorted((walk / "stills").glob("*.jpg")) + sorted((walk / "stills").glob("*.png"))
    stills.sort(key=lambda p: int(p.name.split("_", 1)[0]))
    groups: list[tuple[str, list[Path]]] = []
    hall_n = 0
    for p in stills:
        ctx = p.stem.split("_", 1)[1]
        if ctx.startswith("title_title"):
            continue
        if ctx.startswith("finale"):
            if hall_n >= hall_keep:
                break
            hall_n += 1
            ctx = "hall_arrival"
        sc = scene_of(ctx)
        if not groups or groups[-1][0] != sc:
            groups.append((sc, []))
        groups[-1][1].append(p)
    index = []
    for i, (sc, ps) in enumerate(groups):
        step = max(1, len(ps) // per)
        pick = ps[::step][:per]
        cols = min(3, len(pick))
        rows = (len(pick) + cols - 1) // cols
        sheet = Image.new("RGB", (cols * 641 - 1, rows * 373), (20, 20, 24))
        d = ImageDraw.Draw(sheet)
        for k, p in enumerate(pick):
            im = Image.open(p).convert("RGB")
            x, y = (k % cols) * 641, (k // cols) * 373
            sheet.paste(im, (x, y))
            tick = int(p.name.split("_", 1)[0])
            secs = tick / 60.0 if tick > 2000 else float(tick)
            d.text((x + 4, y + 361), f"{sc} {secs:.1f}s", fill=(200, 200, 200))
        name = f"{i:02d}_{sc}.png"
        sheet.save(out / name)
        index.append({"n": i, "scene": sc, "sheet": name, "frames": len(ps), "shown": len(pick)})
    (out / "scenes.json").write_text(json.dumps(index, indent=1), encoding="utf-8")
    print(f"R29 SEQ SHEETS {len(index)} scenes -> {out}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
