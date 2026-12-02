"""Run 48 lane A: the lying breath's 3x sheet and its checks (no Godot).

  python tools/r48a/lying_sheet.py [--out=proofs/r48/a/lying]

Reads assets/cutscenes/end/desire_lying.png (Run 47's 6 drawings, the ending plays [0,1,2,3,2,1] x 11 ticks) and desire_lying_r47.png (7 drawings,
[0..6..1] with holds 6/5). Writes:
  lying_sheet_3x.png   top row: the old 6 drawings; bottom row: the new 7 (each 3x, labelled with index and hold), the anchor marked by a 1 px tick under the feet line
  lying_checks.txt     per new drawing: lowest opaque row (feet line; the anchor is y 152), edge pixels in the darkest colour (the 1 px outline), gold pixels
                       (#ffc934 #fff08a #e08a14), colours not in the old sheet, mean luminance of the body (the same light), silhouette IoU with the previous drawing
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
OLD = ROOT / "assets/cutscenes/end/desire_lying.png"
NEW = ROOT / "assets/cutscenes/end/desire_lying_r47.png"
NEW_JSON = ROOT / "assets/cutscenes/end/desire_lying_r47.json"
CELL = 160
ANCHOR = (87, 152)
GOLD = {(0xFF, 0xC9, 0x34), (0xFF, 0xF0, 0x8A), (0xE0, 0x8A, 0x14)}


def cells(path: Path) -> list[np.ndarray]:
    a = np.array(Image.open(path).convert("RGBA"))
    return [a[:, k * CELL:(k + 1) * CELL].copy() for k in range(a.shape[1] // CELL)]


def lum(c: np.ndarray) -> np.ndarray:
    return 0.2126 * c[..., 0] + 0.7152 * c[..., 1] + 0.0722 * c[..., 2]


def edge(mask: np.ndarray) -> np.ndarray:
    p = np.pad(mask, 1)
    inner = p[1:-1, 1:-1] & p[:-2, 1:-1] & p[2:, 1:-1] & p[1:-1, :-2] & p[1:-1, 2:]
    return mask & ~inner


def checks(old: list[np.ndarray], new: list[np.ndarray]) -> list[str]:
    old_cols: set[tuple[int, int, int]] = set()
    for c in old:
        m = c[..., 3] > 0
        old_cols |= {tuple(int(v) for v in px) for px in c[m][:, :3]}
    all_old = np.concatenate([c[c[..., 3] > 0][:, :3] for c in old])
    darkest = tuple(int(v) for v in all_old[np.argmin(lum(all_old.astype(float)))])
    lines = [f"darkest colour (outline) {darkest}; old colours {len(old_cols)}; anchor {ANCHOR}"]
    lines.append("set idx | feet row | outline % | gold | new colours | mean lum | alpha not 0/255 | IoU prev")
    for name, group in (("old", old), ("new", new)):
        prev = None
        for k, c in enumerate(group):
            m = c[..., 3] > 0
            rows = np.where(m.any(axis=1))[0]
            feet = int(rows.max()) if rows.size else -1
            e = edge(m)
            ec = c[e][:, :3]
            out_pct = 100.0 * float(np.all(ec == np.array(darkest), axis=1).mean()) if ec.size else 0.0
            cols = {tuple(int(v) for v in px) for px in c[m][:, :3]}
            gold = sum(int(np.all(c[m][:, :3] == np.array(g), axis=1).sum()) for g in GOLD)
            newc = len(cols - old_cols)
            ml = float(lum(c[m][:, :3].astype(float)).mean()) if m.any() else 0.0
            semi = int(((c[..., 3] > 0) & (c[..., 3] < 255)).sum())
            iou = float((m & prev).sum()) / max(1, int((m | prev).sum())) if prev is not None else 1.0
            lines.append(f"{name} {k} | {feet} | {out_pct:.1f} | {gold} | {newc} | {ml:.1f} | {semi} | {iou:.3f}")
            prev = m
    return lines


def sheet(old: list[np.ndarray], new: list[np.ndarray], holds_old: list[str], holds_new: list[str]) -> Image.Image:
    s = 3
    pad = 14
    w = max(len(old), len(new)) * CELL * s
    h = 2 * (CELL * s + pad)
    img = Image.new("RGBA", (w, h), (24, 22, 34, 255))
    d = ImageDraw.Draw(img)
    for row, (group, holds, tag) in enumerate(((old, holds_old, "R47 OLD"), (new, holds_new, "R48 NEW"))):
        y0 = row * (CELL * s + pad)
        for k, c in enumerate(group):
            x0 = k * CELL * s
            bg = Image.new("RGBA", (CELL, CELL), (52, 48, 66, 255))
            bg.alpha_composite(Image.fromarray(c))
            big = bg.resize((CELL * s, CELL * s), Image.NEAREST)
            img.paste(big, (x0, y0 + pad))
            d.line([(x0, y0 + pad + (ANCHOR[1] + 1) * s), (x0 + CELL * s - 1, y0 + pad + (ANCHOR[1] + 1) * s)], fill=(90, 200, 220, 255))
            d.line([(x0 + ANCHOR[0] * s, y0 + pad + (ANCHOR[1] + 1) * s), (x0 + ANCHOR[0] * s, y0 + pad + CELL * s - 1)], fill=(90, 200, 220, 255))
            d.rectangle([x0, y0 + pad, x0 + CELL * s - 1, y0 + pad + CELL * s - 1], outline=(80, 80, 96, 255))
            d.text((x0 + 4, y0 + 1), f"{tag} {k}  {holds[k]}", fill=(230, 230, 240, 255))
    return img


def main(argv: list[str]) -> int:
    o = dict(a[2:].split("=", 1) for a in argv[1:] if a.startswith("--") and "=" in a)
    out = ROOT / o.get("out", "proofs/r48/a/lying")
    out.mkdir(parents=True, exist_ok=True)
    new_png = ROOT / o.get("new", "assets/cutscenes/end/desire_lying_r48.png")
    old = cells(OLD)
    new = cells(new_png)
    meta = json.loads(new_png.with_suffix(".json").read_text())
    seq_o = [0, 1, 2, 3, 2, 1]
    holds_old = [f"x{seq_o.count(k)} @11t" if k in seq_o else "unused" for k in range(len(old))]
    seq_n = meta["sequence"]
    holds_new = []
    for k in range(len(new)):
        hs = [meta["holds"][i] for i, v in enumerate(seq_n) if v == k]
        holds_new.append(f"x{len(hs)} @{'/'.join(str(h) for h in sorted(set(hs)))}t" + (" pin" if k in meta.get("pins", []) else " new"))
    sheet(old, new, holds_old, holds_new).save(out / ("lying_sheet_3x_%s.png" % new_png.stem))
    lines = checks(old, new)
    (out / ("lying_checks_%s.txt" % new_png.stem)).write_text("\n".join(lines) + "\n")
    print("\n".join(lines))
    print("wrote", out / ("lying_sheet_3x_%s.png" % new_png.stem))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
