#!/usr/bin/env python3
"""Run 56 lane A: turn kept in-context candidates (proofs/r56/a/batches/<NN>/cand_<i>.png, cut out by the inpaint's background removal) into the
Mill Yard's drawings (assets/props/yard_r56/), palette-snapped to the Mill Yard's ramps (lane B's MILLYARD_STYLE.md: the gate ramp, the yard rims,
the ink outline; every pixel alpha 0 or 255).

  python tools/r56a/cut56.py piece <cand.png> <stem> [--box=x0,y0,x1,y1]     one ground piece: the opaque pixels inside box (default all), cropped
  python tools/r56a/cut56.py rig <cand.png> <frame_stem> <bag_stem>          a swing rig: the frame (beam + legs) and its bag split at the rope;
        the rope between them is dropped (the game draws it); the bag is saved upright + baked tilts <bag>_t-3.._t3 (RotSprite, 10 degrees a step)
        on one padded canvas whose CENTRE is the rope's knot; writes <frame_stem>.json {"pivot": [x, y], "rope": L, "feet": y} (the pivot = the
        rope's top under the beam, in the frame's own pixels; feet = the lowest opaque row)
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "boss_art"))
from rotsprite import rotsprite  # noqa: E402

OUT = ROOT / "assets" / "props" / "yard_r56"
# the Mill Yard's play-piece colours (B's MILLYARD_STYLE.md section 3: timber / stone / rope-sacking-straw = the gate ramp, the rims, the ink)
PAL = ["#0b0912", "#1a1526", "#13121c", "#1d1b29", "#292636", "#383345", "#4b4357", "#5f5465", "#75646f", "#8d7578", "#a58983", "#bd9d8a",
       "#774a78", "#94587a", "#b0687a", "#c97f6e", "#31244f", "#443060", "#5b3d6e",
       "#12242f", "#193340", "#21434d", "#2c545b",
       "#9a8cb8", "#b3a2c4", "#cdb2c0"]  # father's chalk ring: chalky lilac-greys (never white #f8f2e0, never gold)
RGB = [tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) for h in PAL]


def snap(im: Image.Image) -> Image.Image:
    im = im.convert("RGBA")
    px = im.load()
    cache: dict[tuple[int, int, int], tuple[int, int, int]] = {}
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a < 128:
                px[x, y] = (0, 0, 0, 0)
                continue
            k = (r, g, b)
            if k not in cache:
                # a weighted distance (green counts most, as the eye does)
                cache[k] = min(RGB, key=lambda c: 2 * (c[0] - r) ** 2 + 4 * (c[1] - g) ** 2 + 3 * (c[2] - b) ** 2)
            px[x, y] = cache[k] + (255,)
    return im


RAMP = ["#13121c", "#1d1b29", "#292636", "#383345", "#4b4357", "#5f5465", "#75646f", "#8d7578", "#a58983", "#bd9d8a"]
RIMS = ["#31244f", "#443060", "#5b3d6e", "#774a78", "#94587a", "#b0687a", "#c97f6e"]
INK = {(0x0b, 0x09, 0x12), (0x1a, 0x15, 0x26), (0x13, 0x12, 0x1c)}


def _rgb(h: str) -> tuple[int, int, int]:
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))  # type: ignore[return-value]


def walkpast(im: Image.Image) -> Image.Image:
    """The lead, 17:20: what he walks past (a rig's legs, the post, the gantry) is one ramp step darker than the solid pieces and has no hard
    outline: every ramp / rim colour steps one darker, and the ink on the silhouette's edge is dropped (the material's own edge shows)."""
    im = im.copy()
    px = im.load()
    step = {}
    for ramp in (RAMP, RIMS):
        for i, h in enumerate(ramp):
            step[_rgb(h)] = _rgb(ramp[max(0, i - 1)])
    w, h = im.size
    edge = []
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            if (r, g, b) in INK and any(not (0 <= x + dx < w and 0 <= y + dy < h) or px[x + dx, y + dy][3] == 0
                                       for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                edge.append((x, y))
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a and (r, g, b) in step:
                px[x, y] = step[(r, g, b)] + (255,)
    for x, y in edge:
        px[x, y] = (0, 0, 0, 0)
    return im


def key_out(im: Image.Image, ctx: Image.Image, tol: int = 40) -> Image.Image:
    """Drop the pixels of `im` within `tol` (sum of channel differences) of the context picture's pixel at the same place: what the inpaint
    redrew as background. Then keep only components of 12+ pixels (no specks)."""
    im = im.copy()
    a, c = im.load(), ctx.convert("RGBA").load()
    for y in range(im.height):
        for x in range(im.width):
            if a[x, y][3] and sum(abs(a[x, y][k] - c[x, y][k]) for k in range(3)) <= tol:
                a[x, y] = (0, 0, 0, 0)
    return im


def crop_opaque(im: Image.Image) -> tuple[Image.Image, tuple[int, int]]:
    bb = im.getbbox()
    return im.crop(bb), (bb[0], bb[1])


def piece(cand: Path, stem: str, box: tuple[int, int, int, int] | None) -> None:
    im = Image.open(cand).convert("RGBA")
    if box:
        im = im.crop(box)
    im, _o = crop_opaque(snap(im))
    if WALKPAST:
        im, _o = crop_opaque(walkpast(im))
    OUT.mkdir(parents=True, exist_ok=True)
    im.save(OUT / f"{stem}.png")
    print(f"{stem}: {im.size}")


def comps(mask: list[list[bool]]) -> list[set[tuple[int, int]]]:
    h, w = len(mask), len(mask[0])
    seen = [[False] * w for _ in range(h)]
    out = []
    for y in range(h):
        for x in range(w):
            if mask[y][x] and not seen[y][x]:
                st, c = [(x, y)], set()
                seen[y][x] = True
                while st:
                    cx, cy = st.pop()
                    c.add((cx, cy))
                    for nx, ny in ((cx + 1, cy), (cx - 1, cy), (cx, cy + 1), (cx, cy - 1)):
                        if 0 <= nx < w and 0 <= ny < h and mask[ny][nx] and not seen[ny][nx]:
                            seen[ny][nx] = True
                            st.append((nx, ny))
                out.append(c)
    return out


def rig(cand: Path, frame_stem: str, bag_stem: str) -> None:
    im, _o = crop_opaque(snap(Image.open(cand)))
    w, h = im.size
    px = im.load()
    op = [[px[x, y][3] > 0 for x in range(w)] for y in range(h)]
    # the beam: the rows from the top whose opaque run is wide
    beam_bottom = 0
    for y in range(h // 2):
        if sum(op[y]) >= w * 0.6:
            beam_bottom = y
        elif beam_bottom:
            break
    below = [[op[y][x] and y > beam_bottom for x in range(w)] for y in range(h)]
    cs = comps(below)
    def bbw(c: set[tuple[int, int]]) -> tuple[int, int]:
        xs, ys0 = [x for x, _y in c], [y for _x, y in c]
        return max(xs) - min(xs) + 1, max(ys0) - min(ys0) + 1
    # the hanging thing: a component that starts right under the beam, narrower than half the rig and taller than 20 px (legs are wide or touch the ground)
    mid = [c for c in cs if any(y == beam_bottom + 1 for _x, y in c) and bbw(c)[0] < w * 0.5 and bbw(c)[1] > 20 and max(y for _x, y in c) < h - 6]
    assert mid, "no rope under the beam"
    hang = max(mid, key=len)
    rows: dict[int, list[int]] = {}
    for x, y in hang:
        rows.setdefault(y, []).append(x)
    ys = sorted(rows)
    # the rope = the longest run of rows at most 5 px wide; the bag starts under it (a knot just under the beam is wide too)
    best, run, start = (ys[0], ys[0]), 0, ys[0]
    for y in ys:
        if max(rows[y]) - min(rows[y]) + 1 <= 5:
            if run == 0:
                start = y
            run += 1
            if run > best[1] - best[0]:
                best = (start, y + 1)
        else:
            run = 0
    bag_top = best[1]
    knot_top = max(ys[0], bag_top - 3)
    rope_x = round(sum(rows[ys[0]]) / len(rows[ys[0]]))
    frame = im.copy()
    fp = frame.load()
    for x, y in hang:
        fp[x, y] = (0, 0, 0, 0)
    bag = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    bp = bag.load()
    for x, y in hang:
        if y >= knot_top:
            bp[x, y] = px[x, y]
    bag, (bx, by) = crop_opaque(bag)
    # the bag on a padded square canvas whose centre is the knot (rope_x, knot_top): every tilt shares that anchor
    side = 2 * max(bag.width, bag.height) + 8
    can = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    can.paste(bag, (side // 2 - (rope_x - bx), side // 2 - (knot_top - by)), bag)
    OUT.mkdir(parents=True, exist_ok=True)
    fr, (fx, fy) = crop_opaque(walkpast(frame) if WALKPAST else frame)
    fr.save(OUT / f"{frame_stem}.png")
    feet = fr.height - 1
    meta = {"pivot": [rope_x - fx, beam_bottom + 1 - fy], "rope": knot_top - (beam_bottom + 1), "feet": feet,
            "bag_canvas": side, "about": "the pivot = the rope's top under the beam in the frame's pixels; rope = px from the pivot to the bag's knot"}
    (OUT / f"{frame_stem}.json").write_text(json.dumps(meta), encoding="utf-8", newline="\n")
    can.save(OUT / f"{bag_stem}.png")
    for k in range(-3, 4):
        if k == 0:
            continue
        # + k = swung to his right: the bag's bottom goes right, so the drawing turns counter-clockwise on screen
        t = rotsprite(can, -10.0 * k)
        t.save(OUT / f"{bag_stem}_t{k}.png")
    print(f"{frame_stem}: {fr.size} pivot {meta['pivot']} rope {meta['rope']} feet {feet}; {bag_stem}: {bag.size} on {side}x{side}")


WALKPAST = "--walkpast" in sys.argv


def main() -> int:
    a = [v for v in sys.argv[1:] if v != "--walkpast"]
    opt = {k[2:].split("=")[0]: k.split("=", 1)[1] for k in a if k.startswith("--")}
    pos = [v for v in a[1:] if not v.startswith("--")]
    if a[0] == "piece":
        box = tuple(int(v) for v in opt["box"].split(",")) if opt.get("box") else None
        piece(Path(pos[0]), pos[1], box)  # type: ignore[arg-type]
        return 0
    if a[0] == "rig":
        rig(Path(pos[0]), pos[1], pos[2])
        return 0
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main())
