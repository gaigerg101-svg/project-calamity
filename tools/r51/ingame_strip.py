"""Run 51 lead (from tools/r50r/ingame_strip.py: rimefang_r51 FIRST in DIRS; a logged res:// path is read from its own folder). Run 50 R: a per-tick strip of what Rimefang drew IN THE GAME (tools/r50r/gait_log.gd's log), at game speed: one row per tick, the drawing the game put on
the body (its own clip PNG, the variant the log names), mirrored by its facing, placed at its real x in the world (the floor slides under it as it
runs), the floor line drawn, the tick / clip / drawing stamped. Holds show as repeated rows, pops as jumps, slides as a paw drifting across the grid.

  python tools/r50r/ingame_strip.py <log> --out <png> [--ids gallop,gallop_in,skid,turn,flinch] [--around 30] [--max 6] [--band 90]
  (finds every run of ticks whose clip is in --ids, takes --around ticks before and after, at most --max windows)
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
DIRS = [ROOT / "assets/bosses/rimefang_r51", ROOT / "assets/bosses/rimefang_r50", ROOT / "assets/bosses/rimefang_r49", ROOT / "assets/bosses/rimefang_r48m", ROOT / "assets/bosses/rimefang_r47",
        ROOT / "assets/bosses/rimefang_r46"]
_C: dict[str, tuple[Image.Image, dict] | None] = {}


def clip(tex: str) -> tuple[Image.Image, dict] | None:
    if tex in _C:
        return _C[tex]
    if tex.startswith("res://"):  # Run 51: the full path (tools/r51/gait_log.gd)
        p = ROOT / tex[6:]
        js = p.with_suffix(".json")
        if p.exists() and js.exists():
            out = (Image.open(p).convert("RGBA"), json.loads(js.read_text(encoding="utf-8")))
            _C[tex] = out
            return out
        if p.exists() and "/rimefang_r45/" in tex:  # a Run 45 strip (R46Look's fallback): 224 x 200 cells, feet row 195, the body's middle column 111
            im = Image.open(p).convert("RGBA")
            out = (im, {"cell": [224, 200], "frames": max(1, im.width // 224), "ground_y": 195, "anchor_x": 111, "r45_strip": True})
            _C[tex] = out
            return out
        _C[tex] = None
        return None
    for d in DIRS:
        p = d / tex
        if p.exists():
            js = p.with_suffix(".json")
            if not js.exists():
                continue
            out = (Image.open(p).convert("RGBA"), json.loads(js.read_text(encoding="utf-8")))
            _C[tex] = out
            return out
    return None


def read(log: Path) -> list[dict]:
    rows = []
    for ln in log.read_text(encoding="utf-8").splitlines():
        p = ln.split()
        if len(p) < 8:
            continue
        r = {"t": int(p[0]), "id": p[1], "f": int(p[2]), "face": int(p[3]), "x": float(p[4]), "y": float(p[5]), "tex": p[6], "flip": p[7] == "1"}
        if len(p) >= 10:
            r["sx"], r["sy"] = float(p[8]), float(p[9])  # the sprite's top-left in the world (newer logs)
        rows.append(r)
    return rows


def windows(rows: list[dict], ids: set[str], around: int, mx: int) -> list[tuple[int, int]]:
    out: list[tuple[int, int]] = []
    i = 0
    while i < len(rows) and len(out) < mx:
        if rows[i]["id"] in ids:
            j = i
            while j + 1 < len(rows) and rows[j + 1]["id"] in ids:
                j += 1
            a, b = max(0, i - around), min(len(rows) - 1, j + around)
            out.append((a, b))
            i = b + 1
        else:
            i += 1
    return out


def render(rows: list[dict], a: int, b: int, band: int) -> Image.Image:
    seg = rows[a:b + 1]
    x0 = min(r["x"] for r in seg) - 140
    x1 = max(r["x"] for r in seg) + 140
    W = int(x1 - x0)
    rh = band + 12
    img = Image.new("RGBA", (W, rh * len(seg)), (36, 40, 56, 255))
    dr = ImageDraw.Draw(img)
    for gx in range(0, W, 16):
        dr.line([(gx, 0), (gx, img.height)], fill=(52, 56, 74, 255))
    for k, r in enumerate(seg):
        y = k * rh
        c = clip(r["tex"])
        if c is not None:
            im, d = c
            cw, ch = d["cell"]
            cols = max(1, im.width // cw)
            f = max(0, min(r["f"], d["frames"] - 1))
            cell = im.crop(((f % cols) * cw, (f // cols) * ch, (f % cols + 1) * cw, (f // cols + 1) * ch))
            if r["flip"]:
                cell = cell.transpose(Image.FLIP_LEFT_RIGHT)
            g, ax = int(d.get("ground_y", 146)), int(d.get("anchor_x", 128))
            if r["flip"]:
                ax = cw - ax
            top = max(0, g - band + 2)
            cell = cell.crop((0, top, cw, g + 2))
            img.alpha_composite(cell, (int(round(r["x"] - x0)) - ax, y))
        dr.line([(0, y + band), (W, y + band)], fill=(120, 60, 60, 255))
        dr.text((2, y + 1), f"t{r['t']} {r['id']} d{r['f']} {'L' if r['flip'] else 'R'} x{r['x']:.0f}", fill=(230, 230, 230, 255))
    return img


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("log")
    ap.add_argument("--out", required=True)
    ap.add_argument("--ids", default="gallop,gallop_in,skid,turn,flinch")
    ap.add_argument("--around", type=int, default=20)
    ap.add_argument("--max", type=int, default=6)
    ap.add_argument("--band", type=int, default=90)
    a = ap.parse_args()
    rows = read(Path(a.log))
    ws = windows(rows, set(a.ids.split(",")), a.around, a.max)
    counts: dict[str, int] = {}
    for r in rows:
        counts[r["id"]] = counts.get(r["id"], 0) + 1
    print("ticks", len(rows), "clips drawn:", dict(sorted(counts.items(), key=lambda kv: -kv[1])))
    for k, (s, e) in enumerate(ws):
        out = Path(a.out).with_name(Path(a.out).stem + f"_{k}.png")
        render(rows, s, e, a.band).save(out)
        print("window", k, rows[s]["t"], "-", rows[e]["t"], "->", out)


if __name__ == "__main__":
    main()
