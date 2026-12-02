"""Run 48 lane A: extra halo arcs in the Hall's new drawings (Run 47's cleaner erases ONE model arc, the one nearest the predicted socket, and stamps
r15's; a model that drew two halos (it copies both pinned ends' arcs when they sit apart) keeps the second: cast_b_release 936 / 937 shipped with two).

  python tools/r48a/extra_arcs.py scan [seg ...]       count, per segment drawing, the arc components other than the stamped one (glow.png)
  python tools/r48a/extra_arcs.py fix seg [seg ...]    erase them in frames.png (and the sequence strip/sheet are re-made): a pixel with body
                                                       pixels on both sides takes the most common non-arc colour of its 8 neighbours, the rest goes
                                                       transparent; then Run 47's outline pass
An extra arc = find_arc's shape test (arc colours, 10-45 px, >= 8 wide, <= 8 tall), not the stamped one, over >= 60 % of the stamp's x-range and within 26 px of it vertically.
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

HALL = CD.DEFAULT_OUT / "hall"
CW = CD.CELL[0]


def arcs(a: np.ndarray) -> list[np.ndarray]:
    """find_arc's size and shape test (arc colours, 10-45 px, >= 8 wide, <= 8 tall) WITHOUT its "clear of other colours" test: a second halo the
    model drew over the hair or a wing is ringed by the outline pass, so it always touches other colours (the stamped one floats)."""
    lab, n, _near_other = CD._arc_components(a)
    out = []
    for k in range(1, n + 1):
        comp = lab == k
        ys, xs = np.where(comp)
        if len(xs) < 10 or len(xs) > 45:
            continue
        if (xs.max() - xs.min() + 1) < 8 or (ys.max() - ys.min() + 1) > 8:
            continue
        out.append(comp)
    return out


def extras(body: np.ndarray, glow: np.ndarray) -> list[np.ndarray]:
    g = glow[..., 3] > 0
    if not g.any():
        return []
    gy, gx = np.where(g)
    cy = gy.mean()
    gx0, gx1 = int(gx.min()), int(gx.max())
    stamp = CD._dil8(CD._dil8(g))
    res = []
    for comp in arcs(body):
        if (comp & stamp).any():
            continue
        ys, xs = np.where(comp)
        overlap = min(gx1, int(xs.max())) - max(gx0, int(xs.min())) + 1
        if overlap >= 0.6 * min(gx1 - gx0 + 1, int(xs.max() - xs.min() + 1)) and abs(ys.mean() - cy) <= 26:
            res.append(comp)  # a copy of the halo: the same x-range as the stamp, above or below it (where the other pinned end had its arc)
    return res


def erase(a: np.ndarray, comp: np.ndarray, outline: tuple[int, int, int]) -> np.ndarray:
    out = a.copy()
    m = a[..., 3] > 0
    arcpx = comp.copy()
    h, w = m.shape
    ys, xs = np.where(arcpx)
    for y, x in zip(ys, xs):
        cols: dict[tuple[int, int, int], int] = {}
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                yy, xx = y + dy, x + dx
                if (dy or dx) and 0 <= yy < h and 0 <= xx < w and m[yy, xx] and not arcpx[yy, xx]:
                    c = tuple(int(v) for v in a[yy, xx, :3])
                    cols[c] = cols.get(c, 0) + 1
        inside = (m[max(0, y - 1), x] and m[min(h - 1, y + 1), x] and not arcpx[max(0, y - 1), x] and not arcpx[min(h - 1, y + 1), x]) or \
                 (m[y, max(0, x - 1)] and m[y, min(w - 1, x + 1)] and not arcpx[y, max(0, x - 1)] and not arcpx[y, min(w - 1, x + 1)])
        non_outline = {c: k for c, k in cols.items() if c != outline}
        if inside and (non_outline or cols):
            pick = max(non_outline or cols, key=lambda c: (non_outline or cols)[c])
            out[y, x, :3] = pick
            out[y, x, 3] = 255
        else:
            out[y, x] = 0
    return out


def seg_cells(d: Path) -> tuple[list[np.ndarray], list[np.ndarray]]:
    f = np.array(Image.open(d / "frames.png").convert("RGBA"))
    g = np.array(Image.open(d / "glow.png").convert("RGBA"))
    n = f.shape[1] // CW
    return [f[:, k * CW:(k + 1) * CW].copy() for k in range(n)], [g[:, k * CW:(k + 1) * CW].copy() for k in range(n)]


def main(argv: list[str]) -> int:
    cmd = argv[1] if len(argv) > 1 else "scan"
    want = [a for a in argv[2:] if not a.startswith("--")]
    o = dict(a[2:].split("=", 1) for a in argv[2:] if a.startswith("--") and "=" in a)
    root = CD.DEFAULT_OUT / o.get("phase", "hall")  # --phase=cloister|fall reads another lane's folders (scan only: their owner fixes them)
    if cmd != "scan" and root != HALL:
        raise SystemExit("fix only in the Hall (lane A's folders)")
    segs = [root / s for s in want] if want else sorted(p for p in root.iterdir() if (p / "frames.png").exists())
    total = 0
    for d in segs:
        body, glow = seg_cells(d)
        found = [len(extras(b, g)) for b, g in zip(body, glow)]
        total += sum(found)
        if cmd == "scan":
            if sum(found):
                print(f"{d.name}: extra arcs per drawing {found}")
            continue
        meta = json.loads((d / "seg.json").read_text(encoding="utf-8"))
        outline = tuple(int(v) for v in CD.outline_colour(np.array(meta["source"]["ramp"])))
        for k, (b, g) in enumerate(zip(body, glow)):
            ex = extras(b, g)
            if not ex:
                continue  # untouched drawings stay byte for byte
            gpx = g[..., 3] > 0
            erased = np.zeros(gpx.shape, bool)
            for comp in ex:
                b = erase(b, comp, outline)
                erased |= comp
            near = CD._dil8(CD._dil8(erased)) & ~gpx  # re-outline only around what was erased (the stamped arc is a 1 px line the pass would darken)
            ol = CD.outline_pass(b, outline)
            b[near] = ol[near]
            body[k] = b
        Image.fromarray(np.concatenate(body, 1)).save(d / "frames.png")
        CD.sheet(d)
        CD.strip_png(d)
        left = sum(len(extras(b, g)) for b, g in zip(body, glow))
        print(f"{d.name}: erased {sum(found)} extra arcs, {left} left")
    print(f"total extra arcs {'found' if cmd == 'scan' else 'erased'}: {total} in {len(segs)} segments")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
