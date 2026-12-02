"""Run 45 lane B: the head-to-body join of the new Rot Serpent body, measured at every drawing (13 angles x left / right x every face row).

python tools/r45b/body_join_check.py [--out proofs/r45/b/serpent_join.txt]

For each column of assets/bosses/r36_serpent/heads.png (rows 0-2: closed, open, hurt) and heads_death.png (rows 0-3: beaten, slack, dead, hurt-cut) the head's drawing is read as its alpha: along the head's own axis (hdir, at that angle)
  rear      the rearmost pixel, px behind the pivot (negative = behind)
  w_rear    the head's width across its axis 4 px in front of that rear edge (the neck)
The tube (game/bosses/forest/serpent_tube.gd) starts `join_back` px behind the pivot (inside the head) and runs backwards. The join is GOOD when
  1. the start lies in front of the head's rear edge (the cut end is hidden under the head),
  2. the tube is as wide as the neck where the head's rear edge meets it: |2 r(s_rear) - w_rear| <= 4 px (no step, no pinch),
  3. the head is wider than the tube at the start (nothing of the cut end shows at the sides): w(start) >= 2 r(0) + 2.
Exit code 1 and a FAIL line if any drawing breaks a rule.
"""
from __future__ import annotations

import math
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
ART = ROOT / "assets" / "bosses" / "r36_serpent"
SRC = (ROOT / "game" / "bosses" / "forest" / "serpent_tube.gd").read_text(encoding="utf-8")
CELL = 192


def const(name: str) -> float:
    m = re.search(rf"const {name}: float = (-?[0-9.]+)", SRC)
    assert m, name
    return float(m.group(1))


JOIN = const("JOIN_BACK")
JOIN_DEATH = const("JOIN_BACK_DEATH")
R_ADD_ROWS = [float(x) for x in re.search(r"const R_ADD_ROWS: Array\[float\] = \[([^\]]*)\]", SRC).group(1).split(",")]
PROFILE = [tuple(float(x) for x in m) for m in re.findall(r"Vector2\(([0-9.]+), ([0-9.]+)\)", re.search(r"const PROFILE.*", SRC).group(0))]


def radius(s: float) -> float:
    r = PROFILE[0][1]
    for (s0, r0), (s1, r1) in zip(PROFILE, PROFILE[1:]):
        if s >= s0:
            r = r0 + (r1 - r0) * min(max((s - s0) / max(s1 - s0, 0.001), 0.0), 1.0)
    return r


def smooth(e0: float, e1: float, x: float) -> float:
    t = min(max((x - e0) / (e1 - e0), 0.0), 1.0)
    return t * t * (3 - 2 * t)


def main() -> int:
    out_path = None
    if "--out" in sys.argv:
        out_path = Path(sys.argv[sys.argv.index("--out") + 1])
    lines: list[str] = []
    bad = 0
    for fname, rows, death in (("heads.png", 3, False), ("heads_death.png", 4, True)):
        im = np.array(Image.open(ART / fname).convert("RGBA"))
        jb = JOIN_DEATH if death else JOIN
        lines.append(f"{fname}: join_back {jb:+.0f} px")
        for row in range(rows):
            radd = R_ADD_ROWS[row] if death else 0.0
            for k in range(26):
                sub = im[row * CELL:(row + 1) * CELL, k * CELL:(k + 1) * CELL]
                ys, xs = np.where(sub[..., 3] > 0)
                if len(xs) == 0:
                    continue
                left = k >= 13
                ang = math.radians((k % 13) * 15 - 90)
                d = np.array([math.cos(ang) * (-1 if left else 1), math.sin(ang)])
                n = np.array([-d[1], d[0]])
                P = np.stack([xs - CELL / 2 + 0.5, ys - CELL / 2 + 0.5], 1)
                t = P @ d
                w = P @ n

                def width(at: float) -> float:
                    sel = np.abs(t - at) < 1.5
                    return float(w[sel].max() - w[sel].min() + 1) if sel.any() else 0.0

                rear = float(t.min())
                w_rear = width(rear + 4)
                start_t = -jb
                s_rear = max(0.0, start_t - rear)  # arc from the start to the head's rear edge (the tube runs backwards)
                dia = 2 * (radius(s_rear) + radd * (1 - smooth(0, 50, s_rear)))
                dia0 = 2 * (radius(0) + radd)
                w_start = width(start_t)
                ok1 = start_t >= rear
                ok2 = abs(dia - w_rear) <= 4.0
                ok3 = w_start >= dia0 + 2.0
                if not (ok1 and ok2 and ok3):
                    bad += 1
                    lines.append(f"  FAIL {fname} row {row} col {k:2d}: rear {rear:6.1f} start {start_t:5.1f} tube {dia:4.1f} vs neck {w_rear:4.1f} | head at start {w_start:4.1f} vs tube {dia0:4.1f} [{'' if ok1 else 'start-behind-rear '}{'' if ok2 else 'width-step '}{'' if ok3 else 'cut-end-shows'}]")
        lines.append(f"  {rows * 26} drawings read ({rows} face rows)")
    lines.append("JOIN " + ("FAIL %d" % bad if bad else "OK: every drawing at every angle"))
    text = "\n".join(lines)
    print(text)
    if out_path:
        out_path.parent.mkdir(parents=True, exist_ok=True)
        out_path.write_text(text + "\n", encoding="utf-8")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
