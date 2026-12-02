"""Run 46 lead: THE FLUIDITY METER. One number table per clip, at its real data ticks, before anyone looks at a picture.

Usage:
  python tools/r46/fluid_meter.py <clip.json | strip.png> [--png=<strip.png>] [--cell=WxH] [--holds=5 | 5,4,4,...]
        [--seq=0,1,2,1] [--kind=motion|idle] [--peak=<drawing index>] [--scale=<x>] [--name=<label>] [--json]
Inputs it understands:
  * a Run 46 clip JSON  {"cell": [w, h], "frames": n, "holds": [ticks...], "events": {...}}   (png = same name .png)
  * a hero clip JSON    {"cell": [w, h], "drawings": [{"hold": t}, ...]}  (png from --png=, else assets/approved/hero_pl/<name>.png)
  * a Run 45 clip JSON  {"cell": [w, h], "frames": n}  (holds from --holds=, they lived in code)
  * a bare strip PNG with --cell= and --holds=
--seq plays drawings in that order (e.g. a ping-pong idle); --holds then gives one hold per seq entry (or one number for all).
--scale multiplies every hold (the learned tempo, e.g. --scale=0.5), rounded, at least 1 tick.
--norot skips the rotated-still scan (Run 47 census: one leopard clip took > 6 min); never for a head's table.
--peak names ONE drawing (by index in the strip) that may hold <= 12 ticks as the tell peak.

Checks (pass for a motion clip; idle in brackets):
  drawings/s   effective new drawings per second at 60 Hz (a run counts only if it differs >= the floor from the run before it and is
               not an A-B-A flicker)                               >= 12   [>= 7.5: a breath may hold 8]
  max hold     longest time one drawing (or its near-duplicates) stays on screen, ticks
                                                                   <= 5 (the peak <= 12)   [<= 12]
  diff min/med neighbour difference % (differing pixels / union silhouette, best x/y shift +-4 px removed)
                                                                   min >= 4 [>= 2]; a spike (> 40 % and > 2x the median) only on a 1-tick smear
  sil change   1 - IoU of neighbour silhouettes (median, max)      reported
  pop          per neighbour pair: outline jump + off-palette + area-scale jump (each 0/1); the clip's pop score = the sum   == 0
  rotated      drawing pairs where one is a rotation (10-350 deg) of the other (IoU >= 0.93 and colour match >= 0.80)       == 0
  flicker      A-B-A triples where B lasts <= 2 ticks and A ~ A'    reported (never counted as motion)
Thresholds are calibrated (docs/goal46/ITER_LEAD.md "meter calibration"): Run 45 Rimefang coil/land/leap FAIL, the hero's approved clips PASS.
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]

# ------------------------------------------------------------------ thresholds (calibrated 22 Nov, see ITER_LEAD)
DPS_MOTION = 12.0
DPS_IDLE = 7.5
HOLD_MOTION = 5
HOLD_PEAK = 12
HOLD_IDLE = 12  # the hero's approved idle holds a near-same breath 12 ticks (calibration)
DIFF_FLOOR_MOTION = 4.0
DIFF_FLOOR_IDLE = 2.0
DIFF_POP = 40.0  # a pair is a POP when it is > 40 % AND > 2x the clip's own median step (a spike, not a fast clip)
POP_SPIKE = 2.0
NEAR_DUP = 2.0  # % : below this two drawings are the same drawing
OUTLINE_JUMP = 0.22  # change in the share of dark pixels on the silhouette edge
AREA_JUMP = 0.30  # relative change in opaque pixel area between neighbours (a scale jump)
OFFPAL_MAX = 0  # off-palette pixels allowed per drawing
ROT_IOU = 0.93
ROT_COLOUR = 0.80
SHIFT = 4


def _palette() -> np.ndarray:
    pj = json.loads((ROOT / "art" / "palette.json").read_text(encoding="utf-8"))
    cols: list[tuple[int, int, int]] = []

    def walk(o: object) -> None:
        if isinstance(o, str) and o.startswith("#") and len(o) in (7, 9):
            cols.append((int(o[1:3], 16), int(o[3:5], 16), int(o[5:7], 16)))
        elif isinstance(o, dict):
            for v in o.values():
                walk(v)
        elif isinstance(o, list):
            for v in o:
                walk(v)

    walk(pj)
    return np.array(sorted(set(cols)), dtype=np.int32)


def _load(argv: list[str]) -> tuple[str, list[np.ndarray], list[int], dict]:
    opts: dict[str, str] = {}
    pos: list[str] = []
    for a in argv:
        if a.startswith("--"):
            k, _, v = a[2:].partition("=")
            opts[k] = v if v != "" else "1"
        else:
            pos.append(a)
    if not pos:
        raise SystemExit(__doc__)
    src = Path(pos[0])
    meta: dict = {}
    png: Path
    if src.suffix.lower() == ".json":
        meta = json.loads(src.read_text(encoding="utf-8"))
        if "png" in opts:
            png = Path(opts["png"])
        elif src.with_suffix(".png").exists():
            png = src.with_suffix(".png")
        else:
            png = ROOT / "assets" / "approved" / "hero_pl" / (src.stem + ".png")
    else:
        png = src
    im = np.array(Image.open(png).convert("RGBA"))
    if "cell" in opts:
        cw, ch = (int(x) for x in opts["cell"].lower().split("x"))
    elif "cell" in meta:
        cw, ch = int(meta["cell"][0]), int(meta["cell"][1])
    else:
        ch = im.shape[0]
        cw = ch
    n = im.shape[1] // cw
    if "frames" in meta:
        n = min(n, int(meta["frames"]))
    if "drawings" in meta:
        n = min(n, len(meta["drawings"]))
    cells = [im[0:ch, i * cw:(i + 1) * cw] for i in range(n)]
    seq = [int(x) for x in opts["seq"].split(",")] if "seq" in opts else list(range(n))
    holds: list[int]
    if "holds" in opts:
        hv = [int(x) for x in opts["holds"].split(",")]
        holds = hv * len(seq) if len(hv) == 1 else hv
    elif "holds" in meta:
        holds = [int(h) for h in meta["holds"]]
    elif "drawings" in meta:
        holds = [int(d.get("hold", 1)) for d in meta["drawings"]][:n]
    else:
        raise SystemExit("no holds: pass --holds= (Run 45 clips kept their timing in code)")
    if len(holds) != len(seq):
        raise SystemExit("holds (%d) != drawings shown (%d)" % (len(holds), len(seq)))
    sc = float(opts.get("scale", "1"))
    holds = [max(1, int(round(h * sc))) for h in holds]
    frames = [cells[i] for i in seq]
    opts["_seq"] = ",".join(str(i) for i in seq)
    name = opts.get("name", src.stem + ("@x%s" % opts["scale"] if "scale" in opts else ""))
    return name, frames, holds, opts


def _mask(c: np.ndarray) -> np.ndarray:
    return c[:, :, 3] > 0


def _diff(a: np.ndarray, b: np.ndarray) -> float:
    """% of differing pixels over the union silhouette, the best integer shift (+-SHIFT) removed."""
    best = 1e9
    h, w = a.shape[:2]
    ma, mb = _mask(a), _mask(b)
    for dy in range(-SHIFT, SHIFT + 1):
        for dx in range(-SHIFT, SHIFT + 1):
            bs = np.zeros_like(b)
            ys0, ys1 = max(0, dy), min(h, h + dy)
            xs0, xs1 = max(0, dx), min(w, w + dx)
            bs[ys0:ys1, xs0:xs1] = b[ys0 - dy:ys1 - dy, xs0 - dx:xs1 - dx]
            mbs = _mask(bs)
            union = ma | mbs
            u = int(union.sum())
            if u == 0:
                return 0.0
            diff = (ma != mbs) | (ma & mbs & (np.abs(a[:, :, :3].astype(int) - bs[:, :, :3].astype(int)).sum(axis=2) > 24))
            d = 100.0 * float(diff.sum()) / u
            if d < best:
                best = d
    return best


def _iou(a: np.ndarray, b: np.ndarray) -> float:
    ma, mb = _mask(a), _mask(b)
    u = int((ma | mb).sum())
    return 1.0 if u == 0 else float((ma & mb).sum()) / u


def _edge_dark(c: np.ndarray) -> float:
    m = _mask(c)
    pad = np.pad(m, 1)
    inner = pad[:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, :-2] & pad[1:-1, 2:]
    edge = m & ~inner
    if edge.sum() == 0:
        return 0.0
    lum = c[:, :, :3].astype(float) @ np.array([0.299, 0.587, 0.114])
    return float((lum[edge] < 60).mean())


def _offpal(c: np.ndarray, pal: np.ndarray) -> int:
    m = _mask(c)
    px = c[:, :, :3][m].astype(np.int32)
    if px.size == 0:
        return 0
    uniq, inv = np.unique(px, axis=0, return_inverse=True)
    d = ((uniq[:, None, :] - pal[None, :, :]) ** 2).sum(axis=2).min(axis=1)
    bad = d > 0
    return int(bad[inv.reshape(-1)].sum())


def _crop(c: np.ndarray) -> np.ndarray:
    m = _mask(c)
    ys, xs = np.nonzero(m)
    if ys.size == 0:
        return c
    return c[ys.min():ys.max() + 1, xs.min():xs.max() + 1]


def _rotated(a: np.ndarray, b: np.ndarray) -> float:
    """The best rotation (10-350 deg) of b onto a, centroids aligned: returns the angle if it matches (else 0)."""
    ca, cb = _crop(a), _crop(b)
    S = int(math.ceil(math.hypot(*ca.shape[:2]) + math.hypot(*cb.shape[:2]))) // 2 * 2 + 8

    def place(c: np.ndarray) -> Image.Image:
        canvas = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        m = _mask(c)
        ys, xs = np.nonzero(m)
        cy, cx = ys.mean(), xs.mean()
        canvas.paste(Image.fromarray(c), (int(S / 2 - cx), int(S / 2 - cy)))
        return canvas

    pa = np.array(place(ca))
    ib = place(cb)
    ma = _mask(pa)
    if ma.sum() < 30:
        return 0.0
    for ang in range(10, 351, 5):
        rb = np.array(ib.rotate(ang, resample=Image.NEAREST))
        mb = _mask(rb)
        u = (ma | mb).sum()
        inter = ma & mb
        iou = inter.sum() / u if u else 0.0
        if iou >= ROT_IOU:
            col = (np.abs(pa[:, :, :3].astype(int) - rb[:, :, :3].astype(int)).sum(axis=2)[inter] <= 48).mean()
            if col >= ROT_COLOUR:
                return float(ang)
    return 0.0


def measure(name: str, frames: list[np.ndarray], holds: list[int], opts: dict) -> dict:
    kind = opts.get("kind", "motion")
    idle = kind == "idle"
    peak = int(opts["peak"]) if "peak" in opts else -1
    seq = [int(x) for x in opts["_seq"].split(",")]
    pal = _palette()
    total = sum(holds)
    nb = [_diff(frames[i], frames[i + 1]) for i in range(len(frames) - 1)]
    # runs: merge near-duplicate neighbours into one held drawing
    runs: list[list[int]] = []  # [first frame index, ticks, strip index]
    for i, h in enumerate(holds):
        if runs and nb[i - 1] < NEAR_DUP:
            runs[-1][1] += h
        else:
            runs.append([i, h, seq[i]])
    flicker = 0
    counted = 0
    floor = DIFF_FLOOR_IDLE if idle else DIFF_FLOOR_MOTION
    for k, r in enumerate(runs):
        if k == 0:
            counted += 1
            continue
        prev = runs[k - 1]
        d = _diff(frames[prev[0]], frames[r[0]])
        if d < floor:
            continue
        if 0 < k < len(runs) - 1:
            nxt = runs[k + 1]
            if r[1] <= 2 and _diff(frames[prev[0]], frames[nxt[0]]) < NEAR_DUP:
                flicker += 1
                continue
        counted += 1
    dps = counted / (total / 60.0) if total else 0.0
    max_hold = 0
    peak_hold = 0
    for r in runs:
        if r[2] == peak:
            peak_hold = max(peak_hold, r[1])
        else:
            max_hold = max(max_hold, r[1])
    sil = [1.0 - _iou(frames[i], frames[i + 1]) for i in range(len(frames) - 1)]
    # pop
    pops = 0
    pop_why: list[str] = []
    ed = [_edge_dark(f) for f in frames]
    area = [int(_mask(f).sum()) for f in frames]
    offs = [_offpal(f, pal) for f in frames]
    for i in range(len(frames) - 1):
        if abs(ed[i] - ed[i + 1]) > OUTLINE_JUMP:
            pops += 1
            pop_why.append("outline %d-%d" % (i, i + 1))
        if area[i] and abs(area[i + 1] - area[i]) / max(area[i], area[i + 1]) > AREA_JUMP:
            pops += 1
            pop_why.append("scale %d-%d" % (i, i + 1))
    off_total = sum(1 for o in offs if o > OFFPAL_MAX)
    if off_total:
        pops += off_total
        pop_why.append("offpal x%d (max %d px)" % (off_total, max(offs)))
    med_all = float(np.median([d for d in nb if d >= NEAR_DUP] or [0.0]))
    big = [i for i, d in enumerate(nb) if d > max(DIFF_POP, POP_SPIKE * med_all) and holds[i + 1] > 1]
    # rotated stills among distinct drawings
    uniq_idx: list[int] = []
    for i in sorted(set(seq)):
        uniq_idx.append(i)
    strip_frames = {seq[i]: frames[i] for i in range(len(seq))}
    rot_pairs: list[str] = []
    for x in range(len(uniq_idx) if opts.get("norot") != "1" else 0):  # Run 47 lead: --norot skips this O(n^2 x 69) scan (the census)
        for y in range(x + 1, len(uniq_idx)):
            a, b = strip_frames[uniq_idx[x]], strip_frames[uniq_idx[y]]
            if _diff(a, b) < NEAR_DUP:
                continue
            ang = _rotated(a, b)
            if ang:
                rot_pairs.append("%d~%d@%d" % (uniq_idx[x], uniq_idx[y], ang))
    distinct_nb = [d for d in nb if d >= NEAR_DUP] or [0.0]
    dmin = min(distinct_nb)
    dmed = float(np.median(distinct_nb))
    fails: list[str] = []
    if dps < (DPS_IDLE if idle else DPS_MOTION):
        fails.append("dps")
    if max_hold > (HOLD_IDLE if idle else HOLD_MOTION):
        fails.append("hold")
    if peak_hold > HOLD_PEAK:
        fails.append("peak")
    if dmin < floor and len(distinct_nb) > 1:
        fails.append("diffmin")
    if big:
        fails.append("diff>40@%s" % ",".join(str(i) for i in big))
    if pops:
        fails.append("pop")
    if rot_pairs:
        fails.append("rotated")
    return {
        "clip": name, "kind": kind, "ticks": total, "shown": len(frames), "distinct": len(set(seq)),
        "dps": round(dps, 1), "max_hold": max_hold, "peak_hold": peak_hold,
        "diff_min": round(dmin, 1), "diff_med": round(dmed, 1),
        "sil_med": round(float(np.median(sil)) if sil else 0.0, 3), "sil_max": round(max(sil) if sil else 0.0, 3),
        "pop": pops, "pop_why": pop_why, "rotated": rot_pairs, "flicker": flicker,
        "result": "PASS" if not fails else "FAIL", "fails": fails,
    }


HEAD = "| clip | kind | ticks | shown/distinct | drawings/s | max hold (peak) | diff min/med % | sil med/max | pop | rotated | flicker | result |"


def row(r: dict) -> str:
    return "| %s | %s | %d | %d/%d | %.1f | %d (%d) | %.1f/%.1f | %.3f/%.3f | %d%s | %d | %d | **%s** %s |" % (
        r["clip"], r["kind"], r["ticks"], r["shown"], r["distinct"], r["dps"], r["max_hold"], r["peak_hold"],
        r["diff_min"], r["diff_med"], r["sil_med"], r["sil_max"], r["pop"],
        (" (" + "; ".join(r["pop_why"][:3]) + ")") if r["pop_why"] else "", len(r["rotated"]), r["flicker"],
        r["result"], ",".join(r["fails"]))


def main() -> int:
    name, frames, holds, opts = _load(sys.argv[1:])
    r = measure(name, frames, holds, opts)
    if "json" in opts:
        print(json.dumps(r))
    else:
        print(HEAD)
        print("|---|---|---|---|---|---|---|---|---|---|---|---|")
        print(row(r))
    return 0 if r["result"] == "PASS" else 1


if __name__ == "__main__":
    sys.exit(main())
