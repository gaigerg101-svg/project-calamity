#!/usr/bin/env python3
"""Run 21 lane B (P3): the stagger as the game draws it, tick by tick, from the enemy's own sheet (no capture): the one-shot hurt clip, then
(Run 21) the reel on its last three drawings, 6 ticks each (IchorEnemy._reel_index), or (Run 20) the last drawing held. One row per
version, a cell every 5 ticks (12 fps) over the 60-tick stagger, 2x, the tick under each cell.

    python tools/r21/b_reel_strip.py ichor_thrall [thrall_lancer ...]   -> proofs/r21/b/reel_<id>.png
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
REEL_F = 6
STAGGER_F = 60


def frame_at(n: int, fps: int, t: int) -> int:
    return min((t * fps) // 60, n - 1)


def reel(n: int, fps: int, t: int) -> int:
    end_t = ((n - 1) * 60 + fps - 1) // fps
    if n < 3 or t < end_t + REEL_F:
        return frame_at(n, fps, t)
    k = ((t - end_t - REEL_F) // REEL_F) % 4
    return [n - 2, n - 3, n - 2, n - 1][k]


def strip(eid: str) -> Path:
    meta = json.load(open(ROOT / f"assets/enemies/{eid}/{eid}.json", encoding="utf-8"))
    sheet = Image.open(ROOT / f"assets/enemies/{eid}/{eid}.png").convert("RGBA")
    cw, ch = meta["cell"]
    cd = meta["clips"]["hurt"]
    n, fps, row = int(cd["frames"]), int(cd.get("fps", 10)), int(cd.get("row", 0))
    ticks = list(range(0, STAGGER_F, 5))
    out = Image.new("RGBA", (len(ticks) * cw * 2, 2 * (ch * 2 + 12)), (20, 18, 30, 255))
    d = ImageDraw.Draw(out)
    worst = {}
    for r, (label, fn) in enumerate((("Run 20", lambda t: frame_at(n, fps, t)), ("Run 21", lambda t: reel(n, fps, t)))):
        run, last, best = 0, -1, 0
        for t in range(STAGGER_F):
            i = fn(t)
            run = run + 1 if i == last else 1
            last = i
            best = max(best, run)
        worst[label] = best
        for k, t in enumerate(ticks):
            i = fn(t)
            cell = sheet.crop((i * cw, row * ch, i * cw + cw, row * ch + ch)).resize((cw * 2, ch * 2), Image.NEAREST)
            y = r * (ch * 2 + 12)
            out.alpha_composite(cell, (k * cw * 2, y))
            d.text((k * cw * 2 + 2, y + ch * 2), f"t{t} #{i}", fill=(200, 200, 200))
        d.text((2, r * (ch * 2 + 12) + 2), f"{label}: longest hold {best} ticks", fill=(255, 220, 120))
    p = ROOT / "proofs" / "r21" / "b" / f"reel_{eid}.png"
    out.save(p)
    print(eid, worst, p.relative_to(ROOT))
    return p


if __name__ == "__main__":
    for e in sys.argv[1:]:
        strip(e)


def lunge_recover() -> Path:
    """The Lancer's recovery after its lunge (lunge_hold_f 34 + 8 + the rest of recover_f 54) as drawn: Run 20 held drawing 8 through the
    hold; Run 21 trades 8 / 7 every 6 ticks."""
    eid = "thrall_lancer"
    meta = json.load(open(ROOT / f"assets/enemies/{eid}/{eid}.json", encoding="utf-8"))
    sheet = Image.open(ROOT / f"assets/enemies/{eid}/{eid}.png").convert("RGBA")
    cw, ch = meta["cell"]
    row = int(meta["clips"]["lunge"].get("row", 0))
    hold = 34

    def r20(t: int) -> int:
        return 8 if t < hold else (6 if t < hold + 8 else 0)

    def r21(t: int) -> int:
        return (7 if (t // 6) % 2 == 1 else 8) if t < hold else (6 if t < hold + 8 else 0)

    ticks = list(range(0, 54, 5))
    out = Image.new("RGBA", (len(ticks) * cw * 2, 2 * (ch * 2 + 12)), (20, 18, 30, 255))
    d = ImageDraw.Draw(out)
    for r, (label, fn) in enumerate((("Run 20", r20), ("Run 21", r21))):
        run, last, best = 0, -1, 0
        for t in range(54):
            i = fn(t)
            run = run + 1 if i == last else 1
            last = i
            best = max(best, run)
        for k, t in enumerate(ticks):
            i = fn(t)
            cell = sheet.crop((i * cw, row * ch, i * cw + cw, row * ch + ch)).resize((cw * 2, ch * 2), Image.NEAREST)
            y = r * (ch * 2 + 12)
            out.alpha_composite(cell, (k * cw * 2, y))
            d.text((k * cw * 2 + 2, y + ch * 2), f"t{t} #{i}", fill=(200, 200, 200))
        d.text((2, r * (ch * 2 + 12) + 2), f"{label}: longest hold {best} ticks", fill=(255, 220, 120))
    p = ROOT / "proofs" / "r21" / "b" / "recover_thrall_lancer.png"
    out.save(p)
    print("lunge recover", p.relative_to(ROOT))
    return p
