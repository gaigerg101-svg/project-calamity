#!/usr/bin/env python3
"""clip_measure: the costume and pop numbers of every hero clip strip (Run 10 lane A).

    python -I tools/pixellab/pops/clip_measure.py [clip ...] [--json out.json]

Per drawing (anchor-relative, facing right): body px, height, leather px (3b221f / 6b4230 / 9c6a42), gold trim px (b08d57), colours
the idle never uses, centroid; per clip the worst centroid jump between consecutive drawings (audit V11, pop > 6 px).
The idle key is the reference: 84 leather, 22 trim. Nothing here runs in the game.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[3]
CLIPS = ROOT / "data" / "anim" / "hero_pl"
STRIPS = ROOT / "assets" / "approved" / "hero_pl"
LEATHER = {(0x3B, 0x22, 0x1F), (0x6B, 0x42, 0x30), (0x9C, 0x6A, 0x42)}
TRIM = {(0xB0, 0x8D, 0x57)}


def rgbset(a: np.ndarray, cols: set) -> np.ndarray:
    m = np.zeros(a.shape[:2], bool)
    for c in cols:
        m |= (a[..., 0] == c[0]) & (a[..., 1] == c[1]) & (a[..., 2] == c[2])
    return m & (a[..., 3] > 127)


def idle_colours() -> set:
    a = np.array(Image.open(STRIPS / "idle.png").convert("RGBA"))
    op = a[..., 3] > 127
    return {tuple(int(v) for v in p) for p in a[op][:, :3]}


def drawings(clip: str) -> tuple[list[np.ndarray], dict]:
    info = json.loads((CLIPS / f"{clip}.json").read_text(encoding="utf-8"))
    strip = np.array(Image.open(STRIPS / f"{clip}.png").convert("RGBA"))
    cw, ch = info["cell"]
    n = len(info["holds"])
    return [strip[:ch, i * cw:(i + 1) * cw] for i in range(n)], info


def measure(f: np.ndarray, anchor: tuple[int, int], idle_cols: set) -> dict:
    op = f[..., 3] > 127
    ys, xs = np.nonzero(op)
    if len(xs) == 0:
        return {"px": 0}
    cols = f[op][:, :3]
    alien = sum(1 for c in map(tuple, cols.tolist()) if c not in idle_cols)
    return {
        "px": int(op.sum()), "h": int(ys.max() - ys.min() + 1), "top": int(ys.min() - anchor[1]), "bot": int(ys.max() - anchor[1]),
        "leather": int(rgbset(f, LEATHER).sum()), "trim": int(rgbset(f, TRIM).sum()), "alien": int(alien),
        "cx": round(float(xs.mean() - anchor[0]), 2), "cy": round(float(ys.mean() - anchor[1]), 2),
    }


def clip_report(clip: str, idle_cols: set) -> dict:
    frs, info = drawings(clip)
    anc = (int(info["anchor"][0]), int(info["anchor"][1]))
    rows = [measure(f, anc, idle_cols) for f in frs]
    jumps = []
    for a, b in zip(rows, rows[1:]):
        if a.get("px") and b.get("px"):
            jumps.append(round(float(np.hypot(b["cx"] - a["cx"], b["cy"] - a["cy"])), 2))
    if info.get("loop") and len(rows) > 1 and rows[0].get("px") and rows[-1].get("px"):
        jumps.append(round(float(np.hypot(rows[0]["cx"] - rows[-1]["cx"], rows[0]["cy"] - rows[-1]["cy"])), 2))
    return {"clip": clip, "holds": info["holds"], "rows": rows, "jumps": jumps, "max_jump": max(jumps) if jumps else 0.0}


def all_clips() -> list[str]:
    out = []
    for p in sorted(CLIPS.glob("*.json")):
        try:
            info = json.loads(p.read_text(encoding="utf-8"))
        except Exception:
            continue
        if isinstance(info, dict) and "cell" in info and "holds" in info and "dirs" not in info and (STRIPS / f"{p.stem}.png").exists():
            out.append(p.stem)
    return out


def main() -> int:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    out = None
    for a in sys.argv[1:]:
        if a.startswith("--json="):
            out = a.split("=", 1)[1]
    clips = args or all_clips()
    ic = idle_colours()
    reps = [clip_report(c, ic) for c in clips]
    for r in reps:
        lea = [x.get("leather", 0) for x in r["rows"]]
        tri = [x.get("trim", 0) for x in r["rows"]]
        px = [x.get("px", 0) for x in r["rows"]]
        hh = [x.get("h", 0) for x in r["rows"]]
        al = [x.get("alien", 0) for x in r["rows"]]
        print(f"{r['clip']:<28} n={len(px):2d} px {min(px)}-{max(px)} h {min(hh)}-{max(hh)} leather {min(lea)}-{max(lea)} trim {min(tri)}-{max(tri)} alien<={max(al)} pop {r['max_jump']:.1f}")
    if out:
        Path(out).parent.mkdir(parents=True, exist_ok=True)
        Path(out).write_text(json.dumps(reps, indent=1), encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())
