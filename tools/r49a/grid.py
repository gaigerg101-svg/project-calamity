"""Run 49 lane A: the den's painted back wall as a 2-D GRID of PixelLab panels (tools/r46r/stack.py joined a column of panels vertically only; create_image_pro caps at ~0.25 MP).

  python tools/r49a/grid.py build [--check] [--grade=0.42]
      Reads art/wip/r49a/panels/mid_r<row>c<col>.png (688 x 384; row 0 = the vault, 2 = the arcade; col 0 = west) and joins them into art/arenas/snow/boss49/mid.png (1920 x 1080):
        1. each panel levelled to the reference panel's mean light (r1c1: the one the lead approves first): one multiply;
        2. each ROW joined left to right, each COLUMN's rows joined top to bottom, in the 72 / 36 px overlaps by a 4x4 ordered dither (every pixel is one panel's or the other's: no
           blend, no alpha), the nearer panel winning more rows toward its own side;
        3. fix_<r>_<c>_<x>_<y>.png (the repainted joins, tools/r49a/seam_fix notes in ITER_A) pasted over;
        4. the holes: flat-colour regions listed in grid.json "holes" (a seed pixel on a panel + its flat colours) are cut to alpha 0 so the far band shows through;
        5. the grade (stack.py's: x0.42, blue x1.06, a highlight knee over luma 58) so danger stays the brightest thing on screen.
      Missing panels stay transparent (the stand-in shows through). --check prints the seam numbers: the colour step across each join against the median step inside panels.
Layout numbers live in GRID below (and tools/r49a/den_layout.py for the room): 3 x 3 panels of 688 x 384 at cols x 0 / 616 / 1232, rows y 0 / 348 / 696.
"""
from __future__ import annotations

import json
import statistics
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
PANELS = ROOT / "art" / "wip" / "r49a" / "panels"
ART = ROOT / "art" / "arenas" / "snow" / "boss49"
PW, PH = 688, 336  # create_image_pro returns 688 x 336 of picture inside its 688 x 384 canvas (white bars 24 rows top and bottom): cropped on load
COLS = [0, 616, 1232]
ROWS = [24, 360, 696]  # 3 x 336 = 1008 rows, contiguous from y 24 (the ceiling kit covers y < 24, the floor slabs y > 1000) to y 1032; the rest is mirrored (top 24 only shows in the roof's exit gap, bottom 48 only in the pit)
W, H = 1920, 1080
BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
REF = (1, 1)  # the panel every other is levelled to
GRADE = 0.42
KNEE = 58.0
CFG = ROOT / "tools" / "r49a" / "grid.json"


def luma(c: tuple) -> float:
    return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]


def mean_luma(im: Image.Image) -> float:
    px = [p for p in im.getdata() if p[3]]
    return sum(luma(p) for p in px) / max(len(px), 1)


def level(im: Image.Image, ref: float | None) -> Image.Image:
    if ref is None:
        return im
    k = max(0.7, min(1.3, ref / max(mean_luma(im), 1.0)))
    out = im.copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            c = px[x, y]
            if c[3]:
                px[x, y] = (min(255, round(c[0] * k)), min(255, round(c[1] * k)), min(255, round(c[2] * k)), 255)
    return out


BAND = (212, 280)  # picture rows where PixelLab drew its flat dark "calm band" slot (copied from the style panel's baked band): in every panel of rows 0 and 1
SRC = (294, 336)  # the plain brick course along the panel's bottom edge: 42 rows = 3 courses, the texture the slot is filled with
BAND_DARK = 0.62  # ... darkened so the slot stays a recess, not a lit wall


def unband(im: Image.Image) -> int:
    """The lead (13:35): "a flat black band across the whole hall". Every flat dark pixel in the slot rows (a 7 x 7 window within +-6 per channel, luma < 42, dilated one pixel for the
    dithered edge) is replaced by the same column of the panel's own brick course (rows SRC, repeated every 42 rows), darkened: a shadowed wall with mortar, never a flat rectangle."""
    px = im.load()
    w = im.width
    flat = set()
    for y in range(BAND[0], BAND[1]):
        for x in range(w):
            c = px[x, y]
            if luma(c) >= 42:
                continue
            ok = True
            for yy in range(max(0, y - 3), min(im.height, y + 4)):
                for xx in range(max(0, x - 3), min(w, x + 4)):
                    d = px[xx, yy]
                    if abs(d[0] - c[0]) > 6 or abs(d[1] - c[1]) > 6 or abs(d[2] - c[2]) > 6:
                        ok = False
                        break
                if not ok:
                    break
            if ok:
                flat.add((x, y))
    grown = set(flat)
    for (x, y) in flat:
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            if BAND[0] <= y + dy < BAND[1] and 0 <= x + dx < w and luma(px[x + dx, y + dy]) < 70:
                grown.add((x + dx, y + dy))
    span = SRC[1] - SRC[0]
    for (x, y) in grown:
        sy = SRC[0] + ((y - BAND[0]) % span)
        c = px[x, sy]
        px[x, y] = (round(c[0] * BAND_DARK), round(c[1] * BAND_DARK), round(c[2] * BAND_DARK), 255)
    return len(grown)


def fill_dark(im: Image.Image, box: list, below_luma: float = 36.0, src_dx: int = 0) -> int:
    """Leftovers of the flat slot that unband() could not see (a dithered flat patch next to a pier fails the 7 x 7 flatness test): inside `box` (panel pixels) every pixel darker than
    `below_luma` is filled with the shadowed brick course exactly as unband() does. Lit stone (the pier beside it) is left alone."""
    px = im.load()
    x0, y0, x1, y1 = box
    span = SRC[1] - SRC[0]
    n = 0
    for y in range(y0, y1):
        for x in range(x0, x1):
            if luma(px[x, y]) < below_luma:
                sy = SRC[0] + ((y - BAND[0]) % span)
                c = px[x + src_dx, sy]  # a brick course from another column when the same column's course is dark too
                px[x, y] = (round(c[0] * BAND_DARK), round(c[1] * BAND_DARK), round(c[2] * BAND_DARK), 255)
                n += 1
    return n


def hole_mask(im: Image.Image, h: dict) -> set:
    """The flat-colour region (exact colours of the panel as painted) connected to the seed, plus lone pixels (stars) it surrounds on 3 sides."""
    px = im.load()
    sx, sy = h["seed"]
    cols = {tuple(c) for c in h["colours"]}
    if tuple(px[sx, sy][:3]) not in cols:
        print(f"  hole seed {sx},{sy}: colour {px[sx, sy][:3]} not in {cols}: skipped")
        return set()
    seen, stack = set(), [(sx, sy)]
    while stack:
        x, y = stack.pop()
        if (x, y) in seen or x < 0 or y < 0 or x >= im.width or y >= im.height:
            continue
        if tuple(px[x, y][:3]) not in cols:
            continue
        seen.add((x, y))
        stack += [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]
    stars = set()
    for (x, y) in list(seen):
        for (nx, ny) in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if (nx, ny) in seen or nx < 1 or ny < 1 or nx >= im.width - 1 or ny >= im.height - 1:
                continue
            around = [(nx + 1, ny), (nx - 1, ny), (nx, ny + 1), (nx, ny - 1)]
            if sum(1 for a in around if a in seen) >= 3:
                stars.add((nx, ny))
    return seen | stars


def load_panels() -> dict[tuple[int, int], Image.Image]:
    got: dict[tuple[int, int], Image.Image] = {}
    ref = None
    p = PANELS / f"mid_r{REF[0]}c{REF[1]}.png"
    if p.exists():
        im = Image.open(p).convert("RGBA")
        ref = mean_luma(im)
    for r in range(3):
        for c in range(3):
            f = PANELS / f"mid_r{r}c{c}.png"
            if f.exists():
                im = Image.open(f).convert("RGBA")
                if im.size == (PW, 384):
                    im = im.crop((0, 24, PW, 24 + PH))
                if r in (0, 1) and "--no-unband" not in sys.argv:
                    print(f"  unband r{r}c{c}: {unband(im)} px")
                    cfgf = json.loads(CFG.read_text(encoding="utf-8")) if CFG.exists() else {}
                    for fz in cfgf.get("fills", []):
                        if tuple(fz["panel"]) == (r, c):
                            print(f"  fill_dark r{r}c{c} {fz['box']}: {fill_dark(im, fz['box'], src_dx=int(fz.get('src_dx', 0)))} px")
                if im.size != (PW, PH):
                    print(f"  {f.name}: size {im.size} != {(PW, PH)}: skipped")
                    continue
                lv = level(im, ref)
                cfg = json.loads(CFG.read_text(encoding="utf-8")) if CFG.exists() else {}
                for h in cfg.get("holes", []):
                    if tuple(h["panel"]) == (r, c):
                        m = hole_mask(im, h)
                        lp = lv.load()
                        for (x, y) in m:
                            lp[x, y] = (0, 0, 0, 0)
                        print(f"  hole in r{r}c{c}: {len(m)} px opened (the deep band shows through)")
                got[(r, c)] = lv
    return got


def dither_join(out: Image.Image, a: Image.Image, ax: int, ay: int, b: Image.Image, bx: int, by: int, horizontal: bool) -> list[int]:
    """Paint panel a then b onto out; in their overlap every pixel is a's or b's by a Bayer threshold (a wins toward its own side)."""
    out.alpha_composite(a, (ax, ay))
    po, pa, pb = out.load(), a.load(), b.load()
    ox0, oy0 = max(ax, bx), max(ay, by)
    ox1, oy1 = min(ax + a.width, bx + b.width), min(ay + a.height, by + b.height)
    # b first where a has no pixel, then the dither inside the overlap
    for y in range(by, by + b.height):
        for x in range(bx, bx + b.width):
            if x < 0 or y < 0 or x >= out.width or y >= out.height:
                continue
            inside = ox0 <= x < ox1 and oy0 <= y < oy1
            pbv = pb[x - bx, y - by]
            if not inside:
                if pbv[3]:
                    po[x, y] = pbv
                continue
            pav = pa[x - ax, y - ay]
            if not pbv[3]:
                continue
            if not pav[3]:
                po[x, y] = pbv
                continue
            span = (ox1 - ox0) if horizontal else (oy1 - oy0)
            pos = (x - ox0) if horizontal else (y - oy0)
            frac = (pos + 0.5) / span  # 0 at a's side of the overlap, 1 at b's
            b_wins = BAYER[(x & 3) + (y & 3) * 4] / 16.0 < frac
            po[x, y] = pbv if b_wins else pav
    return [ox0 if horizontal else oy0]


def quilt_join(out: Image.Image, a: Image.Image, ax: int, b: Image.Image, bx: int) -> None:
    """Two panels side by side in a row with an overlap of `ax + a.width - bx` columns: the MINIMUM-ERROR BOUNDARY CUT (image quilting) instead of a dither. A dynamic-programming path runs top to
    bottom through the overlap where the two pictures differ least (one column of slack a row); a's pixels lie left of it, b's right of it. Every pixel is one panel's (no blend, no noise): the
    Bayer dither made a ghosted double pier where two pier stones overlapped (x 1232-1304, the vault)."""
    out.alpha_composite(a, (ax, 0))
    ox0, ox1 = bx, ax + a.width  # overlap columns [ox0, ox1)
    n = ox1 - ox0
    h = a.height
    pa, pb = a.load(), b.load()
    cost = [[0.0] * n for _ in range(h)]
    for y in range(h):
        for k in range(n):
            ca, cb = pa[ox0 + k - ax, y], pb[k, y]
            if ca[3] and cb[3]:
                cost[y][k] = abs(ca[0] - cb[0]) + abs(ca[1] - cb[1]) + abs(ca[2] - cb[2])
    acc = [row[:] for row in cost]
    back = [[0] * n for _ in range(h)]
    for y in range(1, h):
        for k in range(n):
            best, bk = 1e18, k
            for dk in (-1, 0, 1):
                kk = k + dk
                if 0 <= kk < n and acc[y - 1][kk] < best:
                    best, bk = acc[y - 1][kk], kk
            acc[y][k] = cost[y][k] + best
            back[y][k] = bk
    k = min(range(n), key=lambda i: acc[h - 1][i])
    cut = [0] * h  # the first column (within the overlap) that belongs to b, per row
    for y in range(h - 1, -1, -1):
        cut[y] = k
        k = back[y][k]
    po = out.load()
    for y in range(h):
        for x in range(ox0 + cut[y], bx + b.width):
            if 0 <= x < out.width and 0 <= y < out.height:
                v = pb[x - bx, y]
                if v[3]:
                    po[x, y] = v
                elif not po[x, y][3]:
                    po[x, y] = v


def key_holes(im: Image.Image, cfg: dict) -> int:
    px = im.load()
    n = 0
    for h in cfg.get("holes", []):
        sx, sy = h["seed"]
        cols = {tuple(c) for c in h["colours"]}
        if tuple(px[sx, sy][:3]) not in cols:
            print(f"  hole seed {sx},{sy}: colour {px[sx, sy][:3]} not in {cols}: skipped")
            continue
        seen, stack = set(), [(sx, sy)]
        while stack:
            x, y = stack.pop()
            if (x, y) in seen or x < 0 or y < 0 or x >= im.width or y >= im.height:
                continue
            if tuple(px[x, y][:3]) not in cols:
                continue
            seen.add((x, y))
            stack += [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]
        stars = set()
        for (x, y) in list(seen):
            for (nx, ny) in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if (nx, ny) in seen or nx < 1 or ny < 1 or nx >= im.width - 1 or ny >= im.height - 1:
                    continue
                around = [(nx + 1, ny), (nx - 1, ny), (nx, ny + 1), (nx, ny - 1)]
                if sum(1 for a in around if a in seen) >= 3:
                    stars.add((nx, ny))
        for (x, y) in seen | stars:
            px[x, y] = (0, 0, 0, 0)
        n += len(seen | stars)
    return n


def grade(im: Image.Image, g: float) -> None:
    po = im.load()
    memo: dict = {}
    for y in range(im.height):
        for x in range(im.width):
            c = po[x, y]
            if not c[3]:
                continue
            v = memo.get(c)
            if v is None:
                r0, g0, b0 = c[0] * g, c[1] * g, min(c[2] * g * 1.06, 255.0)
                lum = luma((r0, g0, b0))
                if lum > KNEE:
                    k = (KNEE + (lum - KNEE) * 0.45) / lum
                    r0, g0, b0 = r0 * k, g0 * k, b0 * k
                v = (round(r0), round(g0), round(b0), 255)
                memo[c] = v
            po[x, y] = v


CORNICE = {"from_y": 340, "rows": 40, "to_y": 676}  # join 1's painted (inpainted) cornice band, laid again over join 2: the second storey's string course (the model's own pixels, not code)


def cornice_copy(im: Image.Image) -> int:
    """The arcade join (y 696) was a hard cut. The cornice the model painted across join 1 (y 340-380) is copied, at the same x so every pier still lines up, over join 2; its first and last 4 rows are
    dithered into what was there (a 4x4 ordered mix, no alpha) so the band's own edges do not become two new hard lines."""
    px = im.load()
    n = 0
    rows = CORNICE["rows"]
    for k in range(rows):
        e = min(k, rows - 1 - k)
        wgt = min(1.0, (e + 1) / 5.0)
        for x in range(im.width):
            c = px[x, CORNICE["from_y"] + k]
            if not c[3]:
                continue
            y = CORNICE["to_y"] + k
            if wgt >= 1.0 or BAYER[(x & 3) + (y & 3) * 4] / 16.0 < wgt:
                px[x, y] = c
                n += 1
    return n


def glow(im: Image.Image) -> int:
    """The braziers' light PAINTED into the wall (the lead, 13:05: "light from the braziers"): warm amber in 5 ordered-dither bands within R px of each bowl's flame, on the braziers
    that stay (the two middle ones fall with the floor: no painted light for a bowl that is gone). Additive + a lift, never alpha: the picture stays opaque 0/255."""
    d = json.loads((ROOT / "rooms" / "snow" / "boss49" / "arena49.json").read_text(encoding="utf-8"))
    px = im.load()
    n = 0
    R = 150.0
    for b in d.get("braziers", []):
        if b.get("breaks"):
            continue
        cx, cy = float(b["at"][0]), float(b["at"][1]) - 34.0
        for y in range(max(0, int(cy - R)), min(im.height, int(cy + R) + 1)):
            for x in range(max(0, int(cx - R)), min(im.width, int(cx + R) + 1)):
                c = px[x, y]
                if not c[3]:
                    continue
                dd = ((x - cx) ** 2 + (y - cy) ** 2) ** 0.5 / R
                if dd >= 1.0:
                    continue
                i = (1.0 - dd) ** 1.6
                q = i * 5.0
                lv = int(q) + (1 if (q - int(q)) > BAYER[(x & 3) + (y & 3) * 4] / 16.0 else 0)  # the 5 bands, their edges dithered
                if lv <= 0:
                    continue
                k = min(lv, 5) / 5.0
                px[x, y] = (min(255, round(c[0] * (1 + 0.8 * k) + 34 * k)), min(255, round(c[1] * (1 + 0.5 * k) + 14 * k)), min(255, round(c[2] * (1 + 0.04 * k))), 255)
                n += 1
    return n


def pit_dark(im: Image.Image) -> int:
    """Below the floor line (y 1000) the picture only shows in phase 3, when the middle floor has fallen: the pit. It must read as DEPTH, not as the arcade's stone plinth (a pipe): the rows
    y 1000-1080 darken in 6 dithered bands, to about 15 % at the bottom. (Phases 1 and 2: the floor slabs cover those rows.) Applied after the grade."""
    px = im.load()
    n = 0
    for y in range(1000, im.height):
        f = 0.78 - 0.63 * (y - 1000) / 80.0
        q = round(f * 6.0)  # 6 bands
        for x in range(im.width):
            c = px[x, y]
            if not c[3]:
                continue
            ff = q / 6.0
            if BAYER[(x & 3) + (y & 3) * 4] / 16.0 < (f * 6.0 - q + 0.5):
                ff = min(1.0, (q + 1) / 6.0)
            px[x, y] = (round(c[0] * ff), round(c[1] * ff), round(c[2] * ff), 255)
            n += 1
    return n


def row_step_h(im: Image.Image, x: int) -> float:
    """Mean colour step between columns x and x + 1 (a vertical seam)."""
    px = im.load()
    tot = n = 0
    for y in range(0, im.height, 2):
        a, b = px[x, y], px[x + 1, y]
        if a[3] and b[3]:
            tot += abs(a[0] - b[0]) + abs(a[1] - b[1]) + abs(a[2] - b[2])
            n += 1
    return tot / max(n, 1)


def row_step_v(im: Image.Image, y: int) -> float:
    px = im.load()
    tot = n = 0
    for x in range(0, im.width, 2):
        a, b = px[x, y], px[x, y + 1]
        if a[3] and b[3]:
            tot += abs(a[0] - b[0]) + abs(a[1] - b[1]) + abs(a[2] - b[2])
            n += 1
    return tot / max(n, 1)


def build(check: bool, g: float) -> int:
    cfg = json.loads(CFG.read_text(encoding="utf-8")) if CFG.exists() else {}
    panels = load_panels()
    if not panels:
        print("no panels yet")
        return 1
    rows_img: list[Image.Image] = []
    for r in range(3):
        row = Image.new("RGBA", (W, PH), (0, 0, 0, 0))
        last = None
        for c in range(3):
            if (r, c) not in panels:
                continue
            if last is None:
                row.alpha_composite(panels[(r, c)], (COLS[c], 0))
            elif "--dither" in sys.argv:
                dither_join(row, panels[last], COLS[last[1]], 0, panels[(r, c)], COLS[c], 0, True)
            else:
                quilt_join(row, panels[last], COLS[last[1]], panels[(r, c)], COLS[c])
            last = (r, c)
        rows_img.append(row)
    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    for r in range(3):
        out.alpha_composite(rows_img[r], (0, ROWS[r]))
    po = out.load()
    for k in range(ROWS[0]):  # the top 24 rows: mirror of the first rows of the picture (only the roof's exit gap shows them)
        for x in range(W):
            po[x, ROWS[0] - 1 - k] = po[x, ROWS[0] + k]
    end = ROWS[2] + PH
    for k in range(H - end):  # the bottom 48 rows: mirror of the last rows (only the pit shows them once the middle floor has fallen)
        for x in range(W):
            po[x, end + k] = po[x, end - 1 - k]
    fixes = sorted(PANELS.glob("fix_*.png"), key=lambda q: (int(q.stem.split("_")[2]), int(q.stem.split("_")[1])))  # fix_<x>_<y>: by y, then x (a later crop pastes over its neighbour's overlap)
    for fp in fixes:
        parts = fp.stem.split("_")
        out.alpha_composite(Image.open(fp).convert("RGBA"), (int(parts[1]), int(parts[2])))
        print(f"  fix {fp.name}")
    (PANELS.parent).mkdir(parents=True, exist_ok=True)
    out.save(PANELS.parent / "mid_raw.png")  # the crops for join 1 are cut from this: before join 2's cornice copy
    if "--no-cornice2" not in sys.argv:
        print(f"  cornice copied over join 2: {cornice_copy(out)} px")
    gg = float(g)
    if gg != 1.0:
        grade(out, gg)
    print(f"  brazier light painted: {glow(out)} px")
    print(f"  pit darkened: {pit_dark(out)} px")
    ART.mkdir(parents=True, exist_ok=True)
    out.save(ART / "mid.png")
    print(f"joined {len(panels)} panels -> {(ART / 'mid.png').relative_to(ROOT)} ({W} x {H})")
    if check:
        inside = []
        for (r, c), im in panels.items():
            for yy in range(20, PH - 20, 11):
                px = im.load()
                s = sum(abs(px[x, yy][0] - px[x, yy + 1][0]) + abs(px[x, yy][1] - px[x, yy + 1][1]) + abs(px[x, yy][2] - px[x, yy + 1][2]) for x in range(0, PW, 4)) / (PW // 4)
                inside.append(s)
        med = statistics.median(inside) if inside else 0.0
        rep = {"inside_median": round(med, 1), "joins": []}
        for c in (1, 2):
            if all((r, c) in panels and (r, c - 1) in panels for r in range(3)):
                x = COLS[c] + 36
                st = row_step_h(out, x)
                rep["joins"].append({"x": x, "step": round(st, 1), "visible": st > 1.5 * med})
        for r in (1, 2):
            y = ROWS[r]
            st = row_step_v(out, y - 1)
            rep["joins"].append({"y": y, "step": round(st, 1), "visible": st > 1.5 * med})
        print(json.dumps(rep))
        (ART / "mid_seams.json").write_text(json.dumps(rep, indent=1), encoding="utf-8")
    return 0


def deep(g: float) -> int:
    """art/wip/r49a/panels/deep_raw.png (688 x 384, the far cavern) graded to art/arenas/snow/boss49/deep.png: it is seen only through the wall's holes, so it sits darker than the wall."""
    im = Image.open(PANELS / "deep_raw.png").convert("RGBA")
    grade(im, g)
    ART.mkdir(parents=True, exist_ok=True)
    im.save(ART / "deep.png")
    print(f"deep band {im.size} graded x{g} -> {(ART / 'deep.png').relative_to(ROOT)}; mean luma {mean_luma(im):.1f}")
    return 0


if __name__ == "__main__":
    if len(sys.argv) >= 2 and sys.argv[1] == "deep":
        sys.exit(deep(float(next((a.split("=", 1)[1] for a in sys.argv if a.startswith("--grade=")), 0.5))))
    if len(sys.argv) >= 2 and sys.argv[1] == "build":
        gr = float(next((a.split("=", 1)[1] for a in sys.argv if a.startswith("--grade=")), GRADE))
        sys.exit(build("--check" in sys.argv, gr))
    print(__doc__)
