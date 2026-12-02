#!/usr/bin/env python3
"""Run 17 lane B (GG, 12 Nov: "double jump while in air should have better animation since it looks off and not right").

  python -I tools/r17b/hero_double_jump.py      then  python tools/paperdoll/sockets_masks.py  (masks + sockets), then a Godot import

What was off: Run 10's flip (assets/approved/hero_pl/double_jump.png) turned him BACK: tuck (0), on his back (90), head down-back (135),
upside down (180), then on his back again (90) and open: the second half rewound the first, so the flip rocked instead of turning over.
The hero's method is frozen (no body rewrites; no new body drawings outside the chain): this keeps Run 10's own PixelLab drawings, already
installed through the chain, and completes the turn with LOSSLESS 180-degree turns of two of them (pixels moved, none made; the same
as RotSprite at 180). Each turned drawing keeps its bounding box centre, so the body does not jump in the cell. Order:
  tuck 0 -> 90 -> 135 -> 180 -> (90 turned: 270) -> (135 turned: 315) -> open; holds 2,2,2,2,2,2,3 (15 ticks, the clip's length).
The original strip and JSON are kept in assets/wip/hero_pixellab/r17/.
"""
from __future__ import annotations

import json
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
WIP = ROOT / "assets" / "wip" / "hero_pixellab" / "r17"
OUT_PNG = ROOT / "assets" / "approved" / "hero_pl" / "double_jump.png"
OUT_JSON = ROOT / "data" / "anim" / "hero_pl" / "double_jump.json"


def turned(cell: Image.Image) -> Image.Image:
    bb = cell.getbbox()
    body = cell.crop(bb).transpose(Image.Transpose.ROTATE_180)
    out = Image.new("RGBA", cell.size, (0, 0, 0, 0))
    out.paste(body, (bb[0], bb[1]))  # same box: the same centre
    return out


def main() -> int:
    src = Image.open(WIP / "double_jump_r10_orig.png").convert("RGBA")
    meta = json.loads((WIP / "double_jump_r10_orig.json").read_text())
    cw, ch = meta["cell"]
    cells = [src.crop((i * cw, 0, i * cw + cw, ch)) for i in range(src.width // cw)]
    d = meta["drawings"]  # 0 tuck, 1 dj_t2 (90), 2 dj_t3 (135), 3 dj_t4 (180), 4 dj_t6 (90 again: the rewind), 5 open
    plan = [(cells[0], d[0], 2), (cells[1], d[1], 2), (cells[2], d[2], 2), (cells[3], d[3], 2),
            (turned(cells[1]), {"name": "r17_flip_270", "src": d[1]["src"] + " (turned 180)"}, 2),
            (turned(cells[2]), {"name": "r17_flip_315", "src": d[2]["src"] + " (turned 180)"}, 2),
            (cells[5], d[5], 3)]
    strip = Image.new("RGBA", (cw * len(plan), ch), (0, 0, 0, 0))
    drawings = []
    for i, (c, info, hold) in enumerate(plan):
        strip.alpha_composite(c, (i * cw, 0))
        e = {k: v for k, v in info.items() if k in ("name", "src", "shift")}
        e["hold"] = hold
        drawings.append(e)
    strip.save(OUT_PNG)
    m2 = dict(meta)
    for key in ("feet_x", "front_foot_x", "rear_foot_x"):  # per drawing: a turned drawing keeps its source's (it is airborne: no foot lock)
        if key in meta:
            m2[key] = [meta[key][j] for j in (0, 1, 2, 3, 1, 2, 5)]
    m2["drawings"] = drawings
    m2["holds"] = [h for _c, _i, h in plan]
    m2["ticks"] = sum(m2["holds"])
    m2["source"] = "Run 17 B (tools/r17b/hero_double_jump.py): Run 10's flip with its rewind replaced by two lossless 180-degree turns"
    OUT_JSON.write_text(json.dumps(m2, indent=1))
    print("double_jump:", len(plan), "drawings,", m2["ticks"], "ticks")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
