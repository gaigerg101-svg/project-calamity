"""Run 51 lead (from tools/r50r/pop_finder.py): a drawing the finder cannot load is counted and FAILS (exit 2), never skipped; --json writes the worst pop per kind.
Run 50 R: find what still POPS at game speed, from the in-game log (tools/r50r/gait_log.gd): for every pair of neighbouring ticks, the two drawings the
game showed, mirrored by their facing and placed at their real body position, compared as silhouettes (the Hausdorff distance between the outlines,
px): a large value between two ticks is a pop the player sees (a cut, a skipped drawing, a jump between clips). Hit-stop repeats (the same tick logged
twice) are skipped. Prints the worst pairs and the worst kinds of transition.

  python tools/r50r/pop_finder.py <log> [--top 25] [--min 12]
"""
from __future__ import annotations

import argparse
from pathlib import Path

import numpy as np
from scipy import ndimage

import ingame_strip as IS


def silhouette(r: dict) -> tuple[np.ndarray, int, int] | None:
    c = IS.clip(r["tex"])
    if c is None:
        return None
    im, d = c
    cw, ch = d["cell"]
    cols = max(1, im.width // cw)
    f = max(0, min(r["f"], d["frames"] - 1))
    a = np.array(im.crop(((f % cols) * cw, (f // cols) * ch, (f % cols + 1) * cw, (f // cols + 1) * ch)))[..., 3] > 0
    ax, gy = int(d.get("anchor_x", 128)), int(d.get("ground_y", 146))
    if r["flip"]:
        a = a[:, ::-1]
        ax = cw - ax
    # the drawing's origin (anchor column, feet row) goes on the body position
    return a, int(round(r["x"])) - ax, int(round(r["y"])) - gy


def hausdorff(a: tuple, b: tuple) -> float:
    (ma, xa, ya), (mb, xb, yb) = a, b
    x0, y0 = min(xa, xb), min(ya, yb)
    x1 = max(xa + ma.shape[1], xb + mb.shape[1])
    y1 = max(ya + ma.shape[0], yb + mb.shape[0])
    A = np.zeros((y1 - y0, x1 - x0), bool)
    B = np.zeros_like(A)
    A[ya - y0:ya - y0 + ma.shape[0], xa - x0:xa - x0 + ma.shape[1]] = ma
    B[yb - y0:yb - y0 + mb.shape[0], xb - x0:xb - x0 + mb.shape[1]] = mb
    if not A.any() or not B.any():
        return 0.0
    ea = A & ~ndimage.binary_erosion(A)
    eb = B & ~ndimage.binary_erosion(B)
    da = ndimage.distance_transform_edt(~eb)
    db = ndimage.distance_transform_edt(~ea)
    return float(max(da[ea].max(), db[eb].max()))


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("log")
    ap.add_argument("--top", type=int, default=25)
    ap.add_argument("--min", type=float, default=12.0)
    ap.add_argument("--json", default="")
    a = ap.parse_args()
    rows = IS.read(Path(a.log))
    pairs = []
    cache: dict[tuple, tuple | None] = {}
    unloadable: dict[str, int] = {}
    for p, q in zip(rows, rows[1:]):
        if q["t"] == p["t"] or q["t"] != p["t"] + 1:
            continue  # hit-stop repeat, or a gap (a new fight)
        if (p["tex"], p["f"], p["flip"]) == (q["tex"], q["f"], q["flip"]):
            continue  # the same drawing held: only the body moved
        ka = (p["tex"], p["f"], p["flip"])
        kb = (q["tex"], q["f"], q["flip"])
        sa = cache[ka] if ka in cache else cache.setdefault(ka, silhouette(p))
        sb = cache[kb] if kb in cache else cache.setdefault(kb, silhouette(q))
        if sa is None or sb is None:
            for r0, s0 in ((p, sa), (q, sb)):
                if s0 is None and r0["tex"] != "-":
                    unloadable[r0["tex"]] = unloadable.get(r0["tex"], 0) + 1
            continue
        if "sx" in p and "sx" in q:  # the sprite's real top-left (offsets such as a flight's body-middle origin included)
            da = (sa[0], int(round(p["sx"])), int(round(p["sy"])))
            db = (sb[0], int(round(q["sx"])), int(round(q["sy"])))
        else:
            da = (sa[0], int(round(p["x"])) - cache_ax(p), int(round(p["y"])) - cache_gy(p))
            db = (sb[0], int(round(q["x"])) - cache_ax(q), int(round(q["y"])) - cache_gy(q))
        h = hausdorff(da, db)
        pairs.append((h, p, q))
    pairs.sort(key=lambda x: -x[0])
    print(f"{len(pairs)} drawing changes measured")
    kinds: dict[str, list[float]] = {}
    for h, p, q in pairs:
        k = f"{p['id']}>{q['id']}" if p["id"] != q["id"] else f"{p['id']} (within)"
        kinds.setdefault(k, []).append(h)
    print("worst transition kinds (count over --min, max px):")
    for k, v in sorted(kinds.items(), key=lambda kv: -max(kv[1]))[:20]:
        over = sum(1 for x in v if x >= a.min)
        print(f"  {k}: {over}/{len(v)} >= {a.min:.0f} px, max {max(v):.1f}")
    print("worst pairs:")
    for h, p, q in pairs[:a.top]:
        print(f"  {h:5.1f} px  t{p['t']} {p['id']} d{p['f']} {'L' if p['flip'] else 'R'} x{p['x']:.0f} -> {q['id']} d{q['f']} {'L' if q['flip'] else 'R'} x{q['x']:.0f}")
    if a.json:
        import json as _j
        Path(a.json).write_text(_j.dumps({"kinds": {k: round(max(v), 1) for k, v in kinds.items()}, "unloadable": unloadable, "changes": len(pairs)}, indent=1), encoding="utf-8")
    if unloadable:
        print("UNLOADABLE (a FAIL, never a skip): " + ", ".join(f"{k} x{n}" for k, n in sorted(unloadable.items())))
        raise SystemExit(2)


def cache_ax(r: dict) -> int:
    c = IS.clip(r["tex"])
    if c is None:
        return 0
    d = c[1]
    ax = int(d.get("anchor_x", 128))
    return int(d["cell"][0]) - ax if r["flip"] else ax


def cache_gy(r: dict) -> int:
    c = IS.clip(r["tex"])
    return int(c[1].get("ground_y", 146)) if c else 0


if __name__ == "__main__":
    main()
