"""Run 46 lane R: the shaft's tall painted band from stacked PixelLab panels (create_image_pro caps at 792 x 336; the shaft is 768 x 1776).

  python tools/r46r/stack.py <band> [--check]
      band = mid | far. Reads art/wip/r46r/panels/<band>_<k>.png, k = 0 at the BOTTOM (the floor), each next one 288 px higher
      (336 tall, the top 48 rows of panel k under the bottom 48 rows of panel k+1). Writes art/arenas/snow/boss46/<band>.png (768 x 1776 for mid).
      The 48-row overlap is joined by a 4x4 ordered dither (every pixel is one panel's or the other's: no blend, no alpha), the lower panel winning
      more rows toward the bottom of the overlap. Missing panels stay transparent (the stand-in shows through).
  --check prints the seam numbers: the mean colour step between neighbouring rows ACROSS each join vs the median step INSIDE the panels
      (a join that steps more than 1.5x the inside median is called VISIBLE).
"""
from __future__ import annotations

import json
import statistics
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
ART = ROOT / "art" / "arenas" / "snow" / "boss46"
PANELS = ROOT / "art" / "wip" / "r46r" / "panels"  # the kept PixelLab panels (sources; only the stacked band ships)
PANEL_H = 336
STEP = 288
SEAM = PANEL_H - STEP
BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
SIZES = {"mid": (768, 1776), "far": (768, 912)}
GRADES = {"mid": 0.42, "far": 0.36}  # --grade=<k> overrides
LIFT = (900, 300, 0.22)  # 01:45: the crown's stills read at luma 22-24 against 31-33 below (Run 45's 30-32): above y 900 the band is lifted, ramping to +22 % over 300 rows (a per-row gain after the joins are painted: no step anywhere)


def row_step(img: Image.Image, y: int) -> float:
    w = img.width
    px = img.load()
    tot = 0.0
    n = 0
    for x in range(0, w, 2):
        a = px[x, y]
        b = px[x, y + 1]
        if a[3] == 0 or b[3] == 0:
            continue
        tot += abs(a[0] - b[0]) + abs(a[1] - b[1]) + abs(a[2] - b[2])
        n += 1
    return tot / max(n, 1)


SKY_SEED = (390, 30)  # inside the crown's painted sky band (panel 5)
SKY_COLOURS = {(43, 66, 119), (54, 76, 126)}  # its two flat sky blues as PixelLab painted them


def _sky_mask(im: Image.Image) -> set:
    """The crown's painted sky (the flat blues connected to SKY_SEED, plus the lone star pixels inside them), above y 120."""
    px = im.load()
    w = im.width
    seen = set()
    stack = [SKY_SEED]
    while stack:
        x, y = stack.pop()
        if (x, y) in seen or x < 0 or y < 0 or x >= w or y >= 120:
            continue
        if px[x, y][:3] not in SKY_COLOURS:
            continue
        seen.add((x, y))
        stack += [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]
    stars = set()
    for (x, y) in list(seen):
        for (nx, ny) in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if (nx, ny) in seen or nx < 1 or ny < 1 or nx >= w - 1 or ny >= 119:
                continue
            around = [(nx + 1, ny), (nx - 1, ny), (nx, ny + 1), (nx, ny - 1)]
            if sum(1 for a in around if a in seen) >= 3:
                stars.add((nx, ny))
    return seen | stars


def _mean_luma(im: Image.Image) -> float:
    px = [p for p in im.getdata() if p[3]]
    return sum(0.299 * p[0] + 0.587 * p[1] + 0.114 * p[2] for p in px) / max(len(px), 1)


def _level(im: Image.Image, ref: float | None) -> Image.Image:
    """One multiply per panel so every panel sits at panel 0's mean light (PixelLab lit the winch storey a step brighter and greener)."""
    if ref is None:
        return im
    k = max(0.75, min(1.25, ref / max(_mean_luma(im), 1.0)))
    out = im.copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            c = px[x, y]
            if c[3]:
                px[x, y] = (min(255, round(c[0] * k)), min(255, round(c[1] * k)), min(255, round(c[2] * k)), 255)
    return out


def main() -> int:
    band = sys.argv[1] if len(sys.argv) > 1 else "mid"
    check = "--check" in sys.argv
    w, h = SIZES[band]
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    panels: list[tuple[int, Image.Image]] = []
    ref_luma = None
    k = 0
    while True:
        p = PANELS / f"{band}_{k}.png"
        y = h - PANEL_H - STEP * k
        if y < -STEP:
            break
        if p.exists():
            im = Image.open(p).convert("RGBA")
            if im.size != (w, PANEL_H):
                print(f"  {p.name}: size {im.size} != {(w, PANEL_H)}: skipped")
            else:
                panels.append((y, _level(im, ref_luma)))
                if ref_luma is None:
                    ref_luma = _mean_luma(im)  # panel 0 (the one the lead approved) sets every other panel's level
        k += 1
    for y, im in panels:  # bottom first: each higher panel is laid over the one below, then the overlap re-dithered
        out.alpha_composite(im, (0, max(y, 0)) if y >= 0 else (0, 0), (0, 0 if y >= 0 else -y))
    # the joins: rows [y_upper + STEP, y_upper + PANEL_H) hold both; dither between them
    seams = []
    by_y = {y: im for y, im in panels}
    for y, im in panels:
        upper_y = y - STEP
        if upper_y not in by_y:
            continue
        up = by_y[upper_y]
        po = out.load()
        pu = up.load()
        pl = im.load()
        top = y  # the overlap begins at the lower panel's top row
        for r in range(SEAM):
            wy = top + r
            if wy < 0 or wy >= h:
                continue
            frac = (r + 0.5) / SEAM  # 0 at the overlap's top: the upper panel; 1 at its bottom: the lower one
            for x in range(w):
                lower_wins = BAYER[(x & 3) + (wy & 3) * 4] / 16.0 < frac
                po[x, wy] = pl[x, r] if lower_wins else pu[x, STEP + r]
        seams.append(top)
    # the joins repainted by inpaint (tools/r46r/seam_fix.py): fix_<band>_<x>_<y>.png holds only the repainted band, pasted where it was cut
    fixes = []
    for fp in PANELS.glob(f"fix_{band}_*.png"):
        parts = fp.stem.split("_")  # fix_<band>_<x>_<y>[_<order>]: the joins are order 0, later patches over them 1, 2...
        fixes.append((int(parts[4]) if len(parts) > 4 else 0, fp.name, int(parts[2]), int(parts[3]), fp))
    for _o, _n, fx, fy, fp in sorted(fixes):
        out.alpha_composite(Image.open(fp).convert("RGBA"), (fx, fy))
        print(f"  fix {fp.name} at ({fx}, {fy})")
    out.save(PANELS.parent / f"{band}_raw.png")  # the ungraded band: what seam_fix.py cuts its crops from
    p5 = PANELS / "mid_5.png"
    sky_holes = _sky_mask(Image.open(p5).convert("RGBA")) if band == "mid" and p5.exists() else set()  # read on the panel as painted (panel 5 sits at y 0)
    if band == "mid":
        y_from, ramp, gain = LIFT
        po3 = out.load()
        for yy in range(min(h, y_from)):
            k = 1.0 + gain * min(1.0, (y_from - yy) / ramp)
            for xx in range(w):
                c = po3[xx, yy]
                if c[3]:
                    po3[xx, yy] = (min(255, round(c[0] * k)), min(255, round(c[1] * k)), min(255, round(c[2] * k)), 255)
    # the grade: PixelLab paints the wall by day; Run 45's shaft (the last look GG saw) is mean luma 23, p95 41. One multiply per colour (the palette stays
    # the panel's own, fewer colours if two meet), so the back wall sits under the fighters and danger stays the brightest thing.
    grade = float(next((a.split("=", 1)[1] for a in sys.argv if a.startswith("--grade=")), GRADES.get(band, 1.0)))
    knee = 58.0  # the lead (00:00): the ice curtain was the largest bright area behind the fight: everything over this luma is pressed down
    if grade != 1.0:
        po2 = out.load()
        memo: dict = {}
        for yy in range(h):
            for xx in range(w):
                c = po2[xx, yy]
                if not c[3]:
                    continue
                g = memo.get(c)
                if g is None:
                    r0, g0, b0 = c[0] * grade, c[1] * grade, min(c[2] * grade * 1.06, 255.0)
                    lum = 0.299 * r0 + 0.587 * g0 + 0.114 * b0
                    if lum > knee:
                        k = (knee + (lum - knee) * 0.45) / lum
                        r0, g0, b0 = r0 * k, g0 * k, b0 * k
                    g = (round(r0), round(g0), round(b0), 255)
                    memo[c] = g
                po2[xx, yy] = g
    if sky_holes:
        po4 = out.load()
        for (xx, yy) in sky_holes:
            po4[xx, yy] = (0, 0, 0, 0)  # the crown's open sky: the far band (our Snow night sky, parallax) shows through
        print(f"  sky hole: {len(sky_holes)} px opened in the crown")
    dest = ART / f"{band}.png"
    dest.parent.mkdir(parents=True, exist_ok=True)
    out.save(dest)
    print(f"stacked {len(panels)} {band} panels -> {dest.relative_to(ROOT)} ({w} x {h}); joins at y {seams}")
    if check:
        inside = []
        for y, im in panels:
            for r in range(SEAM + 8, PANEL_H - 9, 7):
                inside.append(row_step(im, r))
        med = statistics.median(inside) if inside else 0.0
        rep = {"inside_median": round(med, 1), "joins": []}
        for s in seams:
            across = max(row_step(out, s - 1), row_step(out, s + SEAM - 1)) if s > 0 else row_step(out, s + SEAM - 1)
            vis = across > 1.5 * med
            rep["joins"].append({"y": s, "step": round(across, 1), "visible": vis})
            print(f"  join y {s}: step {across:.1f} vs inside median {med:.1f} -> {'VISIBLE' if vis else 'ok'}")
        (ART / f"{band}_seams.json").write_text(json.dumps(rep, indent=1), encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())
