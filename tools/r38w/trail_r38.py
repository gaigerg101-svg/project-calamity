"""Run 38 W: the Trail's bands without boxes (docs/goal38/WORLD_RULES.md R4/R5/R6), written beside Run 37's (never over them):
  art/arenas/snow/trail/near_r38.png        the near band with a rolling ground edge (0-14 px hills, a lit lip) and its floating rock pieces GROUNDED (the gap under a piece's flat bottom is filled
                                            with its own bottom colour dissolving into the ground by a Bayer step): no flat horizon line, no hovering rectangles
  art/arenas/snow/trail/front/branch38_N.png the front fir branches: 260 rows longer UP so their flat top is never in the view whatever the camera height, and their bottom edge
                                            dissolves (Bayer) instead of a ruler cut
  art/arenas/snow/trail/layers_r38.json     Run 37's layers with those two swapped in (and the branch y moved up by the extension)
  python tools/r38w/trail_r38.py
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r37a"))
from snowkit import hx  # noqa: E402

DIR = ROOT / "art" / "arenas" / "snow" / "trail"
BAY = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], dtype=np.float32) / 16.0
EXT = 260


def near_r38() -> None:
    im = np.array(Image.open(DIR / "near.png").convert("RGBA"))
    h, w = im.shape[:2]
    navy = hx("131833").astype(np.uint8)
    lip1, lip2 = hx("2c3764").astype(np.uint8), hx("222b54").astype(np.uint8)
    xs = np.arange(w)
    hill = np.clip(7 + 5 * np.sin(xs / 71.0) + 4 * np.sin(xs / 23.0 + 1.0) + 3 * np.sin(xs / 9.0), 0, 14).astype(int)
    top = 470 - hill
    ground = np.zeros((h, w), dtype=bool)
    for x in range(w):
        t = int(top[x])
        for r in range(t, 470):
            if im[r, x, 3] == 0:
                im[r, x, :3] = navy
                im[r, x, 3] = 255
                ground[r, x] = True
    # a lit lip on the rolling edge (only where the ground itself is the top pixel)
    for x in range(w):
        t = int(top[x])
        if t < 470 and ground[t, x]:
            im[t, x, :3] = lip1
            if t + 1 < h and ground[t + 1, x]:
                im[t + 1, x, :3] = lip2
    # skirts: a floating piece's flat bottom is joined to the ground
    grounded = 0
    for x in range(w):
        t = int(top[x])
        r = t - 1
        while r > t - 71 and im[r, x, 3] == 0:
            r -= 1
        if r <= t - 71 or r == t - 1 or im[r, x, 3] == 0:
            continue
        if (im[r, x, :3] == navy).all():
            continue
        gap = t - 1 - r
        c0 = im[r, x, :3].copy()
        for k in range(1, gap + 1):
            f = k / float(gap + 1)
            keep = BAY[(r + k) % 4, x % 4] >= f
            im[r + k, x, :3] = c0 if keep else navy
            im[r + k, x, 3] = 255
        grounded += 1
    Image.fromarray(im).save(DIR / "near_r38.png", optimize=True)
    print("near_r38: rolling ground, %d columns grounded" % grounded)


def heal_skyline(name: str, thresh: int = 8, slope: float = 1.0, reach: int = 110) -> int:
    """A band's skyline never steps: where two adjacent columns' tops differ by >= thresh px, the HIGHER side is carved down to the lower one's top and rises back at `slope` px a column
    (a flank, not a wall): the pasted pieces' vertical ends become valleys. Writes <name>_r38.png."""
    a = np.array(Image.open(DIR / (name + ".png")).convert("RGBA"))
    h, w = a.shape[:2]
    op = a[..., 3] > 0
    top = np.where(op.any(0), op.argmax(0), h)
    jumps = 0
    for x in range(w - 1):
        t0, t1 = int(top[x]), int(top[x + 1])
        if t0 >= h or t1 >= h or abs(t0 - t1) < thresh:
            continue
        jumps += 1
        if t1 < t0:  # the right side is higher: carve columns x+1 ...
            for k in range(reach):
                c = x + 1 + k
                if c >= w:
                    break
                lim = int(t0 - slope * (k + 1))
                if lim <= top[c]:
                    break
                a[int(top[c]):lim, c, 3] = 0
                top[c] = lim
        else:  # the left side is higher: carve columns x, x-1 ...
            for k in range(reach):
                c = x - k
                if c < 0:
                    break
                lim = int(t1 - slope * (k + 1))
                if lim <= top[c]:
                    break
                a[int(top[c]):lim, c, 3] = 0
                top[c] = lim
    a[a[..., 3] == 0, :3] = 0
    Image.fromarray(a).save(DIR / (name + "_r38.png"), optimize=True)
    return jumps


def branches_r38() -> list[str]:
    names = []
    for i in range(5):
        a = np.array(Image.open(DIR / "front" / ("branch_%d.png" % i)).convert("RGBA"))
        h, w = a.shape[:2]
        out = np.zeros((h + EXT, w, 4), dtype=np.uint8)
        out[EXT:] = a
        row0 = a[0, :, 3] > 0
        x = 0
        while x < w:
            if row0[x]:
                y1 = x
                while y1 + 1 < w and row0[y1 + 1]:
                    y1 += 1
                if y1 - x + 1 >= 5:  # the trunk (a run 5+ px wide in the top row): it climbs off the top, no mirrored boughs
                    out[:EXT, x:y1 + 1] = a[0, x:y1 + 1][None, :, :]
                x = y1 + 1
            else:
                x += 1
        # the bottom edge dissolves: the last 22 rows keep each pixel by a Bayer step
        for r in range(h + EXT - 22, h + EXT):
            f = (h + EXT - r) / 22.0
            for x in range(w):
                if BAY[r % 4, x % 4] >= f:
                    out[r, x, 3] = 0
        out[..., 3] = np.where(out[..., 3] > 127, 255, 0)
        out[out[..., 3] == 0, :3] = 0
        nm = "branch38_%d.png" % i
        Image.fromarray(out).save(DIR / "front" / nm, optimize=True)
        names.append(nm)
    return names


def layers_r38(names: list[str]) -> None:
    d = json.loads((DIR / "layers.json").read_text(encoding="utf-8"))
    for ly in d["layers"]:
        if ly["id"] in ("far", "mid"):
            ly["path"] = "res://art/arenas/snow/trail/%s_r38.png" % ly["id"]
        if ly["id"] == "near":
            ly["path"] = "res://art/arenas/snow/trail/near_r38.png"
    d["layers"] = [ly for ly in d["layers"] if not ly["id"].startswith("front_branch_")]  # R38: no front fir branches: their flat top and bottom cuts showed mid-screen whatever the camera (extended trunks and mirrored boughs were tried and were worse)
    d["_about"] = "Run 38 W: Run 37's bands with the grounded near band and the extended front branches (tools/r38w/trail_r38.py)."
    (DIR / "layers_r38.json").write_text(json.dumps(d, indent=1), encoding="utf-8")


def main() -> int:
    near_r38()
    for nm in ("far", "mid"):
        print(nm, "skyline jumps healed:", heal_skyline(nm))
    names = []
    layers_r38(names)
    print("front:", names)
    return 0


if __name__ == "__main__":
    sys.exit(main())
