#!/usr/bin/env python3
"""Run 62 lane H: lays out the per-tick in-game crops of tools/r62h/film62h.gd: one sheet per clip, 12 ticks a row, the tick and the drawing (sheet
cell) under each, at 1x and 3x; and the measured checks from ticks.tsv (longest hold of one drawing, distinct drawings, hurtbox and lantern per tick).
python tools/r62h/strip62h.py <raw dir> <out dir> [--keep]   (deletes the raw crops unless --keep)"""
from __future__ import annotations

import json
import shutil
import sys
from pathlib import Path

from PIL import Image, ImageDraw

COLS = 12


def read_ticks(raw: Path) -> dict[str, list[list[str]]]:
    out: dict[str, list[list[str]]] = {}
    f = raw / "ticks.tsv"
    if not f.exists():
        return out
    for ln in f.read_text().splitlines():
        p = ln.split("\t")
        if len(p) >= 5:
            out.setdefault(p[0], []).append(p)
    return out


def checks(rows: list[list[str]]) -> dict:
    cells = [int(r[4]) for r in rows]
    poses = [r[2] for r in rows]
    runs: list[tuple[str, int, int]] = []  # (pose, cell, length)
    for p, c in zip(poses, cells):
        if runs and runs[-1][0] == p and runs[-1][1] == c:
            runs[-1] = (p, c, runs[-1][2] + 1)
        else:
            runs.append((p, c, 1))
    by_pose: dict[str, dict] = {}
    for p, c, n in runs:
        d = by_pose.setdefault(p, {"drawings": [], "max_hold": 0})
        if c not in d["drawings"]:
            d["drawings"].append(c)
        d["max_hold"] = max(d["max_hold"], n)
    return {"ticks": len(rows), "longest_hold": max((n for _, _, n in runs), default=0), "poses": by_pose,
            "hurtbox": [r[5] for r in rows], "lantern": [r[6] for r in rows] if len(rows[0]) > 6 else []}


def main() -> int:
    raw, out = Path(sys.argv[1]), Path(sys.argv[2])
    keep = "--keep" in sys.argv
    tight = None
    for a in sys.argv:
        if a.startswith("--tight="):
            tight = tuple(int(v) for v in a[8:].split(","))  # W,H around his feet (130, 134 in the raw crop)
    out.mkdir(parents=True, exist_ok=True)
    ticks = read_ticks(raw)
    report = {}
    for d in sorted(p for p in raw.iterdir() if p.is_dir()):
        fs = sorted(d.glob("t*.png"))
        if not fs:
            continue
        rows = ticks.get(d.name, [])
        cell_of = {int(r[1]): (r[2], r[4]) for r in rows}
        ims = [Image.open(f).convert("RGB") for f in fs]
        if tight:
            tw, th = tight
            ims = [i.crop((130 - tw // 2, 134 - th + 10, 130 - tw // 2 + tw, 144)) for i in ims]
        w, h = ims[0].size
        nr = (len(ims) + COLS - 1) // COLS
        sheet = Image.new("RGB", (COLS * (w + 1), nr * (h + 11)), (255, 255, 255))
        dr = ImageDraw.Draw(sheet)
        for i, (f, im) in enumerate(zip(fs, ims)):
            x, y = (i % COLS) * (w + 1), (i // COLS) * (h + 11)
            sheet.paste(im, (x, y))
            t = int(f.stem[1:])
            pc = cell_of.get(t)
            tag = "t%d" % t + (" %s #%s" % (pc[0][:10], pc[1]) if pc else "")
            dr.text((x + 1, y + h), tag, fill=(0, 0, 0))
        sheet.save(out / f"{d.name}_1x.png")  # noqa
        sheet.resize((sheet.width * 3, sheet.height * 3), Image.NEAREST).save(out / f"{d.name}_3x.png")
        if rows:
            report[d.name] = checks(rows)
        if not keep:
            shutil.rmtree(d)
    (out / "checks.json").write_text(json.dumps(report, indent=1))
    for k, v in report.items():
        print(k, "ticks", v["ticks"], "longest hold", v["longest_hold"], {p: (len(q["drawings"]), q["max_hold"]) for p, q in v["poses"].items()})
    if (raw / "ticks.tsv").exists():
        shutil.copy(raw / "ticks.tsv", out / "ticks.tsv")
    return 0


if __name__ == "__main__":
    sys.exit(main())
