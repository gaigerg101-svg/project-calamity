"""Run 23 lane A (item 1): puts an in-between drawing into an installed hero clip through the Run 10 chain (tools/pixellab/pops/insert_drawings.py:
snap onto the idle's colours, alpha 0/255, specks cleaned, the strip + JSON rewritten, the original kept), with two additions: it can insert
BEFORE drawing 0 (after = -1) and the source may be another clip's approved cell (clip:index) or a PNG on the clip's cell.

    python -I tools/r23/a_insert.py <clip> <after_index> <holds json> <clip:index | png> [...]
Then: python tools/paperdoll/sockets_masks.py (sockets + dye masks for the new drawing).
"""
from __future__ import annotations

import json
import shutil
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "pixellab" / "pops"))
sys.path.insert(0, str(ROOT / "tools" / "pixellab"))
import insert_drawings as ins  # noqa: E402
import speck  # noqa: E402

CLIPS = ROOT / "data" / "anim" / "hero_pl"
STRIPS = ROOT / "assets" / "approved" / "hero_pl"
WIP = ROOT / "assets" / "wip" / "hero_pixellab" / "r23" / "inbetween"
ORIG = WIP / "orig"


def cell_of(spec: str, cw: int, ch: int) -> tuple[np.ndarray, dict]:
    if ":" in spec and not Path(spec).exists():
        c, i = spec.split(":")
        j = json.loads((CLIPS / f"{c}.json").read_text(encoding="utf-8"))
        assert j["cell"] == [cw, ch], (spec, j["cell"])
        im = np.array(Image.open(STRIPS / f"{c}.png").convert("RGBA"))
        k = int(i)
        meta = {key: j[key][k] for key in ("feet_x", "front_foot_x", "rear_x") if key in j and isinstance(j[key], list)}
        return im[:ch, k * cw:(k + 1) * cw], meta
    return np.array(Image.open(spec).convert("RGBA")), {}


def main() -> int:
    clip, after, holds = sys.argv[1], int(sys.argv[2]), json.loads(sys.argv[3])
    srcs = sys.argv[4:]
    ORIG.mkdir(parents=True, exist_ok=True)
    jp, sp = CLIPS / f"{clip}.json", STRIPS / f"{clip}.png"
    if not (ORIG / sp.name).exists():
        shutil.copy(sp, ORIG / sp.name)
        shutil.copy(jp, ORIG / jp.name)
    info = json.loads((ORIG / jp.name).read_text(encoding="utf-8"))
    strip = np.array(Image.open(ORIG / sp.name).convert("RGBA"))
    cw, ch = info["cell"]
    n = len(info["holds"])
    assert sum(holds) == sum(info["holds"]), (sum(holds), sum(info["holds"]))
    assert len(holds) == n + len(srcs)
    idle = np.array(Image.open(STRIPS / "idle.png").convert("RGBA"))
    cols = np.array(sorted({tuple(int(v) for v in p) for p in idle[idle[..., 3] > 127][:, :3]}), dtype=np.uint8)
    cells = [strip[:ch, i * cw:(i + 1) * cw] for i in range(n)]
    new, metas, names = [], [], []
    for k, s in enumerate(srcs):
        a, meta = cell_of(s, cw, ch)
        assert a.shape[:2] == (ch, cw), (s, a.shape)
        snapped = ins.snap(a, cols)
        snapped, nk = speck.clean(snapped, cw)
        changed = int((np.abs(snapped.astype(int) - a.astype(int)).sum(-1) > 0).sum())
        name = f"{clip}_r23_in{after + 1}_{k}.png"
        WIP.mkdir(parents=True, exist_ok=True)
        Image.fromarray(snapped).save(WIP / name)
        new.append(snapped)
        metas.append(meta)
        names.append(name)
        print(f"{s}: {int((snapped[..., 3] > 0).sum())} px, {nk} speck px cleaned, {changed} px changed by the snap")
    cells = cells[:after + 1] + new + cells[after + 1:]
    out = np.zeros((ch, cw * len(cells), 4), np.uint8)
    for i, c in enumerate(cells):
        out[:, i * cw:(i + 1) * cw] = c
    Image.fromarray(out).save(sp)
    dr = info.get("drawings", [])
    add = [{"name": f"r23_inbetween_{k}", "src": f"r23/inbetween/{nm}", "hold": 0, "from": s} for k, (nm, s) in enumerate(zip(names, srcs))]
    if dr:
        dr = dr[:after + 1] + add + dr[after + 1:]
        for d, h in zip(dr, holds):
            d["hold"] = h
        info["drawings"] = dr
    info["holds"] = holds
    for key in ("feet_x", "rear_x", "front_foot_x", "names"):
        if key in info and isinstance(info[key], list) and len(info[key]) == n:
            v = info[key]
            fill = [m.get(key, v[max(after, 0)]) for m in metas]
            info[key] = v[:after + 1] + fill + v[after + 1:]
    jp.write_text(json.dumps(info, indent=1), encoding="utf-8")
    print(f"{clip}: {n} -> {len(cells)} drawings, holds {holds}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
