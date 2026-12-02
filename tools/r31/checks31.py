"""Run 31 (the lead): "background you collide with" (GG note 15: the big trunk after the boss "looks like it's part of the background yet
you're running into it").

  python tools/r31/checks31.py bgwall <dir> [<dir>...] [--json=<out>]

Input: a capture dir from tools/r30/col_strip.tscn or col_space.tscn (frames.json + colliders.json, see tools/r30/checks30.py).
For every solid (not one-way) collider that is a wall or a block (its on-screen part >= 12 px wide, >= 40 px tall and taller than wide; floors and
ledges are checks30's "invisible"), the painted luma INSIDE it is compared with the luma of the band beside it (8 px left and right, same rows: the
far band the eye reads it against). |inside - beside| < 6 AND inside's hue/sat within 0.08 of beside -> FAIL "reads as background".
Exit 1 = a FAIL.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "r30"))
import checks30 as c30  # noqa: E402

LUMA_D = 6.0
SAT_D = 0.08
MIN_W = 12
MIN_H = 24
FLANK = 8


def _hsv(img: Image.Image) -> np.ndarray:
    return np.asarray(c30.native(img).convert("HSV"), dtype=np.float32) / 255.0


def bgwall(d: Path, res: c30.Res) -> None:
    frames, cols = c30.load_dir(d)
    if not cols:
        res.add("bgwall", "WARN", str(d), "no colliders.json")
        return
    flagged: set[str] = set()
    for f in frames:
        p = d / f["file"]
        if not p.exists():
            continue
        im = Image.open(p)
        L = c30.luma(c30.native(im))
        H = _hsv(im)
        cl, ct = float(f.get("cam_left", 0)), float(f.get("cam_top", 0))
        for c in cols:
            if c.get("one_way"):
                continue
            pts = c.get("pts", [])
            if len(pts) < 3 or min(q[1] for q in pts) <= -100:
                continue  # a space's bound wall reaching into the sky (Floor/@CollisionShape2D at y -200): the edge of the level, not a thing
            xs = [q[0] - cl for q in pts]
            ys = [q[1] - ct for q in pts]
            x0, x1 = int(max(0, min(xs))), int(min(640, max(xs)))
            y0, y1 = int(max(0, min(ys))), int(min(356, max(ys)))
            if x1 - x0 < MIN_W or y1 - y0 < MIN_H:
                continue
            if y0 > 360 - 30 or (y1 - y0) < 40 or (y1 - y0) < (x1 - x0):
                continue  # floors and ledges (wider than tall): the walk line is checks30's "invisible"; this check is for walls and trunks
            inside = L[y0 + 2:y1 - 2, x0 + 2:x1 - 2]
            lf = L[y0:y1, max(0, x0 - FLANK):x0]
            rf = L[y0:y1, x1:min(640, x1 + FLANK)]
            if inside.size == 0 or (lf.size + rf.size) == 0:
                continue  # fills the screen side to side: no band beside it to compare
            beside = np.concatenate([a.ravel() for a in (lf, rf) if a.size])
            si = float(H[y0 + 2:y1 - 2, x0 + 2:x1 - 2, 1].mean())
            sb = float(np.concatenate([a.ravel() for a in (H[y0:y1, max(0, x0 - FLANK):x0, 1], H[y0:y1, x1:min(640, x1 + FLANK), 1]) if a.size]).mean())
            dl = abs(float(inside.mean()) - float(beside.mean()))
            key = f"{min(q[0] for q in pts):.0f},{min(q[1] for q in pts):.0f}"
            if key in flagged:
                continue
            if dl < LUMA_D and abs(si - sb) < SAT_D:
                flagged.add(key)
                res.add("bgwall", "FAIL", f'{d.name}/{f["file"]}', f"collider at world {key} ({x1 - x0}x{y1 - y0} px on screen) reads as background: luma diff {dl:.1f}, sat diff {abs(si - sb):.2f}")
            else:
                res.add("bgwall", "PASS", f'{d.name}/{key}', f"luma diff {dl:.1f}")


def main(argv: list[str]) -> int:
    js = next((a[7:] for a in argv if a.startswith("--json=")), "")
    args = [a for a in argv if not a.startswith("--")]
    if len(args) < 2 or args[0] != "bgwall":
        print(__doc__)
        return 2
    res = c30.Res()
    for t in args[1:]:
        bgwall(Path(t), res)
    for r in res.rows:
        if r["level"] != "PASS":
            print(f'{r["level"]:5} {r["check"]:7} {r["what"]}: {r["detail"]}')
    npass = sum(1 for r in res.rows if r["level"] == "PASS")
    print(f"R31 CHECKS bgwall: {res.fails()} FAIL, {npass} PASS")
    if js:
        Path(js).write_text(json.dumps(res.rows, indent=1), encoding="utf-8")
    return 1 if res.fails() else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
