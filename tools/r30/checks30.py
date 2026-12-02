"""Run 30 (the lead): checks that see what GG saw in Run 29 and the detectors missed (GG notes 14, 15, 16).

  python tools/r30/checks30.py overlay  <dir> [<dir>...]   every collider drawn over each frame -> <dir>/overlay/<file> (a picture, no verdict)
  python tools/r30/checks30.py floating <dir> [<dir>...]   a prop's bottom edge vs the collider under it (FAIL: > 3 px above it, or nothing under it)
  python tools/r30/checks30.py invisible <dir> [<dir>...]  a collider's top edge with nothing drawn on it (FAIL: < 6 luma across the edge)
  python tools/r30/checks30.py contrast <dir|png> [...]    each frame's contrast vs the style bible's range (FAIL: outside it by > 10 %)
  python tools/r30/checks30.py all <dir> [...]             floating + invisible + contrast (+ overlay pictures)
  add --json=<out> to write the results. Exit 1 = a FAIL.

The frames come from tools/r30/col_strip.tscn (a ForestRoom layout) or tools/r30/col_space.tscn (a story space): frames.json (Run 26 format,
cam_left/cam_top per frame, props in "sprites" with world rects) + colliders.json (every StaticBody2D/AnimatableBody2D shape, world points).
Why colliders and not pixels: Run 29's pixel "sticker" check passed the Forest's axe, stump and campsite (note 16): their pixels matched,
their feet did not touch the ground the hero stands on.

The numbers:
  floating   prop bottom (world rect y1) vs the highest collider top under the prop's middle half: gap > 3 px -> FAIL "floats N px";
             no collider under it at all -> FAIL "no ground"; sunk > 12 px -> WARN.
  invisible  for each collider top edge inside the frame (>= 16 px wide, one-way or not): mean |luma(2 px above) - luma(2 px below)|
             along it < 6 -> FAIL ("a wall/floor you can't see": GG note 15). The frame's bottom 4 px and the HUD (top-left 170x60) skipped.
  contrast   luma (Rec.601) per frame: the share of near-black pixels (luma < 14), the mean std in 8x8 blocks (local contrast) and the mean
             neighbour step (edge harshness). The style bible's six frames (scaled to 640x360) give the MEDIAN of each (the max is the
             bible's own Forest frame, which GG called far too hard); a frame over a median by > 10 % -> FAIL (note 14: "too high").
             Red once on Run 29: GG's 02 Processional, 03 climb, 04/05 Forest, 12 home fail; his town frames pass.
"""
from __future__ import annotations

import glob
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
BIBLE = ROOT / "docs" / "style_bible"
FLOAT_PX = 3
SUNK_PX = 12
EDGE_LUMA = 6.0
EDGE_MIN_W = 16
DARK = 14
SLACK = 1.10


def luma(img: Image.Image) -> np.ndarray:
    a = np.asarray(img.convert("RGB"), dtype=np.float32)
    return a[..., 0] * 0.299 + a[..., 1] * 0.587 + a[..., 2] * 0.114


def native(img: Image.Image) -> Image.Image:
    """A frame at 640x360 (a GG screenshot is scaled down by its integer factor, or nearest-resized)."""
    if img.size == (640, 360):
        return img
    return img.convert("RGB").resize((640, 360), Image.NEAREST)


def load_dir(d: Path) -> tuple[list[dict], list[dict]]:
    fr = json.loads((d / "frames.json").read_text(encoding="utf-8")).get("frames", []) if (d / "frames.json").exists() else []
    co = json.loads((d / "colliders.json").read_text(encoding="utf-8")).get("colliders", []) if (d / "colliders.json").exists() else []
    return fr, co


def tops(colliders: list[dict]) -> list[tuple[float, float, float, bool]]:
    """Each collider's top surface as (x0, x1, y, one_way): the min y of its points, across its x extent."""
    out = []
    for c in colliders:
        pts = c.get("pts", [])
        if len(pts) < 2:
            continue
        xs = [p[0] for p in pts]
        ys = [p[1] for p in pts]
        out.append((float(min(xs)), float(max(xs)), float(min(ys)), bool(c.get("one_way", False))))
    return out


class Res:
    def __init__(self) -> None:
        self.rows: list[dict] = []

    def add(self, check: str, level: str, what: str, detail: str) -> None:
        self.rows.append({"check": check, "level": level, "what": what, "detail": detail})

    def fails(self) -> int:
        return sum(1 for r in self.rows if r["level"] == "FAIL")


def floating(d: Path, res: Res) -> None:
    frames, cols = load_dir(d)
    if not cols:
        res.add("floating", "WARN", str(d), "no colliders.json: capture with tools/r30/col_strip.tscn or col_space.tscn")
        return
    t = tops(cols)
    seen: set[str] = set()
    for f in frames:
        for s in f.get("sprites", []):
            if s.get("kind") != "prop":
                continue
            x0, y0, x1, y1 = [float(v) for v in s["rect"]]
            cl, ct = float(f.get("cam_left", 0)), float(f.get("cam_top", 0))
            if x1 < cl or x0 > cl + 640 or y1 < ct or y0 > ct + 360:
                continue  # judged only where it is on screen (the strip maps a prop of a chunk not yet streamed to a stale place)
            key = f'{s.get("name")}@{int(x0)},{int(y1)}'
            if key in seen:
                continue
            seen.add(key)
            q0 = x0 + (x1 - x0) * 0.25
            q1 = x1 - (x1 - x0) * 0.25
            under = [ty for (a, b, ty, _ow) in t if a <= q1 and b >= q0 and ty >= y1 - SUNK_PX - 40]
            if not under:
                res.add("floating", "FAIL", f'{d.name}/{s.get("name")}', f"no ground under it (bottom y {y1:.0f}, x {x0:.0f}-{x1:.0f})")
                continue
            ty = min(under, key=lambda v: abs(v - y1))
            gap = ty - y1
            if gap > FLOAT_PX:
                res.add("floating", "FAIL", f'{d.name}/{s.get("name")}', f"floats {gap:.0f} px above the collider (bottom {y1:.0f}, ground {ty:.0f})")
            elif -gap > SUNK_PX:
                res.add("floating", "WARN", f'{d.name}/{s.get("name")}', f"sunk {-gap:.0f} px into the collider")
            else:
                res.add("floating", "PASS", f'{d.name}/{s.get("name")}', f"on the ground ({gap:+.0f} px)")


def invisible(d: Path, res: Res) -> None:
    frames, cols = load_dir(d)
    t = tops(cols)
    flagged: set[str] = set()
    for f in frames:
        p = d / f["file"]
        if not p.exists():
            continue
        L = luma(native(Image.open(p)))
        cl, ct = float(f.get("cam_left", 0)), float(f.get("cam_top", 0))
        for (a, b, ty, ow) in t:
            sx0, sx1, sy = int(max(0, a - cl)), int(min(639, b - cl)), int(round(ty - ct))
            if sx1 - sx0 < EDGE_MIN_W or sy < 3 or sy > 360 - 6:
                continue
            xs = [x for x in range(sx0, sx1) if not (x < 170 and sy < 60)]
            if len(xs) < EDGE_MIN_W:
                continue
            step = np.abs(L[sy - 3:sy - 1, xs].mean(axis=0) - L[sy:sy + 2, xs].mean(axis=0))
            for w0 in range(0, len(xs) - EDGE_MIN_W + 1, EDGE_MIN_W):  # 16 px windows: a half-drawn floor still shows its blind half
                diff = float(step[w0:w0 + EDGE_MIN_W].mean())
                wx = xs[w0] + cl
                key = f"{a:.0f},{b:.0f},{ty:.0f}"
                if diff < EDGE_LUMA and key not in flagged:
                    flagged.add(key)
                    res.add("invisible", "FAIL", f'{d.name}/{f["file"]}', f"collider top x {a:.0f}-{b:.0f} y {ty:.0f}{' (one-way)' if ow else ''}: nothing drawn on it at x {wx:.0f} (edge luma {diff:.1f})")


def overlay(d: Path, res: Res) -> None:
    frames, cols = load_dir(d)
    od = d / "overlay"
    od.mkdir(exist_ok=True)
    n = 0
    for f in frames:
        p = d / f["file"]
        if not p.exists():
            continue
        im = native(Image.open(p)).convert("RGB")
        dr = ImageDraw.Draw(im)
        cl, ct = float(f.get("cam_left", 0)), float(f.get("cam_top", 0))
        for c in cols:
            pts = [(x - cl, y - ct) for x, y in c.get("pts", [])]
            if len(pts) < 2:
                continue
            col = (0, 255, 255) if c.get("one_way") else (255, 40, 40)
            dr.line(pts + ([pts[0]] if len(pts) > 2 else []), fill=col, width=1)
        for s in f.get("sprites", []):
            x0, y0, x1, y1 = s["rect"]
            dr.rectangle([x0 - cl, y0 - ct, x1 - cl, y1 - ct], outline=(255, 255, 0))
        im.resize((1280, 720), Image.NEAREST).save(od / f["file"])
        n += 1
    res.add("overlay", "INFO", str(od), f"{n} frames drawn ({len(cols)} colliders: red solid, cyan one-way, yellow props)")


KEYS = ("dark", "loc8", "grad")


def stats(img: Image.Image) -> dict:
    L = luma(native(img))
    lo, hi = np.percentile(L, [2, 98])
    h, w = L.shape
    loc8 = float(L[:h // 8 * 8, :w // 8 * 8].reshape(h // 8, 8, w // 8, 8).std(axis=(1, 3)).mean())
    grad = float(np.abs(np.diff(L, axis=1)).mean() + np.abs(np.diff(L, axis=0)).mean())
    return {"range": float(hi - lo), "std": float(L.std()), "dark": float((L < DARK).mean()), "loc8": loc8, "grad": grad}


def bible_max() -> dict:
    """The bar: the style bible's MEDIAN per measure (its max is its Forest frame, the one GG called far too hard: note 16)."""
    ss = [stats(Image.open(p)) for p in sorted(BIBLE.glob("*.png"))]
    return {k: float(np.median([s[k] for s in ss])) for k in KEYS} if ss else {k: 1e9 for k in KEYS}


def contrast(target: Path, res: Res, bm: dict) -> None:
    files = [target] if target.is_file() else sorted(Path(p) for p in glob.glob(str(target / "*.png")))
    for p in files:
        s = stats(Image.open(p))
        over = [f"{k} {s[k]:.3g} > {bm[k] * SLACK:.3g}" for k in KEYS if s[k] > bm[k] * SLACK]
        lvl = "FAIL" if over else "PASS"
        res.add("contrast", lvl, p.name if target.is_file() else f"{target.name}/{p.name}",
                ("; ".join(over)) if over else f"dark {s['dark']:.3f}, loc8 {s['loc8']:.1f}, grad {s['grad']:.1f}")


def main(argv: list[str]) -> int:
    js = next((a[7:] for a in argv if a.startswith("--json=")), "")
    args = [a for a in argv if not a.startswith("--")]
    if len(args) < 2:
        print(__doc__)
        return 2
    cmd, targets = args[0], [Path(a) for a in args[1:]]
    res = Res()
    bm = bible_max()
    for t in targets:
        if cmd in ("overlay", "all") and t.is_dir():
            overlay(t, res)
        if cmd in ("floating", "all") and t.is_dir():
            floating(t, res)
        if cmd in ("invisible", "all") and t.is_dir():
            invisible(t, res)
        if cmd in ("contrast", "all"):
            contrast(t, res, bm)
    for r in res.rows:
        if r["level"] != "PASS":
            print(f'{r["level"]:5} {r["check"]:9} {r["what"]}: {r["detail"]}')
    npass = sum(1 for r in res.rows if r["level"] == "PASS")
    print(f"R30 CHECKS {cmd}: {res.fails()} FAIL, {npass} PASS, {len(res.rows) - res.fails() - npass} other (bible median: dark {bm['dark']:.3f}, loc8 {bm['loc8']:.1f}, grad {bm['grad']:.1f}; x{SLACK})")
    if js:
        Path(js).write_text(json.dumps(res.rows, indent=1), encoding="utf-8")
    return 1 if res.fails() else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
