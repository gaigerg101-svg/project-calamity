"""Run 50 R: proof sheets for a clip: a 3x contact sheet (one cell per drawing, its hold stamped) and a per-tick strip (one 1x cell per game tick,
the drawing index stamped under it; with --speed the cells are laid on a running floor: each tick's drawing moves v px right of the last, the floor
line drawn, so a planted paw shows as a column that stays put).

  python tools/r50r/sheet50.py gallop [--r49] [--ticks 48] [--speed 6.5] [--out proofs/r50/r]
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
BG = (36, 40, 56, 255)


def load(name: str, base: Path) -> tuple[list[Image.Image], dict]:
    d = json.loads((base / f"{name}.json").read_text(encoding="utf-8"))
    im = Image.open(base / f"{name}.png").convert("RGBA")
    cw, ch = d["cell"]
    return [im.crop((i * cw, 0, (i + 1) * cw, ch)) for i in range(d["frames"])], d


def contact(frames: list[Image.Image], d: dict, out: Path, scale: int = 3, cols: int = 6) -> None:
    cw, ch = d["cell"]
    rows = (len(frames) + cols - 1) // cols
    sheet = Image.new("RGBA", (cw * cols, (ch + 12) * rows), BG)
    dr = ImageDraw.Draw(sheet)
    for i, f in enumerate(frames):
        x, y = (i % cols) * cw, (i // cols) * (ch + 12)
        sheet.alpha_composite(f, (x, y))
        dr.line([(x, y + d["ground_y"] + 1), (x + cw - 1, y + d["ground_y"] + 1)], fill=(90, 70, 70, 255))
        dr.text((x + 4, y + ch), f"{i} h{d['holds'][i]}", fill=(220, 220, 220, 255))
    sheet.resize((sheet.width * scale, sheet.height * scale), Image.NEAREST).save(out)


def tick_seq(d: dict, ticks: int) -> list[int]:
    seq = []
    for i, h in enumerate(d["holds"]):
        seq += [i] * int(h)
    return [seq[t % len(seq)] for t in range(ticks)]


def strip(frames: list[Image.Image], d: dict, out: Path, ticks: int, speed: float = 0.0, per_row: int = 12) -> None:
    cw, ch = d["cell"]
    seq = tick_seq(d, ticks)
    if speed > 0:  # a running floor: every tick on its own row (the leg band only: 64 px above the feet line), shifted v px a tick; a planted paw
        # stays in one column of the grid
        g = int(d["ground_y"])
        band = 64
        w = int(cw + speed * ticks) + 8
        img = Image.new("RGBA", (w, (band + 4) * ticks), BG)
        dr = ImageDraw.Draw(img)
        for t, f in enumerate(seq):
            y = t * (band + 4)
            x = int(round(speed * t))
            img.alpha_composite(frames[f].crop((0, g - band + 2, cw, g + 2)), (x, y))
            dr.line([(0, y + band), (w, y + band)], fill=(110, 60, 60, 255))
            dr.text((2, y + 2), f"t{t} d{f}", fill=(230, 230, 230, 255))
        for gx in range(0, w, 16):
            dr.line([(gx, 0), (gx, img.height)], fill=(60, 64, 84, 255))
        img.save(out)
        return
    rows = (ticks + per_row - 1) // per_row
    img = Image.new("RGBA", (cw * per_row, (ch + 12) * rows), BG)
    dr = ImageDraw.Draw(img)
    for t, f in enumerate(seq):
        x, y = (t % per_row) * cw, (t // per_row) * (ch + 12)
        img.alpha_composite(frames[f], (x, y))
        dr.text((x + 4, y + ch), f"t{t} d{f}", fill=(220, 220, 220, 255))
    img.save(out)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("clip")
    ap.add_argument("--r49", action="store_true")
    ap.add_argument("--stage", action="store_true")
    ap.add_argument("--ticks", type=int, default=48)
    ap.add_argument("--speed", type=float, default=0.0)
    ap.add_argument("--out", default=str(ROOT / "proofs/r50/r"))
    a = ap.parse_args()
    base = ROOT / ("assets/bosses/rimefang_r49" if a.r49 else ("tools/r50r/staged" if a.stage else "assets/bosses/rimefang_r50"))
    out = Path(a.out)
    out.mkdir(parents=True, exist_ok=True)
    frames, d = load(a.clip, base)
    tag = ("r49_" if a.r49 else "") + a.clip
    contact(frames, d, out / f"{tag}_sheet3x.png")
    strip(frames, d, out / f"{tag}_ticks{a.ticks}{'_v' + str(a.speed) if a.speed else ''}.png", a.ticks, a.speed)
    print("sheets:", out / f"{tag}_sheet3x.png", out / f"{tag}_ticks{a.ticks}{'_v' + str(a.speed) if a.speed else ''}.png")


if __name__ == "__main__":
    main()
