"""Run 47 lane A, Block B: the TRUE form's set_amber with more stages (no PixelLab: the amber is a recolour).

desire_true's own set_amber is 6 drawings (reach_5 recoloured from the bottom up by a straight sweep line: cream -> amber, rose -> dark brown, the outline
-> brown (59,34,31), the halo's two colours -> the two ambers), 6 ticks each = 10 drawings/s, hold 6: under the bar. The recolour is an exact colour-to-colour map
(read off reach_5 -> amber_6, no colour has two targets) and the sweep line sits at y = 126 / 104 / 82 / 59 / 34 / 0 on the old stages. This writes the SAME sweep
with 11 new lines (y 142 -> 28) + the pinned amber_6 (index 29): 12 drawings x 3 ticks = 36 ticks = 20 drawings/s, every colour the old stages already use.

  python tools/r47/build_amber.py [--out=assets/bosses/desire_r47/src]
"""
from __future__ import annotations

import json
import os
import sys
from pathlib import Path

os.environ["R47_ATLAS"] = "true"
import numpy as np  # noqa: E402
from PIL import Image  # noqa: E402

sys.path.insert(0, str(Path(__file__).resolve().parent))
import clean_desire as CD  # noqa: E402

BASE, FULL = 23, 29  # reach_5, amber_6
STEPS = 12  # drawings in the clip = the new ones (STEPS - 1) + amber_6


def sweep_lines(base: np.ndarray, cmap: dict) -> list[int]:
    """The sweep line of each new drawing (rows >= line are amber): chosen so every step recolours the same number of pixels (the bottom rows are thin
    cloth tails, the middle is wings and hair: equal row steps would make the first steps tiny, under the meter's 4 % floor)."""
    opq = base[..., 3] > 0
    ch = np.zeros(opq.shape, bool)
    for y, x in zip(*np.where(opq)):
        ch[y, x] = cmap[tuple(int(v) for v in base[y, x, :3])] != tuple(int(v) for v in base[y, x, :3])
    per_row = ch.sum(1)
    total = int(per_row.sum())
    lines = []
    cum = 0
    k = 1
    for y in range(base.shape[0] - 1, -1, -1):
        cum += int(per_row[y])
        while k < STEPS and cum >= total * k / STEPS:
            lines.append(y)
            k += 1
    return lines


def colour_map(at: "CD.Atlas") -> dict[tuple[int, int, int], tuple[int, int, int]]:
    a, b = at.cell(BASE), at.cell(FULL)
    m: dict[tuple[int, int, int], tuple[int, int, int]] = {}
    for y, x in zip(*np.where(a[..., 3] > 0)):
        k = tuple(int(v) for v in a[y, x, :3])
        v = tuple(int(c) for c in b[y, x, :3])
        assert m.setdefault(k, v) == v, f"colour {k} has two amber targets"
    return m


def stage(base: np.ndarray, cmap: dict, line: int) -> np.ndarray:
    out = base.copy()
    opq = base[..., 3] > 0
    for y in range(line, base.shape[0]):
        for x in np.where(opq[y])[0]:
            out[y, x, :3] = cmap[tuple(int(v) for v in base[y, x, :3])]
    return out


def main(argv: list[str]) -> int:
    o = dict(a[2:].split("=", 1) for a in argv[1:] if a.startswith("--") and "=" in a)
    out_root = Path(o.get("out", str(CD.DEFAULT_OUT)))
    if not out_root.is_absolute():
        out_root = CD.ROOT / out_root
    at = CD.atlas()
    cmap = colour_map(at)
    base = at.cell(BASE)
    LINES = sweep_lines(base, cmap)
    gmask = at.glow_cell(BASE)[..., 3] > 0
    body, glow = [], []
    for ln in LINES:
        s = stage(base, cmap, ln)
        g = np.zeros_like(s)
        g[gmask] = s[gmask]
        body.append(s)
        glow.append(g)
    seg = "amber_sweep"
    d = out_root / "true" / seg
    d.mkdir(parents=True, exist_ok=True)
    Image.fromarray(np.concatenate(body, 1)).save(d / "frames.png")
    Image.fromarray(np.concatenate(glow, 1)).save(d / "glow.png")
    sk = at.sockets(BASE)
    n = len(body)
    meta = {"id": seg, "clip": "set_amber", "form": "true", "cell": list(CD.CELL), "anchor": list(CD.ANCHOR), "n": n, "pin_first": BASE, "pin_last": FULL,
            "sequence": [{"new": i} for i in range(n)] + [{"ref": FULL}], "holds": [3] * (n + 1), "hold_range": None,
            "sockets": [{k: list(v) for k, v in sk.items()} for _ in range(n)], "kind": "motion",
            "source": {"tool": "procedural recolour (no model)", "cleanup": "tools/r47/build_amber.py", "lines": LINES, "from": "desire_true reach_5 -> amber_6 colour map"}}
    (d / "seg.json").write_text(json.dumps(meta, separators=(",", ":")), encoding="utf-8")
    CD.write_clip("set_amber", "true", [seg], None, False, "motion", out_root)
    print(f"set_amber: {n} new + amber_6, {sum(meta['holds'])} ticks")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
