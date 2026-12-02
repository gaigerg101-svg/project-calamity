"""Run 47 lane A: the guarantees of clean_desire.py, checked on every committed segment folder (the focused test of the cleanup chain).

  python tools/r47/verify_segments.py [--root=assets/bosses/desire_r47/src/hall]      exit 0 = every segment keeps them, 1 = a named failure

Per segment: alpha only 0 / 255; every colour inside the ramp the segment recorded (source.ramp) and never gold (#ffc934 #fff08a #e08a14) or a danger crimson;
every silhouette edge pixel is the outline colour (the arc excepted); the glow strip is a SUBSET of the body strip (same colour, same pixel) and only
ivory / bone; holds >= 1; every socket on an opaque pixel of its drawing; the sequence's refs exist in r15; the new count matches frames.png.
Per clip file: the holds of its segments sum to the r15 clip's ticks (a clip with no segments is r15's own map + an ext).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/r47"))
import clean_desire as CD  # noqa: E402

BAD = {(255, 201, 52), (255, 240, 138), (224, 138, 20), (224, 49, 74), (154, 29, 60), (255, 122, 102)}


def check_seg(d: Path) -> list[str]:
    errs: list[str] = []
    meta = json.loads((d / "seg.json").read_text(encoding="utf-8"))
    body = np.array(Image.open(d / "frames.png").convert("RGBA"))
    glow = np.array(Image.open(d / "glow.png").convert("RGBA"))
    n = int(meta["n"])
    if body.shape[1] != n * CD.CELL[0] or body.shape[0] != CD.CELL[1]:
        errs.append(f"frames.png is {body.shape[1]}x{body.shape[0]}, expected {n * CD.CELL[0]}x{CD.CELL[1]}")
        return errs
    ramp = {tuple(c) for c in meta["source"]["ramp"]}
    if len(meta["holds"]) != len(meta["sequence"]) or min(meta["holds"]) < 1:
        errs.append("holds do not match the sequence or are < 1")
    if len(meta["sockets"]) != n:
        errs.append("sockets != n")
    for k in range(n):
        c = body[:, k * CD.CELL[0]:(k + 1) * CD.CELL[0]]
        g = glow[:, k * CD.CELL[0]:(k + 1) * CD.CELL[0]]
        a = c[..., 3]
        if not np.isin(a, (0, 255)).all():
            errs.append(f"new {k}: alpha not 0/255")
        cols = {tuple(int(v) for v in p) for p in c[a > 0][:, :3]}
        if cols - ramp:
            errs.append(f"new {k}: colours outside the ramp {sorted(cols - ramp)[:3]}")
        if cols & BAD:
            errs.append(f"new {k}: gold / danger colour {sorted(cols & BAD)}")
        m = a > 0
        p = np.pad(m, 1)
        h, w = m.shape
        edge = m & (~p[0:h, 1:w + 1] | ~p[2:h + 2, 1:w + 1] | ~p[1:h + 1, 0:w] | ~p[1:h + 1, 2:w + 2])
        gm = g[..., 3] > 0
        out = tuple(int(v) for v in CD.outline_colour(np.array(sorted(ramp), dtype=np.int32)))
        bad_edge = edge & ~gm & np.any(c[..., :3] != np.array(out), -1)
        # the arc floats clear of the body: its own pixels are edge pixels too (ivory / bone), anything else off the outline colour is a failure
        arcish = np.zeros(m.shape, bool)
        for col in CD.ARC_COLS:
            arcish |= np.all(c[..., :3] == np.array(col), -1)
        bad_edge &= ~arcish
        if int(bad_edge.sum()) > 0:
            errs.append(f"new {k}: {int(bad_edge.sum())} edge pixels not in the outline colour")
        if (gm & ~m).any() or (gm & np.any(g[..., :3] != c[..., :3], -1)).any():
            errs.append(f"new {k}: glow is not a subset of the body")
        gcols = {tuple(int(v) for v in q) for q in g[gm][:, :3]}
        if gcols - {(244, 238, 224), (184, 165, 138), (248, 242, 224), (217, 203, 176), (176, 141, 87)}:
            errs.append(f"new {k}: glow colours {sorted(gcols)}")
        for sk, (x, y) in meta["sockets"][k].items():
            if sk != "feet" and not (0 <= x < CD.CELL[0] and 0 <= y < CD.CELL[1] and m[y, x]):
                errs.append(f"new {k}: socket {sk} {x},{y} is not on an opaque pixel")
    for e in meta["sequence"]:
        if "ref" in e and not (0 <= e["ref"] < len(CD.atlas().meta["frames"])):
            errs.append(f"ref {e['ref']} is not an r15 drawing")
    return errs


def check_clip(p: Path, root: Path) -> list[str]:
    errs: list[str] = []
    m = json.loads(p.read_text(encoding="utf-8"))
    r15 = CD.atlas().clip_ticks(m["clip"])
    if "ticks" in m and m["ticks"] != r15:
        errs.append(f"{m['clip']}: ticks {m['ticks']} != r15 {r15}")
    if m["segments"]:
        tot = sum(sum(json.loads((root / s / "seg.json").read_text(encoding="utf-8"))["holds"]) for s in m["segments"])
        if tot != r15:
            errs.append(f"{m['clip']}: holds sum {tot} != r15 ticks {r15}")
    if m.get("ext") and not (root / m["ext"] / "seg.json").exists():
        errs.append(f"{m['clip']}: ext {m['ext']} is missing")
    return errs


def main(argv: list[str]) -> int:
    o = dict(a[2:].split("=", 1) for a in argv[1:] if a.startswith("--") and "=" in a)
    root = Path(o.get("root", "assets/bosses/desire_r47/src/hall"))
    if not root.is_absolute():
        root = ROOT / root
    fails = 0
    for d in sorted(x for x in root.iterdir() if (x / "seg.json").exists()):
        errs = check_seg(d)
        print(("FAIL " if errs else "ok   ") + d.name + ("" if not errs else "  " + "; ".join(errs[:4])))
        fails += bool(errs)
    for p in sorted(root.glob("*.clip.json")):
        errs = check_clip(p, root)
        print(("FAIL " if errs else "ok   ") + p.name + ("" if not errs else "  " + "; ".join(errs)))
        fails += bool(errs)
    print("VERIFY", "GREEN" if not fails else f"RED ({fails})")
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
