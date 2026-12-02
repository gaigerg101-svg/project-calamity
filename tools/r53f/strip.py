#!/usr/bin/env python3
"""Run 53 lane F: a per-tick strip of landing captures (tools/r53f/feel_log.gd --feel_pics), row OFF above row ON, each cell labelled with its
tick offset from the landing and the view's y step that tick (from the feel log): a snap reads as one cell with a big number.

  python tools/r53f/strip.py --off=<capture dir> --on=<capture dir> --out=<png> [--crop=x,y,w,h | -1,-1,w,h centred on the victim] [--wrap=12] [--scale=3] [--ticks=0:16 (from the contact)] [--mark=1 (the victim x at contact)]
The capture dir holds NNNN.png and meta.json; its feel.jsonl is two levels up (proofs/r53/f/<build>/feel.jsonl).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw

LAB = 11


def cam_y(feel: Path) -> dict[int, tuple[int, int]]:
    d: dict[int, tuple[int, int]] = {}
    for ln in feel.read_text(encoding="utf-8", errors="replace").splitlines():
        try:
            r = json.loads(ln)
        except json.JSONDecodeError:
            continue
        if isinstance(r, list) and r and r[0] == "c":
            d[int(r[1])] = (int(r[4]) + int(r[6]), int(r[8]), int(r[3]) + int(r[5]))  # the DRAWN view (base + its offset: shake, dip, glide)
    return d


def row(cap: Path, crop: tuple[int, int, int, int], tag: str, scale: int = 1, ticks: tuple[int, int] | None = None, mark_x: int = -1) -> list[Image.Image]:
    meta = json.loads((cap / "meta.json").read_text(encoding="utf-8"))
    cy = cam_y(cap.parent.parent / "feel.jsonl")
    t0 = int(meta["first_tick"])
    land = int(meta["t"])
    cells: list[Image.Image] = []
    for i, p in enumerate(sorted(cap.glob("[0-9][0-9][0-9][0-9].png"))):
        t = t0 + i
        if ticks is not None and not (ticks[0] <= t - land <= ticks[1]):
            continue
        cx, cy0 = crop[0], crop[1]
        if "vx" in meta and "cam" in meta and crop[0] < 0:  # --crop=-1,-1,w,h: centred on the victim (a hit window)
            cx = max(0, min(640 - crop[2], int(meta["vx"]) - int(meta["cam"][0]) + 320 - crop[2] // 2))
            cy0 = max(0, min(360 - crop[3], int(meta["vy"]) - int(meta["cam"][1]) + 180 - crop[3] // 2 - 20))
        im = Image.open(p).convert("RGBA").crop((cx, cy0, cx + crop[2], cy0 + crop[3]))
        if scale > 1:
            im = im.resize((crop[2] * scale, crop[3] * scale), Image.NEAREST)
        W, H = crop[2] * scale, crop[3] * scale
        c = Image.new("RGBA", (W, H + LAB), (40, 44, 58, 255))
        c.paste(im, (0, LAB))
        if mark_x >= 0:  # a fixed world mark: the victim's x at the contact (shake and push read against it)
            mx = (int(meta["vx"]) - (int(meta["cam"][0]) - 320) - cx) * scale if "vx" in meta else -1
            if 0 <= mx < W:
                ImageDraw.Draw(c).line((mx, LAB, mx, LAB + 6), fill=(255, 220, 80, 255))
        dy = cy[t][0] - cy[t - 1][0] if t in cy and t - 1 in cy else 0
        dh = cy[t][1] - cy[t - 1][1] if t in cy and t - 1 in cy else 0
        dxv = cy[t][2] - cy[t - 1][2] if t in cy and t - 1 in cy else 0
        g = ImageDraw.Draw(c)
        col = (255, 90, 90, 255) if (abs(dy) > 8 and abs(dy) - abs(dh) > 1) or abs(dxv) > 20 else (230, 230, 230, 255)
        g.text((2, 0), f"{tag} {t - land:+d} view dx {dxv:+d} dy {dy:+d} him dy {dh:+d}", fill=col)
        if t == land:
            g.rectangle((0, LAB, W - 1, H + LAB - 1), outline=(255, 220, 80, 255))
        cells.append(c)
    return cells


def main() -> int:
    o = {a.split("=", 1)[0][2:]: a.split("=", 1)[1] for a in sys.argv[1:] if a.startswith("--") and "=" in a}
    crop = tuple(int(v) for v in o.get("crop", "120,60,400,240").split(","))
    wrap = int(o.get("wrap", "12"))
    rows: list[list[Image.Image]] = []
    for tag in ("off", "on"):
        if tag in o:
            tk = tuple(int(v) for v in o["ticks"].split(":")) if "ticks" in o else None
            cells = row(Path(o[tag]), crop, tag.upper(), int(o.get("scale", "1")), tk, 1 if o.get("mark") == "1" else -1)
            for k in range(0, len(cells), wrap):
                rows.append(cells[k:k + wrap])
    cw, ch = rows[0][0].size
    w = max(len(r) for r in rows) * (cw + 2)
    h = len(rows) * (ch + 4)
    sheet = Image.new("RGBA", (w, h), (20, 22, 30, 255))
    for j, r in enumerate(rows):
        for i, c in enumerate(r):
            sheet.paste(c, (i * (cw + 2), j * (ch + 4)))
    Path(o["out"]).parent.mkdir(parents=True, exist_ok=True)
    sheet.save(o["out"])
    print(f"strip: {o['out']} {sheet.size}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
