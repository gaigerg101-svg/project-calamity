#!/usr/bin/env python3
"""arc_rects: per-frame opaque bounding boxes of every lane-B arc/finisher sheet -> data/arc_rects.json (the hitboxes are built from them).

  python tools/arcs/arc_rects.py            write data/arc_rects.json for every entry in data/fx_catalog_arcs.json
  python tools/arcs/arc_rects.py --check    also exit 1 on missing files, a non-integer pivot, rows != len(angles),
                                            or an arc with zero opaque pixels at any hit frame (any angle row)

Schema: { id: { fps, frames, pivot:[px,py], angles:[rows in catalog order], hit_frames:[sheet frame indices of act.hits],
                rects: { "<angle>": [ [x,y,w,h] | null per SHEET FRAME ] } } }
rects are px RELATIVE TO THE PIVOT (x forward when facing right, y down), unflipped, not grown; null = empty frame.
Frames are read through the sheet JSON rects, so single-angle sheets that wrap into a grid (fin_*) work too.
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
CATALOG = ROOT / "data" / "fx_catalog_arcs.json"
OUT = ROOT / "data" / "arc_rects.json"


def res_path(p: str) -> Path:
    return ROOT / p.replace("res://", "")


def build(check: bool) -> int:
    cat = json.loads(CATALOG.read_text(encoding="utf-8"))
    out: dict = {}
    problems: list[str] = []
    for gid, e in sorted(cat.items()):
        sheet, js = res_path(e["sheet"]), res_path(e["json"])
        if not sheet.exists() or not js.exists():
            problems.append(f"{gid}: missing {sheet if not sheet.exists() else js}")
            continue
        pv = e["pivot"]
        if not all(isinstance(v, int) for v in pv):
            problems.append(f"{gid}: pivot {pv} is not integer")
            continue
        order = e.get("row_order", e["angles"])
        n = int(e["frames"])
        meta = json.loads(js.read_text(encoding="utf-8"))
        rects_json = meta["frames"]
        if len(rects_json) != n * len(order) or len(order) != len(e["angles"]):
            problems.append(f"{gid}: {len(rects_json)} frame rects for {n} frames x {len(order)} rows (catalog angles {len(e['angles'])})")
            continue
        alpha = np.array(Image.open(sheet).convert("RGBA"))[..., 3]
        rects: dict = {}
        front: dict = {}
        for ri, ang in enumerate(order):
            row: list = []
            frow: list = []
            # Run 05 B2: the hit box of a HERO swing is the part of the arc in front of his body and above the floor (the overhead start of a swing behind his
            # head never hits anything behind him): pixels with x >= -4 (a steep up/down row may reach back to -34) and y at most 33 px below the chest pivot.
            xmin = -4 - int(30 * abs(math.sin(math.radians(float(ang)))))
            for f in range(n):
                r = rects_json[ri * n + f]["frame"]
                cell = alpha[r["y"]:r["y"] + r["h"], r["x"]:r["x"] + r["w"]] > 0
                ys, xs = np.nonzero(cell)
                if xs.size == 0:
                    row.append(None)
                    frow.append(None)
                else:
                    x0, x1, y0, y1 = int(xs.min()), int(xs.max()), int(ys.min()), int(ys.max())
                    row.append([x0 - pv[0], y0 - pv[1], x1 - x0 + 1, y1 - y0 + 1])
                    keep = ((xs - pv[0]) >= xmin) & ((ys - pv[1]) <= 33)
                    if keep.any():
                        kx, ky = xs[keep], ys[keep]
                        frow.append([int(kx.min()) - pv[0], int(ky.min()) - pv[1], int(kx.max() - kx.min()) + 1, int(ky.max() - ky.min()) + 1])
                    else:
                        frow.append(None)
            rects[str(int(ang))] = row
            front[str(int(ang))] = frow
        fps = int(e["fps"])
        hits = [min(n - 1, max(0, round(float(t) * fps))) for t in ((e.get("act") or {}).get("hits") or [])]
        if check:
            for ang, row in rects.items():
                for h in hits:
                    if row[h] is None:
                        problems.append(f"{gid}: angle {ang} has no opaque pixel at hit frame {h}")
        out[gid] = {"fps": fps, "frames": n, "pivot": pv, "angles": [int(a) for a in order], "hit_frames": hits, "rects": rects, "rects_front": front}
    OUT.write_text(json.dumps(out, indent=1) + "\n", encoding="utf-8", newline="\n")
    print(f"arc_rects: {len(out)} entries -> {OUT.relative_to(ROOT)}")
    for p in problems:
        print("PROBLEM", p)
    return 1 if (check and problems) else 0


if __name__ == "__main__":
    sys.exit(build("--check" in sys.argv))
