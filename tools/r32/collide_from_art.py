"""Run 32 lane P: ground + platform colliders from the painted ground layer's alpha (GG 18 Nov: invisible hitboxes, cut-off platforms;
docs/goal32/DIAGNOSIS.md cause 2: "art and collision are made separately").

  python tools/r32/collide_from_art.py png <play.png> --floor=<y> [--ox=0 --oy=0] [--x0= --x1=] [--out=<json>] [--show=<png>]
      one painted layer (a story space's play.png, a Forest chunk's s<N>_play.png) placed at (ox, oy) in world px
  python tools/r32/collide_from_art.py snap <dump dir> <room> [--out=<json>]
      THE ONE TO USE ON AN EXISTING ROOM: every collider of a room dumped by contact_check.py (run) with the x extent its drawing gives
      it at its own height (a cut platform grows to its art, an end over nothing drawn shrinks to it); prints old -> new + centre/width
  python tools/r32/collide_from_art.py space <space_id> [--out=...] [--show=...]
      a story space: art/arenas/<id>/play.png at (0, 0), its FloorY / Edge / room_w read from rooms/story/spaces/<id>.tscn,
      written to art/arenas/<id>/collide.json (--png=play_r29.png: the layer the space really shows) (rooms/story/spaces/story_space.gd builds its floor from it when it exists)

The JSON (world px):
  "floor":     [[x0, x1, y], ...]  the walk line, run by run (each run flat within 2 px; a pit = no run there)
  "poly":      [[[x, y], ...], ...] one closed ground polygon per stretch of runs (steps <= 8 px become 1:2 ramps, so he walks over a
               root or a kerb; taller steps stay a ledge), down to the floor + 80; what story_space.gd builds
  "platforms": [[x0, x1, y], ...]  drawn islands above the floor with air over their top edge, >= 16 px wide: one-way (the space decides
               whether to build them: story_space.gd `art_platforms`; a Forest chunk: L's call)
How the walk line is found, per column: the first row in [floor - 6, floor + 12] that is opaque with 5 more opaque rows under it (the
ground's thickness); a column opaque at the window's top (a trunk, a crate, a post standing on the ground) inherits its neighbours'
surface; no ground at all = a pit (gaps < 6 px are grass gaps, bridged). Median of 5, then runs merge within 2 px; runs < 6 px join a
neighbour.
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[2]
UP = 6  ## the walk line is read at most this far above the floor line (a fence rail, a post, a crate behind it is not ground) (--up=)
DOWN = 12  ## a surface deeper than this under the floor line is a pit's water or a gorge's mist, not ground (--down=)
THICK = 6
GAP_MIN = 6
RUN_TOL = 2
RUN_MIN = 6
RAMP_MAX = 8
DEPTH = 80
PLAT_MIN_W = 16
DARK_K = 0.6  ## a painted pit: its band under the walk line is this much darker than the ground's median (--dark=0 turns it off)


def surface(mask: np.ndarray, floor: int, luma: np.ndarray | None = None) -> list[int | None]:
    """mask in world rows (row 0 = world y oy). Returns per column the walk-line row, None = pit. With luma: a pit painted as a dark
    hole (opaque, the yard's trenches) is a pit too: the 8 rows under the surface darker than DARK_K x the ground's median there."""
    h, w = mask.shape
    top = max(0, floor - UP)
    bot = min(h - THICK, floor + DOWN)
    raw: list[int | str | None] = []
    for x in range(w):
        col = mask[:, x]
        if col[top]:
            raw.append("occ")
            continue
        found = None
        for r in range(top, bot):
            if col[r] and col[r:r + THICK].all():
                found = r
                break
        raw.append(found)
    if luma is not None:
        band = {x: float(luma[r + 2:r + 10, x].mean()) for x, r in enumerate(raw) if isinstance(r, int)}
        if band:
            med = float(np.median(list(band.values())))
            for x, v in band.items():
                if v < med * DARK_K:
                    raw[x] = None
    # bridge short gaps (grass gaps): a None run < GAP_MIN between grounds becomes occluded
    i = 0
    while i < w:
        if raw[i] is None:
            j = i
            while j < w and raw[j] is None:
                j += 1
            if j - i < GAP_MIN and i > 0 and j < w:
                for k in range(i, j):
                    raw[k] = "occ"
            i = j
        else:
            i += 1
    # occluded columns inherit (linear between the nearest real surfaces on both sides)
    vals: list[int | None] = [v if isinstance(v, int) else None for v in raw]
    out: list[int | None] = list(vals)
    x = 0
    while x < w:
        if raw[x] == "occ":
            j = x
            while j < w and raw[j] == "occ":
                j += 1
            lv = vals[x - 1] if x > 0 else None
            rv = vals[j] if j < w else None
            if lv is None and rv is None:
                lv = rv = floor  # a ground band behind a wall (the town's street): no edge to read, the authored floor line stays
            for k in range(x, j):
                if lv is not None and rv is not None:
                    out[k] = int(round(lv + (rv - lv) * (k - x + 1) / (j - x + 1)))
                else:
                    out[k] = lv if lv is not None else rv
            x = j
        else:
            x += 1
    # median of 5 over grounded columns
    sm: list[int | None] = list(out)
    for x in range(w):
        if out[x] is None:
            continue
        win = [out[k] for k in range(max(0, x - 2), min(w, x + 3)) if out[k] is not None]
        sm[x] = int(np.median(win))
    return sm


def runs_of(sm: list[int | None], ox: int) -> list[list[int]]:
    runs: list[list[int]] = []
    for x, y in enumerate(sm):
        if y is None:
            continue
        if runs and runs[-1][1] == x + ox and abs(runs[-1][2] - y) <= RUN_TOL:
            runs[-1][1] = x + ox + 1
            runs[-1][4].append(y)
        else:
            runs.append([x + ox, x + ox + 1, y, None, [y]])
    for r in runs:
        r[2] = int(np.median(r[4]))
    # short runs join the neighbour they touch (the closer height)
    changed = True
    while changed:
        changed = False
        for i, r in enumerate(runs):
            if r[1] - r[0] >= RUN_MIN:
                continue
            nb = [k for k in (i - 1, i + 1) if 0 <= k < len(runs) and (runs[k][1] == r[0] or runs[k][0] == r[1])]
            if not nb:
                continue
            k = min(nb, key=lambda k: abs(runs[k][2] - r[2]))
            runs[k][0] = min(runs[k][0], r[0])
            runs[k][1] = max(runs[k][1], r[1])
            runs.pop(i)
            changed = True
            break
    # neighbours within RUN_TOL after the joins merge
    merged: list[list[int]] = []
    for r in runs:
        if merged and merged[-1][1] == r[0] and abs(merged[-1][2] - r[2]) <= RUN_TOL:
            a = merged[-1]
            wa, wb = a[1] - a[0], r[1] - r[0]
            a[2] = int(round((a[2] * wa + r[2] * wb) / (wa + wb)))
            a[1] = r[1]
        else:
            merged.append([r[0], r[1], r[2]])
    return merged


def polys(runs: list[list[int]]) -> list[list[list[int]]]:
    """One closed polygon per stretch of touching runs: steps <= RAMP_MAX px become 1:2 ramps over the join."""
    out: list[list[list[int]]] = []
    i = 0
    while i < len(runs):
        j = i
        while j + 1 < len(runs) and runs[j + 1][0] == runs[j][1]:
            j += 1
        seg = runs[i:j + 1]
        top: list[list[int]] = [[seg[0][0], seg[0][2]]]
        for a, b in zip(seg, seg[1:]):
            dy = b[2] - a[2]
            jx = a[1]
            if abs(dy) <= RAMP_MAX:
                half = abs(dy)  # a 1:2 ramp: |dy| px before the join, |dy| after
                top.append([max(a[0], jx - half), a[2]])
                top.append([min(b[1], jx + half), b[2]])
            else:
                top.append([jx, a[2]])
                top.append([jx, b[2]])
        top.append([seg[-1][1], seg[-1][2]])
        bottom = max(r[2] for r in seg) + DEPTH
        poly = top + [[seg[-1][1], bottom], [seg[0][0], bottom]]
        clean: list[list[int]] = []
        for p in poly:
            if not clean or clean[-1] != p:
                clean.append(p)
        out.append(clean)
        i = j + 1
    return out


def platforms(mask: np.ndarray, floor: int, ox: int, oy: int) -> list[list[int]]:
    """Drawn islands above the floor band: a top edge (opaque, air 4 px over it) >= PLAT_MIN_W wide, not touching the ground band."""
    h, w = mask.shape
    up = mask[:max(0, floor - UP - 2)]
    lab, n = ndimage.label(up, structure=np.ones((3, 3), dtype=int))
    out: list[list[int]] = []
    for i, sl in enumerate(ndimage.find_objects(lab), start=1):
        if sl is None:
            continue
        m = lab[sl] == i
        if sl[0].stop >= up.shape[0] - 1:
            continue  # it reaches down into the ground band: a trunk, a wall, not a platform
        rows = np.nonzero(m.any(axis=1))[0]
        # the widest top edge in its upper 6 rows
        best = None
        for r in rows[:6]:
            line = m[r]
            above = m[r - 4] if r >= 4 else np.zeros_like(line)
            edge = line & ~above
            xs = np.nonzero(edge)[0]
            if xs.size == 0:
                continue
            # the longest contiguous run (gaps <= 2 bridged)
            s = xs[0]
            prev = xs[0]
            for x in list(xs[1:]) + [10 ** 9]:
                if x - prev > 3:
                    if best is None or (prev - s) > (best[1] - best[0]):
                        best = (int(s), int(prev) + 1, int(r))
                    s = x
                prev = x
        if best and best[1] - best[0] >= PLAT_MIN_W:
            out.append([best[0] + sl[1].start + ox, best[1] + sl[1].start + ox, best[2] + sl[0].start + oy])
    return out


def from_mask(mask: np.ndarray, floor_world: int, ox: int, oy: int, x0: int | None, x1: int | None, luma: np.ndarray | None = None) -> dict:
    floor = floor_world - oy
    sm = surface(mask, floor, luma)
    if x0 is not None or x1 is not None:
        for x in range(len(sm)):
            wx = x + ox
            if (x0 is not None and wx < x0) or (x1 is not None and wx >= x1):
                sm[x] = None
    for i in range(len(sm)):
        if sm[i] is not None:
            sm[i] = int(sm[i]) + oy
    rr = runs_of(sm, ox)
    return {"floor": rr, "poly": polys(rr), "platforms": platforms(mask, floor, ox, oy)}


def show(png: Path, res: dict, out: Path, ox: int, oy: int) -> None:
    im = Image.open(png).convert("RGBA")
    bg = Image.new("RGBA", im.size, (40, 0, 40, 255))
    bg.alpha_composite(im)
    dr = ImageDraw.Draw(bg)
    for p in res["poly"]:
        dr.line([(x - ox, y - oy) for x, y in p] + [(p[0][0] - ox, p[0][1] - oy)], fill=(255, 40, 40, 255))
    for a, b, y in res["platforms"]:
        dr.line([(a - ox, y - oy), (b - ox, y - oy)], fill=(0, 255, 255, 255))
    bg.convert("RGB").save(out)


def snap(dump: Path, room: str) -> list[dict]:
    """Every judged collider of a dumped room, with the x extent its drawing gives it at its own height: a platform or floor stretch
    whose art runs on past it grows to the art (a cut), one whose ends hang over nothing drawn shrinks to the art (an invisible end).
    The y stays (the walk line checks say whether it is off). Returns [{name, y, one_way, old: [x0, x1], new: [x0, x1]}] (changed only)."""
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    import contact_check as cc  # noqa: PLC0415
    C = cc.compose(dump / room)
    cv = C["cv"]
    out = []
    for c, (x0, y0, x1, y1) in C["judged"]:
        a, b = max(x0, C["rx0"]), min(x1, C["rx1"])
        if b - a < 2:
            continue
        drawn = [cv.col(x, y0 - 3, y0 + 4).any() for x in range(a, b)]
        if not any(drawn):
            out.append({"name": c["name"], "y": y0, "one_way": bool(c.get("one_way")), "old": [x0, x1], "new": None})
            continue  # nothing drawn over it at all: an invisible platform (draw it, or remove the collider)
        n0 = next((i for i, f in enumerate(drawn) if f), len(drawn))
        n1 = next((i for i, f in enumerate(reversed(drawn)) if f), len(drawn))
        na, nb = (a + n0 if n0 > cc.INVIS_RUN else x0), (b - n1 if n1 > cc.INVIS_RUN else x1)
        left, right = cc.drawn_reach(cv, x0, x1, y0, C["rx0"], C["rx1"])
        cont_l = any(c2 is not c and abs(r2[1] - y0) <= 3 and r2[0] <= x0 - 1 <= r2[2] for c2, r2 in C["judged"])
        cont_r = any(c2 is not c and abs(r2[1] - y0) <= 3 and r2[0] <= x1 + 1 <= r2[2] for c2, r2 in C["judged"])
        if left > cc.CUT and not cont_l:
            na = x0 - left
        if right > cc.CUT and not cont_r:
            nb = x1 + right
        if (na, nb) != (x0, x1):
            out.append({"name": c["name"], "y": y0, "one_way": bool(c.get("one_way")), "old": [x0, x1], "new": [na, nb]})
    return out


def tscn_marker(text: str, name: str) -> tuple[float, float] | None:
    m = re.search(r'\[node name="%s" type="Marker2D"[^\]]*\]\s*position = Vector2\(([-\d.]+), ([-\d.]+)\)' % re.escape(name), text)
    return (float(m.group(1)), float(m.group(2))) if m else None


def main(argv: list[str]) -> int:
    opt = {a.split("=", 1)[0][2:]: a.split("=", 1)[1] for a in argv if a.startswith("--") and "=" in a}
    args = [a for a in argv if not a.startswith("--")]
    if len(args) >= 3 and args[0] == "snap":
        res = snap(Path(args[1]), args[2])
        for r in res:
            if r["new"] is None:
                print(f'  {r["name"][-60:]}: y {r["y"]}{" one-way" if r["one_way"] else ""} x {r["old"][0]}..{r["old"][1]} -> NOTHING DRAWN (remove it or draw it)')
                continue
            print(f'  {r["name"][-60:]}: y {r["y"]}{" one-way" if r["one_way"] else ""} x {r["old"][0]}..{r["old"][1]} -> {r["new"][0]}..{r["new"][1]}'
                  f' (centre {(r["new"][0] + r["new"][1]) / 2:g}, width {r["new"][1] - r["new"][0]})')
        print(f"R32 SNAP {args[2]}: {len(res)} colliders to move to their art")
        if "out" in opt:
            Path(opt["out"]).write_text(json.dumps(res, indent=1), encoding="utf-8")
        return 0
    if len(args) < 2 or args[0] not in ("png", "space"):
        print(__doc__)
        return 2
    global DOWN, DARK_K
    DOWN = int(opt.get("down", DOWN))
    global UP
    UP = int(opt.get("up", UP))
    DARK_K = float(opt.get("dark", DARK_K)) or DARK_K
    x0 = int(opt["x0"]) if "x0" in opt else None
    x1 = int(opt["x1"]) if "x1" in opt else None
    if args[0] == "png":
        png = Path(args[1])
        ox, oy, floor = int(opt.get("ox", 0)), int(opt.get("oy", 0)), int(opt["floor"])
        out = Path(opt["out"]) if "out" in opt else None
    else:
        sid = args[1]
        png = ROOT / "art" / "arenas" / sid / opt.get("png", "play.png")
        text = (ROOT / "rooms" / "story" / "spaces" / f"{sid}.tscn").read_text(encoding="utf-8")
        fy = tscn_marker(text, "FloorY")
        m = re.search(r"^floor_y = (\d+)", text, re.M)
        floor = int(m.group(1)) if m else (int(fy[1]) if fy else 320)
        edge = tscn_marker(text, "Edge")
        mw = re.search(r"^room_w = (\d+)", text, re.M)
        rw = int(mw.group(1)) if mw else 640
        x0 = 0 if x0 is None else x0
        x1 = int(edge[0]) if edge and x1 is None else (rw if x1 is None else x1)
        ox = oy = 0
        out = Path(opt["out"]) if "out" in opt else ROOT / "art" / "arenas" / sid / "collide.json"
    rgba = np.asarray(Image.open(png).convert("RGBA")).astype(np.float32)
    mask = rgba[..., 3] > 127
    luma = rgba[..., 0] * 0.299 + rgba[..., 1] * 0.587 + rgba[..., 2] * 0.114
    res = from_mask(mask, floor, ox, oy, x0, x1, luma if float(opt.get("dark", DARK_K)) > 0 else None)
    res["source"] = str(png.relative_to(ROOT)).replace("\\", "/") if png.is_relative_to(ROOT) else str(png)
    res["floor_y"] = floor
    gaps = [[a[1], b[0]] for a, b in zip(res["floor"], res["floor"][1:]) if b[0] > a[1]]
    ys = sorted({r[2] for r in res["floor"]})
    print(f"R32 COLLIDE {png.name}: {len(res['floor'])} runs (walk line y {ys[0] if ys else '-'}..{ys[-1] if ys else '-'}), "
          f"{len(gaps)} pits {gaps}, {len(res['platforms'])} platforms")
    if out:
        out.write_text(json.dumps(res, indent=1), encoding="utf-8")
        print(f"  -> {out}")
    if "show" in opt:
        show(png, res, Path(opt["show"]), ox, oy)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
