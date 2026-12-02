#!/usr/bin/env python3
"""Run 62 lane H: the Iron Procession's re-export against main's: every pose but `stand` byte-identical (each drawing's pixels in every packed
sheet, its anchors, holds and flags); prints the stand's distinct drawings and longest hold.
python tools/r62h/verify57h.py <main dir with rig.json + body_*.png> [<new json>] [<new sheet dir>]"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]


def cells(js: dict, sheet_dir: Path) -> dict:
    out = {}
    for sh, cellmap in js["packed"].items():
        p = sheet_dir / f"{sh}.png"
        if not p.exists():
            continue
        a = np.asarray(Image.open(p).convert("RGBA"))
        for key, (x, y, w, h, ox, oy) in cellmap.items():
            out[(sh, key)] = (a[y:y + h, x:x + w].tobytes(), (w, h, ox, oy))
    return out


def main() -> int:
    old_dir = Path(sys.argv[1])
    new_js = Path(sys.argv[2]) if len(sys.argv) > 2 else ROOT / "data/bosses/r57_boss_rig.json"
    new_dir = Path(sys.argv[3]) if len(sys.argv) > 3 else ROOT / "assets/bosses/wasteland/r57"
    o = json.loads((old_dir / "rig.json").read_text())
    n = json.loads(new_js.read_text())
    oc, nc = cells(o, old_dir), cells(n, new_dir)
    bad = 0
    srow = n["poses"]["stand"]["row"]
    for pose, ov in o["poses"].items():
        nv = n["poses"][pose]
        if pose == "stand":
            continue
        if {k: v for k, v in ov.items()} != {k: v for k, v in nv.items()}:
            print("POSE DATA DIFF", pose)
            bad += 1
        r = ov["row"]
        for i in range(ov["frames"]):
            for sh in o["packed"]:
                a, b = oc.get((sh, f"{r}_{i}")), nc.get((sh, f"{r}_{i}"))
                if a != b:
                    print("PIXELS DIFF", pose, sh, i)
                    bad += 1
    for k in o:
        if k not in ("poses", "packed") and o[k] != n.get(k):
            print("TOP KEY DIFF", k)
            bad += 1
    st = n["poses"]["stand"]
    ids = [hash(b"".join(nc.get((sh, f"{srow}_{i}"), (b"",))[0] for sh in n["packed"])) for i in range(st["frames"])]
    print("stand: cells", st["frames"], "distinct", len(set(ids)), "holds", st["holds"], "| old stand", o["poses"]["stand"]["frames"], o["poses"]["stand"]["holds"])
    print("OTHER POSES IDENTICAL" if bad == 0 else f"{bad} DIFFS")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
