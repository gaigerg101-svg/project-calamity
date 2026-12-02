#!/usr/bin/env python3
"""Run 20 lane B: put the rig-baked REAR AND SCREECH (tools/r20/b_rear.py + tools/rig/rig_bake.py) into Desire's look C sheet as cells
861-866 (lane B's range this run; lane C appends at >= 900) and re-time `m_strike` (the monster's shared cast strike: the Cloister's
needles, spit, shriek, eruption, walls play it through the form lock) on them. Re-runnable on any desire.png (the lead re-runs it after
merging another lane's sheet): it grows the sheet (and the glow sheet, blank cells) to fit, pastes the cells on the shared anchor, writes
the frame entries and the clip.

python tools/r20/b_pack_rear.py
"""
from __future__ import annotations

import json
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
D = ROOT / "assets/bosses/desire_r15"
SRC = D / "src_r20b/rear"
FIRST = 861
NAMES = ["r20b_rear_gather", "r20b_rear_up", "r20b_rear_apex", "r20b_rear_thrust", "r20b_rear_settle", "r20b_rear_recover"]
# the strike from the moment its shots leave: up into the screech (4), the apex (5), the thrust (7), the slam (6), back (4), crouch (4)
STRIKE = [862] * 4 + [863] * 5 + [864] * 7 + [865] * 6 + [866] * 4 + [753] * 4


def main() -> None:
    m = json.loads((D / "desire.json").read_text(encoding="utf-8"))
    cw, ch = m["cell"]
    cols = m["atlas_cols"]
    need_rows = (FIRST + len(NAMES) + cols - 1) // cols
    for name in ["desire.png", "desire_glow.png"]:
        im = Image.open(D / name).convert("RGBA")
        if im.height < need_rows * ch:
            big = Image.new("RGBA", (im.width, need_rows * ch), (0, 0, 0, 0))
            big.alpha_composite(im, (0, 0))
            im = big
        for i in range(len(NAMES)):
            f = FIRST + i
            x, y = (f % cols) * cw, (f // cols) * ch
            im.paste(Image.new("RGBA", (cw, ch), (0, 0, 0, 0)), (x, y))
            if name == "desire.png":
                cell = Image.open(SRC / f"rig_{i:02d}.png").convert("RGBA")
                assert cell.size == (cw, ch), cell.size  # the rig source is the look C crawl cell itself (f721): same anchor
                im.alpha_composite(cell, (x, y))
        im.save(D / name)
    frames = m["frames"]
    names = m["frame_names"]
    while len(frames) < FIRST + len(NAMES):
        frames.append(None)
        names.append("")
    for i, n in enumerate(NAMES):
        f = FIRST + i
        frames[f] = {"filename": n, "frame": {"x": (f % cols) * cw, "y": (f // cols) * ch, "w": cw, "h": ch}}
        names[f] = n
    m["sheet"] = [m["sheet"][0], max(m["sheet"][1], need_rows * ch)]
    a = m["animations"]["m_strike"]
    a["tick_to_frame"] = STRIKE
    a["ticks"] = len(STRIKE)
    a["count"] = len(set(STRIKE))
    a["first"] = STRIKE[0]
    a["r20b"] = "Run 20 B: the rear and screech (rig of the crawl drawing, tools/r20/b_rear.py), cells 861-866"
    (D / "desire.json").write_text(json.dumps(m, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
    print("cells", FIRST, "-", FIRST + len(NAMES) - 1, "rows", need_rows)


if __name__ == "__main__":
    main()
