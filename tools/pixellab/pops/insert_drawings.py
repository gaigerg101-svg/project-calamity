#!/usr/bin/env python3
"""insert_drawings: puts new in-between drawings into an installed hero clip (Run 10 lane A, lead's b1 note: skid d5 -> d6 and land_hard d4 -> d5
jumped from a crouch / lean to upright in one drawing).

    python -I tools/pixellab/pops/insert_drawings.py <clip> <after_index> <holds json> <png> [<png> ...]
The PNGs (PixelLab interpolation frames on the clip's own cell) are snapped onto the idle's colours (OKLab nearest), alpha 0/255, specks
cleaned, and inserted after drawing <after_index>. <holds json> is the clip's full new hold list (its sum must not change). The original strip
and JSON are kept in assets/wip/hero_pixellab/r10/inbetween/orig/. Re-run tools/paperdoll/sockets_masks.py afterwards.
"""
from __future__ import annotations

import json
import shutil
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import clip_measure as cm  # noqa: E402
import pl_common as pc  # noqa: E402
import speck  # noqa: E402

ORIG = cm.ROOT / "assets" / "wip" / "hero_pixellab" / "r10" / "inbetween" / "orig"


def snap(a: np.ndarray, cols: np.ndarray) -> np.ndarray:
    out = a.copy()
    op = a[..., 3] > 127
    out[..., 3] = np.where(op, 255, 0)
    out[~op, :3] = 0
    lab_c = pc.srgb_to_oklab(cols.astype(np.float64))
    ys, xs = np.nonzero(op)
    lab = pc.srgb_to_oklab(a[ys, xs, :3].astype(np.float64))
    d = ((lab[:, None, :] - lab_c[None, :, :]) ** 2).sum(-1)
    out[ys, xs, :3] = cols[d.argmin(1)]
    return out


def main() -> int:
    clip, after, holds = sys.argv[1], int(sys.argv[2]), json.loads(sys.argv[3])
    pngs = [Path(p) for p in sys.argv[4:]]
    ORIG.mkdir(parents=True, exist_ok=True)
    jp, sp = cm.CLIPS / f"{clip}.json", cm.STRIPS / f"{clip}.png"
    if not (ORIG / sp.name).exists():
        shutil.copy(sp, ORIG / sp.name)
        shutil.copy(jp, ORIG / jp.name)
    info = json.loads((ORIG / jp.name).read_text(encoding="utf-8"))
    strip = np.array(Image.open(ORIG / sp.name).convert("RGBA"))
    cw, ch = info["cell"]
    n = len(info["holds"])
    assert sum(holds) == sum(info["holds"]), (sum(holds), sum(info["holds"]))
    assert len(holds) == n + len(pngs)
    idle = np.array(Image.open(cm.STRIPS / "idle.png").convert("RGBA"))
    cols = np.array(sorted({tuple(int(v) for v in p) for p in idle[idle[..., 3] > 127][:, :3]}), dtype=np.uint8)
    cells = [strip[:ch, i * cw:(i + 1) * cw] for i in range(n)]
    new = []
    for p in pngs:
        a = np.array(Image.open(p).convert("RGBA"))
        assert a.shape[:2] == (ch, cw), (p, a.shape)
        s = snap(a, cols)
        s, k = speck.clean(s, cw)
        new.append(s)
        print(f"{p.name}: {int((s[..., 3] > 0).sum())} px, {k} speck px cleaned")
    cells = cells[:after + 1] + new + cells[after + 1:]
    out = np.zeros((ch, cw * len(cells), 4), np.uint8)
    for i, c in enumerate(cells):
        out[:, i * cw:(i + 1) * cw] = c
    Image.fromarray(out).save(sp)
    dr = info.get("drawings", [])
    ins = [{"name": f"r10_inbetween_{k}", "src": f"r10/inbetween/{p.name}", "hold": 0} for k, p in enumerate(pngs)]
    if dr:
        dr = dr[:after + 1] + ins + dr[after + 1:]
        for d, h in zip(dr, holds):
            d["hold"] = h
        info["drawings"] = dr
    info["holds"] = holds
    for key in ("feet_x", "rear_x", "front_foot_x", "names"):
        if key in info and isinstance(info[key], list) and len(info[key]) == n:
            v = info[key]
            info[key] = v[:after + 1] + [v[after]] * len(pngs) + v[after + 1:]
    jp.write_text(json.dumps(info, indent=1), encoding="utf-8")
    print(f"{clip}: {n} -> {len(cells)} drawings, holds {holds}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
