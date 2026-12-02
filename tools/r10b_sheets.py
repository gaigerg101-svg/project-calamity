#!/usr/bin/env python3
"""Run 10 lane B: pick and contact sheets from the windowed captures of tools/r10b_probe.gd (mode shots).

  python tools/r10b_sheets.py warp|dust|parry|wings

Reads proofs/r10/b/raw/<tag>_<tick>.png + <tag>.json (the hero's screen position per frame). Writes proofs/r10/b/<thing>_pick.png
(3 candidate rows) or <thing>_sheet.png, game pixels at 3x nearest, a label per row and the tick under every frame.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT / "proofs" / "r10" / "b" / "raw"
OUT = ROOT / "proofs" / "r10" / "b"
SCALE = 3


def frames(tag: str) -> list[tuple[str, Image.Image, list]]:
    meta = json.loads((RAW / f"{tag}.json").read_text(encoding="utf-8"))
    out = []
    for name in sorted(meta.keys(), key=lambda n: int(n)):
        p = RAW / f"{tag}_{name}.png"
        if p.exists():
            out.append((name, Image.open(p).convert("RGBA"), meta[name]))
    return out


def row(tag: str, box: tuple[int, int, int, int], anchor_first: bool, step: int = 1) -> tuple[list[Image.Image], list[str]]:
    fr = frames(tag)[::step]
    if not fr:
        return [], []
    ax, ay = fr[0][2][0], fr[0][2][1]
    cells, names = [], []
    for name, im, m in fr:
        x, y = (ax, ay) if anchor_first else (m[0], m[1])
        l, t, r, b = box
        cells.append(im.crop((x + l, y + t, x + r, y + b)))
        names.append(name)
    return cells, names


def sheet(rows: list[tuple[str, list[Image.Image], list[str]]], out: Path) -> None:
    rows = [r for r in rows if r[1]]
    cw, ch = rows[0][1][0].size
    ncol = max(len(r[1]) for r in rows)
    lab = 70
    W = lab + ncol * (cw * SCALE + 4)
    H = len(rows) * (ch * SCALE + 18)
    img = Image.new("RGB", (W, H), (20, 18, 28))
    d = ImageDraw.Draw(img)
    for ri, (label, cells, names) in enumerate(rows):
        y0 = ri * (ch * SCALE + 18)
        d.text((4, y0 + 4), label, fill=(240, 230, 200))
        for ci, (c, n) in enumerate(zip(cells, names)):
            x0 = lab + ci * (cw * SCALE + 4)
            img.paste(c.resize((cw * SCALE, ch * SCALE), Image.NEAREST).convert("RGB"), (x0, y0))
            d.text((x0 + 2, y0 + ch * SCALE + 2), n, fill=(180, 170, 200))
    out.parent.mkdir(parents=True, exist_ok=True)
    img.save(out)
    print("wrote", out.relative_to(ROOT), img.size)


def main() -> int:
    what = sys.argv[1] if len(sys.argv) > 1 else "warp"
    if what == "warp":
        rows = []
        for L, desc in (("a", "A dissolve+streak"), ("b", "B 1 ghost+streak"), ("c", "C 4 ghosts+streak")):
            cells, names = row(f"warp_{L}", (-80, -58, 150, 8), True, 1)
            rows.append((desc, cells, names))
        sheet(rows, OUT / "warp_pick.png")
    elif what == "dust":
        rows = []
        for D, desc in (("acc_gale_puff", "A gale puff"), ("dash_kick", "B dash kick"), ("loco_start_dust", "C start dust")):
            cells, names = row(f"dust_{D}", (-70, -56, 30, 8), False, 2)
            rows.append((desc, cells, names))
        sheet(rows, OUT / "greaves_dust_pick.png")
    elif what == "parry":
        cells, names = row("parry", (-80, -62, 90, 12), True, 1)
        sheet([("perfect parry", cells[:7], names[:7]), ("", cells[7:], names[7:])], OUT / "parry_sheet.png")
    elif what == "parrypick":
        import numpy as np
        rows, report = [], {}
        bg = {n: np.asarray(im.convert("RGB")).astype(int) for n, im, _m in frames("parry_bg")}
        plain = {n: np.asarray(im.convert("RGB")).astype(int) for n, im, _m in frames("parry_nofx")}
        for L, desc in (("a", "A flash + rim"), ("b", "B + floor line"), ("c", "C + line sparks")):
            fr = frames(f"parry_{L}")
            covers = []
            for n, im, _m in fr:
                if n not in plain or n not in bg:
                    continue
                x = np.asarray(im.convert("RGB")).astype(int)
                hero = np.any(plain[n] != bg[n], axis=2)
                cov = np.any(x != plain[n], axis=2) & hero
                covers.append(round(100.0 * cov.sum() / max(hero.sum(), 1), 1))
            report[L] = {"cover_pct_per_frame": covers, "max": max(covers) if covers else None}
            cells, names = row(f"parry_{L}", (-50, -62, 90, 12), True, 1)
            rows.append((desc, cells, names))
        sheet(rows, OUT / "parry_pick.png")
        (OUT / "parry_pick_cover.json").write_text(json.dumps(report, indent=1), encoding="utf-8")
        print(json.dumps({k: v["max"] for k, v in report.items()}))
    elif what == "wings":
        cells, names = row("wings", (-50, -70, 50, 12), False, 1)
        sheet([("wings attack", cells, names)], OUT / "wings_sheet.png")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
