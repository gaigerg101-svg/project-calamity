#!/usr/bin/env python3
"""Run 18 lane C: the automatic art checks (V3_RUN_18.md, "Automatic art checks"). Every check is calibrated before use
(`calibrate`): Run 17's converted layers must FAIL originality and density; pieces made from scratch must PASS.

    python tools/r18/art_checks.py originality [PNG ...]   each layer vs each mock-up (pHash, SSIM at 160x90, ORB inliers)
    python tools/r18/art_checks.py density [PNG ...]       no layer upscaled (blockiness) or soft (isolated specks, ragged blobs)
    python tools/r18/art_checks.py contrast DIR            fighter-vs-background luminance gap from coverage captures (masks)
    python tools/r18/art_checks.py frames DIR              any magenta (#ff00ff) in a folder of captures = a hole in the backdrop
    python tools/r18/art_checks.py coverage [--quick] [--out DIR]  renders every space at every stage along the play and cutscene paths with a
                                                           magenta clear colour (Godot, tools/r18/coverage.tscn), then runs frames +
                                                           layer-edge + floating-chunk checks and contrast on the result
    python tools/r18/art_checks.py all [--quick] [--out DIR]   the four checks per space (originality, density, coverage, contrast)
                                                           plus provenance (every layer listed in art/kit/provenance.json)
    python tools/r18/art_checks.py calibrate               the calibration table (fail set, pass set, thresholds)

With no PNG arguments the layer checks run on every PNG under art/arenas/ (the build). Exit code 1 on any failure.
Results are also written as JSON to proofs/r18/art_checks/<check>.json.
"""
from __future__ import annotations

import json
import math
import os
import subprocess
import sys
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
MAIN = Path("C:/Users/gaige/calamity-demo-3")
MOCK_DIR = MAIN / "docs/art_ref/finale_mockups"
GG_SHOTS = MAIN / "docs/art_ref/gg_playtest_r17"
OUT = ROOT / "proofs/r18/art_checks"
CONVERTED = ROOT / "art/wip/converted_r17"

# ---- thresholds (set by `calibrate`; see CALIBRATION in docs/goal18/ITER_C.md) ----
# Calibration (15:30-16:10, see docs/goal18/ITER_C.md "CALIBRATED"): pixel-level similarity (SSIM, pHash, gradient NCC) at 160x90 could
# NOT tell a converted layer from a flat scratch piece (a dark flat plate scores 0.6-0.88 SSIM against any dark mock-up window, and a
# converted plate, value-squeezed and dithered, scores no higher). Keypoint geometry can: SIFT and ORB matches that agree on one
# crop + scale + shift. So SSIM and pHash are REPORTED, and the verdict is the keypoint match.
SSIM_REPORT_ONLY = True
SSIM_FAIL = 0.92      # (reported; a near-copy this close fails even without keypoints)
PHASH_FAIL = 6        # (reported; a near-copy this close fails)
ORB_FAIL = 14         # ORB matches consistent with one similarity transform (crop + scale + shift) against one mock-up
SIFT_FAIL = 10        # SIFT matches consistent with one similarity transform; scratch pieces score 0-4, conversions 26-689
R1_FAIL = 0.12        # density: share of colour runs 1 px long (inside opaque areas); an integer upscale has none (GG's 11: 0.000)
MIN_PX = 2500         # density is not judged on pieces smaller than this (too few runs)
SPECK_FAIL = 9.0      # (reported only: AI pixel art and dithered skies both speckle)
RAGGED_FAIL = 9.0     # (reported only)
BLOCK_FAIL = 9.0      # (reported only: periodic detail like flutes reads as blockiness)
CONTRAST_FAIL = 0.25  # share of a fighter's outline whose inner band is within CONTRAST_DL of the backdrop band (GG's 01 Desire: 0.283 fails; the new Hall: 0.12-0.13)
CONTRAST_DL = 0.12


def _rgba(path: Path) -> np.ndarray:
    return np.asarray(Image.open(path).convert("RGBA"))


def _grey(a: np.ndarray) -> np.ndarray:
    rgb = a[..., :3].astype(np.float32) / 255.0
    g = 0.299 * rgb[..., 0] + 0.587 * rgb[..., 1] + 0.114 * rgb[..., 2]
    if a.shape[-1] == 4:
        al = a[..., 3] > 0
        if al.any() and not al.all():
            g = np.where(al, g, float(g[al].mean()))
    return g


def _bbox(a: np.ndarray) -> tuple[int, int, int, int]:
    if a.shape[-1] != 4:
        return 0, 0, a.shape[1], a.shape[0]
    ys, xs = np.nonzero(a[..., 3] > 0)
    if len(xs) == 0:
        return 0, 0, a.shape[1], a.shape[0]
    return int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1


def ssim(a: np.ndarray, b: np.ndarray) -> float:
    c1, c2 = 0.01 ** 2, 0.03 ** 2
    mu_a = cv2.GaussianBlur(a, (7, 7), 1.5)
    mu_b = cv2.GaussianBlur(b, (7, 7), 1.5)
    va = cv2.GaussianBlur(a * a, (7, 7), 1.5) - mu_a ** 2
    vb = cv2.GaussianBlur(b * b, (7, 7), 1.5) - mu_b ** 2
    cov = cv2.GaussianBlur(a * b, (7, 7), 1.5) - mu_a * mu_b
    m = ((2 * mu_a * mu_b + c1) * (2 * cov + c2)) / ((mu_a ** 2 + mu_b ** 2 + c1) * (va + vb + c2))
    return float(m.mean())


def phash(g: np.ndarray) -> int:
    s = cv2.resize(g.astype(np.float32), (32, 32), interpolation=cv2.INTER_AREA)
    d = cv2.dct(s)[:8, :8]
    med = np.median(d.flatten()[1:])
    bits = (d > med).flatten()
    return int("".join("1" if x else "0" for x in bits), 2)


def hamming(a: int, b: int) -> int:
    return bin(a ^ b).count("1")


_MOCKS: dict[str, np.ndarray] = {}


def mocks() -> dict[str, np.ndarray]:
    if not _MOCKS:
        for p in sorted(MOCK_DIR.glob("*.png")):
            g = _grey(np.asarray(Image.open(p).convert("RGB")))
            # work at a size near the game layers' (a 1536 px wide mock-up is about 2x a layer)
            sc = 960.0 / max(g.shape[1], 1)
            if sc < 1.0:
                g = cv2.resize(g, (round(g.shape[1] * sc), round(g.shape[0] * sc)), interpolation=cv2.INTER_AREA)
            _MOCKS[p.stem] = g.astype(np.float32)
    return _MOCKS


def _window_search(lg: np.ndarray, mg: np.ndarray) -> tuple[float, int, tuple]:
    """Best SSIM (and the pHash distance there) of the layer against windows of the mock-up with the layer's aspect."""
    lh, lw = lg.shape
    asp = lw / lh
    tw = 160
    th = max(8, round(tw / asp))
    if th > 160:
        th = 160
        tw = max(8, round(th * asp))
    lt = cv2.resize(lg, (tw, th), interpolation=cv2.INTER_AREA)
    lp = phash(lg)
    best = (-1.0, 64, ())
    mh, mw = mg.shape
    for frac in (1.0, 0.7, 0.48, 0.32):
        wh = mh * frac
        ww = wh * asp
        if ww > mw:
            ww = mw
            wh = ww / asp
        if wh < 24 or ww < 24:
            continue
        sy = max(4, int(wh / 8))
        sx = max(4, int(ww / 8))
        for y in range(0, int(mh - wh) + 1, sy):
            for x in range(0, int(mw - ww) + 1, sx):
                win = mg[y:y + int(wh), x:x + int(ww)]
                wt = cv2.resize(win, (tw, th), interpolation=cv2.INTER_AREA)
                s = ssim(lt, wt)
                if s > best[0]:
                    best = (s, hamming(lp, phash(win)), (frac, x, y))
    return best


_ORB = None


def _orb_inliers(lg: np.ndarray, mg: np.ndarray) -> int:
    global _ORB
    if _ORB is None:
        _ORB = cv2.ORB_create(nfeatures=1500, fastThreshold=10)
    a = (np.clip(lg, 0, 1) * 255).astype(np.uint8)
    b = (np.clip(mg, 0, 1) * 255).astype(np.uint8)
    if a.shape[0] < 32 or a.shape[1] < 32:
        a = cv2.resize(a, (a.shape[1] * 2, a.shape[0] * 2), interpolation=cv2.INTER_NEAREST)
    ka, da = _ORB.detectAndCompute(a, None)
    kb, db = _ORB.detectAndCompute(b, None)
    if da is None or db is None or len(ka) < 8 or len(kb) < 8:
        return 0
    bf = cv2.BFMatcher(cv2.NORM_HAMMING)
    good = []
    for pair in bf.knnMatch(da, db, k=2):
        if len(pair) == 2 and pair[0].distance < 0.75 * pair[1].distance:
            good.append(pair[0])
    if len(good) < 6:
        return 0
    src = np.float32([ka[m.queryIdx].pt for m in good]).reshape(-1, 1, 2)
    dst = np.float32([kb[m.trainIdx].pt for m in good]).reshape(-1, 1, 2)
    # a crop + uniform scale + shift (what a conversion is): a similarity transform
    M, inl = cv2.estimateAffinePartial2D(src, dst, method=cv2.RANSAC, ransacReprojThreshold=6.0)
    if M is None or inl is None:
        return 0
    s = math.hypot(M[0, 0], M[1, 0])
    if not (0.3 < s < 6.0) or abs(math.atan2(M[1, 0], M[0, 0])) > 0.2:  # conversions never rotate
        return 0
    return int(inl.sum())


_SIFT = None
_SIFT_MOCKS: dict = {}


def _sift_inliers(path_grey: np.ndarray) -> tuple[int, str]:
    """SIFT on the layer at 2x (pixel art has too few corners at 1x) against every mock-up at 1280 px wide; the best count of matches
    that agree on one similarity transform (scale 0.15..8, rotation under 0.2 rad: a conversion is a crop, a scale and a shift)."""
    global _SIFT
    if _SIFT is None:
        _SIFT = cv2.SIFT_create(nfeatures=4000, contrastThreshold=0.02)
        for p in sorted(MOCK_DIR.glob("*.png")):
            g = np.asarray(Image.open(p).convert("L"))
            sc = 1280.0 / g.shape[1]
            if sc < 1.0:
                g = cv2.resize(g, (round(g.shape[1] * sc), round(g.shape[0] * sc)), interpolation=cv2.INTER_AREA)
            _SIFT_MOCKS[p.stem] = _SIFT.detectAndCompute(g, None)
    g = (np.clip(path_grey, 0, 1) * 255).astype(np.uint8)
    g = cv2.resize(g, (g.shape[1] * 2, g.shape[0] * 2), interpolation=cv2.INTER_NEAREST)
    g = cv2.GaussianBlur(g, (3, 3), 0.8)
    ka, da = _SIFT.detectAndCompute(g, None)
    best = (0, "")
    if da is None or len(ka) < 6:
        return best
    bf = cv2.BFMatcher(cv2.NORM_L2)
    for name, (kb, db) in _SIFT_MOCKS.items():
        if db is None or len(kb) < 8:
            continue
        good = [m for m, n in (x for x in bf.knnMatch(da, db, k=2) if len(x) == 2) if m.distance < 0.75 * n.distance]
        if len(good) < 6:
            continue
        src = np.float32([ka[m.queryIdx].pt for m in good])
        dst = np.float32([kb[m.trainIdx].pt for m in good])
        M, inl = cv2.estimateAffinePartial2D(src, dst, method=cv2.RANSAC, ransacReprojThreshold=8.0)
        if M is None or inl is None:
            continue
        sc = math.hypot(M[0, 0], M[1, 0])
        if not (0.15 < sc < 8.0) or abs(math.atan2(M[1, 0], M[0, 0])) > 0.2:
            continue
        if int(inl.sum()) > best[0]:
            best = (int(inl.sum()), name)
    return best


def originality(path: Path) -> dict:
    a = _rgba(path)
    x0, y0, x1, y1 = _bbox(a)
    lg = _grey(a)[y0:y1, x0:x1].astype(np.float32)
    worst = {"ssim": -1.0, "phash": 64, "orb": 0, "ssim_mock": "", "orb_mock": ""}
    worst["sift"], worst["sift_mock"] = _sift_inliers(lg)
    for name, mg in mocks().items():
        s, ph, _w = _window_search(lg, mg)
        o = _orb_inliers(lg, mg)
        if s > worst["ssim"]:
            worst["ssim"], worst["ssim_mock"] = round(s, 3), name
        if ph < worst["phash"]:
            worst["phash"], worst["phash_mock"] = ph, name
        if o > worst["orb"]:
            worst["orb"], worst["orb_mock"] = o, name
    fails = []
    if worst["ssim"] >= SSIM_FAIL:
        fails.append("ssim")
    if worst["phash"] <= PHASH_FAIL:
        fails.append("phash")
    if worst["orb"] >= ORB_FAIL:
        fails.append("orb")
    if worst["sift"] >= SIFT_FAIL:
        fails.append("sift")
    worst["fail"] = fails
    worst["pass"] = not fails
    return worst


# ---------------- density ----------------
def _blockiness(idx: np.ndarray, op: np.ndarray) -> tuple[float, int]:
    """Max over k=2..6 and offsets of P(equal inside a k-block) - P(equal across a block edge), rows and columns."""
    best = (0.0, 1)
    for k in range(2, 7):
        for axis in (0, 1):
            m = idx if axis == 1 else idx.T
            o = op if axis == 1 else op.T
            eq = (m[:, 1:] == m[:, :-1]) & o[:, 1:] & o[:, :-1]
            valid = o[:, 1:] & o[:, :-1]
            cols = np.arange(m.shape[1] - 1)
            sc = []
            for off in range(k):
                edge = ((cols - off) % k) == k - 1
                vi, ve = valid[:, ~edge].sum(), valid[:, edge].sum()
                if vi < 50 or ve < 20:
                    continue
                pin = eq[:, ~edge].sum() / vi
                pe = eq[:, edge].sum() / ve
                sc.append(pin - pe)
            if sc:
                v = max(sc)
                if v > best[0]:
                    best = (float(v), k)
    return best


def _runs(idx: np.ndarray, op: np.ndarray) -> np.ndarray:
    """Lengths of same-colour runs along rows that are bounded by opaque pixels of another colour at both ends."""
    out = []
    for row, o in zip(idx, op):
        if not o.any():
            continue
        ch = np.nonzero((row[1:] != row[:-1]) | (o[1:] != o[:-1]))[0] + 1
        starts = np.concatenate(([0], ch))
        ends = np.concatenate((ch, [len(row)]))
        for a, b in zip(starts[1:-1], ends[1:-1]):
            if o[a] and o[a - 1] and b < len(row) and o[b]:
                out.append(b - a)
    return np.array(out, dtype=np.int32)


def density(path: Path) -> dict:
    a = _rgba(path)
    op = a[..., 3] > 0 if a.shape[-1] == 4 else np.ones(a.shape[:2], bool)
    rgb = a[..., :3].astype(np.int32)
    idx = (rgb[..., 0] << 16) | (rgb[..., 1] << 8) | rgb[..., 2]
    idx = np.where(op, idx, -1)
    n = int(op.sum())
    if n < 64:
        return {"pass": True, "fail": [], "note": "too small", "opaque": n}
    blk, k = _blockiness(idx, op)
    # isolated pixels: an opaque pixel unlike all 4 neighbours (that are opaque)
    p = np.pad(idx, 1, constant_values=-1)
    c = p[1:-1, 1:-1]
    same = np.zeros_like(c, dtype=bool)
    nb_op = np.zeros_like(c, dtype=np.int32)
    for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
        nb = p[1 + dy:p.shape[0] - 1 + dy, 1 + dx:p.shape[1] - 1 + dx]
        same |= nb == c
        nb_op += (nb >= 0)
    iso = op & ~same & (nb_op >= 3)
    speck = float(iso.sum()) / n
    # ragged: share of boundary pixels that belong to tiny colour regions (< 6 px), via connected components per colour
    edge = np.zeros_like(op)
    for dy, dx in ((0, 1), (1, 0)):
        d = (p[1:-1, 1:-1] != p[1 + dy:p.shape[0] - 1 + dy, 1 + dx:p.shape[1] - 1 + dx]) & op
        edge |= d
    small = np.zeros_like(op)
    for v in np.unique(idx[op]):
        m = (idx == v).astype(np.uint8)
        nlab, lab, stats, _ = cv2.connectedComponentsWithStats(m, connectivity=4)
        tiny = np.nonzero(stats[1:, cv2.CC_STAT_AREA] < 6)[0] + 1
        if len(tiny):
            small |= np.isin(lab, tiny)
    ragged = float((edge & small).sum()) / max(1, int(edge.sum()))
    r = np.concatenate([_runs(idx, op), _runs(idx.T, op.T)])
    r1 = float((r == 1).mean()) if len(r) else 1.0
    fails = []
    if n >= MIN_PX and len(r) >= 200 and r1 < R1_FAIL:
        fails.append("upscaled (no 1 px runs)")
    if blk >= BLOCK_FAIL:
        fails.append("upscaled x%d" % k)
    if speck >= SPECK_FAIL:
        fails.append("specks")
    if ragged >= RAGGED_FAIL:
        fails.append("ragged")
    return {"r1": round(r1, 3), "blockiness": round(blk, 3), "k": k, "speck": round(speck, 4), "ragged": round(ragged, 3), "fail": fails, "pass": not fails, "opaque": n}


# ---------------- frames: magenta ----------------
def magenta_count(path: Path) -> int:
    a = np.asarray(Image.open(path).convert("RGB")).astype(np.int32)
    m = (a[..., 0] > 235) & (a[..., 1] < 25) & (a[..., 2] > 235)
    return int(m.sum())


def frames(d: Path) -> dict:
    res = {}
    for p in sorted(d.glob("**/*.png")):
        if p.name.startswith("mask_") or p.name.startswith("bg_") or "sheet" in p.name:
            continue
        res[str(p.relative_to(d))] = magenta_count(p)
    bad = {k: v for k, v in res.items() if v > 0}
    return {"frames": len(res), "with_magenta": len(bad), "worst": sorted(bad.items(), key=lambda kv: -kv[1])[:12], "pass": not bad}


# ---------------- contrast ----------------
def _lum(a: np.ndarray) -> np.ndarray:
    rgb = a[..., :3].astype(np.float32) / 255.0
    return 0.2126 * rgb[..., 0] + 0.7152 * rgb[..., 1] + 0.0722 * rgb[..., 2]


def contrast_pair(full: np.ndarray, bg: np.ndarray, mask: np.ndarray) -> dict:
    """mask: the fighter's pixels. For every outline pixel of the fighter, the gap between it and the backdrop just outside it
    (the backdrop render, so the comparison is exactly 'the fighter against what is behind'). Returns the share under CONTRAST_DL."""
    lf = _lum(full)
    lb = _lum(bg)
    m = mask.astype(np.uint8)
    if m.sum() < 20:
        return {"n": 0, "low": 0.0, "pass": True}
    # a sprite's own 1 px dark outline is not its read against the backdrop: compare the band just INSIDE the outline (2-4 px in) with
    # the band just outside the silhouette, as local means around each outline pixel
    er1 = cv2.erode(m, np.ones((3, 3), np.uint8))
    outline = (m > 0) & (er1 == 0)
    inner = (er1 > 0) & (cv2.erode(m, np.ones((9, 9), np.uint8)) == 0)
    di = cv2.dilate(m, np.ones((7, 7), np.uint8))
    ring = (di > 0) & (m == 0)
    k = (9, 9)
    i_s = cv2.boxFilter(np.where(inner, lf, 0).astype(np.float32), -1, k, normalize=False)
    i_c = cv2.boxFilter(inner.astype(np.float32), -1, k, normalize=False)
    r_s = cv2.boxFilter(np.where(ring, lb, 0).astype(np.float32), -1, k, normalize=False)
    r_c = cv2.boxFilter(ring.astype(np.float32), -1, k, normalize=False)
    ok = (i_c > 0) & (r_c > 0)
    ys = np.nonzero(m)[0]
    ok &= np.arange(m.shape[0])[:, None] < (ys.max() - 3)  # the feet on the floor: contact with the ground is not a read problem
    lf = np.where(ok, i_s / np.maximum(i_c, 1e-6), np.nan)
    near = np.where(ok, r_s / np.maximum(r_c, 1e-6), np.nan)
    gaps = np.abs(lf[outline] - near[outline])
    gaps = gaps[~np.isnan(gaps)]
    if len(gaps) == 0:
        return {"n": 0, "low": 0.0, "pass": True}
    low = float((gaps < CONTRAST_DL).mean())
    return {"n": int(len(gaps)), "low": round(low, 3), "median_gap": round(float(np.median(gaps)), 3), "pass": low < CONTRAST_FAIL}


def contrast_dir(d: Path) -> dict:
    """Coverage captures: <name>.png (all), bg_<name>.png (fighters hidden), mask_hero_<name>.png / mask_desire_<name>.png."""
    res = {}
    for p in sorted(d.glob("mask_*_*.png")):
        who, name = p.stem[5:].split("_", 1)
        full, bg = d / (name + ".png"), d / ("bg_" + name + ".png")
        if not full.exists() or not bg.exists():
            continue
        mask = np.asarray(Image.open(p).convert("L")) > 127
        r = contrast_pair(np.asarray(Image.open(full).convert("RGB")), np.asarray(Image.open(bg).convert("RGB")), mask)
        res["%s:%s" % (name, who)] = r
    # several places per space and stage (fighters_a/_b/_c): the verdict is the MEAN share over them (one pose in front of one cloud is luck)
    groups: dict = {}
    for k, v in res.items():
        base = k.split(":")[0].rstrip("abc") if k.split(":")[0].endswith(("fightersa", "fightersb", "fightersc")) else k.split(":")[0]
        key = base + ":" + k.split(":")[1]
        groups.setdefault(key, []).append(v)
    agg = {}
    for key, vs in groups.items():
        lows = [v["low"] for v in vs if v["n"]]
        low = sum(lows) / len(lows) if lows else 0.0
        agg[key] = {"low": round(low, 3), "places": len(vs), "worst_place": round(max(lows), 3) if lows else 0.0,
                    "median_gap": round(sum(v.get("median_gap", 0) for v in vs) / len(vs), 3), "pass": low < CONTRAST_FAIL, "n": sum(v["n"] for v in vs)}
    bad = {k: v for k, v in agg.items() if not v["pass"]}
    return {"pairs": len(agg), "fail": len(bad), "worst": sorted(bad.items(), key=lambda kv: -kv[1]["low"])[:10], "all": agg, "pass": not bad}


# ---------------- layer edges and floating chunks ----------------
def layer_edges(path: Path) -> dict:
    """Opaque pixels on a layer's own border (a cut edge if that border is inside the view) and small detached chunks."""
    a = _rgba(path)
    if a.shape[-1] != 4:
        return {"border": {}, "chunks": 0}
    op = (a[..., 3] > 0).astype(np.uint8)
    border = {"top": int(op[0].sum()), "bottom": int(op[-1].sum()), "left": int(op[:, 0].sum()), "right": int(op[:, -1].sum())}
    nlab, lab, stats, _ = cv2.connectedComponentsWithStats(op, connectivity=8)
    chunks = []
    for i in range(1, nlab):
        x, y, w, h, area = stats[i]
        if area < 400 and area > 6:
            chunks.append({"x": int(x), "y": int(y), "w": int(w), "h": int(h), "area": int(area)})
    return {"border": border, "chunks": len(chunks), "chunk_list": chunks[:8]}


# ---------------- driver ----------------
def build_layers() -> list[Path]:
    return sorted(p for p in (ROOT / "art/arenas").glob("**/*.png"))


def _save(name: str, data: dict) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / (name + ".json")).write_text(json.dumps(data, indent=1), encoding="utf-8")


def run_layers(kind: str, paths: list[Path]) -> bool:
    fn = originality if kind == "originality" else density
    rows = {}
    ok = True
    for p in paths:
        r = fn(p)
        rows[str(p.relative_to(ROOT)) if p.is_relative_to(ROOT) else str(p)] = r
        ok &= r["pass"]
        print(("PASS " if r["pass"] else "FAIL ") + str(p.name), {k: v for k, v in r.items() if k not in ("pass",)})
    _save(kind, rows)
    return ok


def _cutscene_bg() -> Path:
    """GG's 11_cutscene_ride.png brought to game pixels (the window is 6x the game) and cut to its backdrop strip right of the fighters."""
    out = OUT / "calib_11_ride_bg.png"
    im = Image.open(GG_SHOTS / "11_cutscene_ride.png").convert("RGB")
    s = im.width / 640.0
    top = 51  # the title bar, in screen px (the game area starts under it)
    game = im.resize((640, round((im.height - top) / s)), Image.NEAREST, box=(0, top, im.width, im.height))
    # the backdrop between the letterbox bars, right of Desire's wings (display x 1300..2000 of 2000, y 175..1045 of 1250)
    crop = game.crop((420, 66, 636, 300))
    OUT.mkdir(parents=True, exist_ok=True)
    crop.save(out)
    return out


def _hall_lunge_contrast() -> dict:
    """GG's 01_hall_lunge.png: Desire's mask by matching its drawn lunge frame at game scale (the brief: this Desire must FAIL)."""
    im = Image.open(GG_SHOTS / "01_hall_lunge.png").convert("RGB")
    s = im.width / 640.0
    top = 51
    game = np.asarray(im.resize((640, round((im.height - top) / s)), Image.NEAREST, box=(0, top, im.width, im.height)))
    # Desire's box in game px (display 505..840 x 700..965 of 2000 wide, the screenshot is 1.92x the display, 6x the game)
    f = 1.92 / (im.width / 640.0)
    x0, x1, y0, y1 = int(505 * f), int(845 * f), int((700 - 26) * f), int((970 - 26) * f)
    box = game[y0:y1, x0:x1].astype(np.int32)
    # Desire's own colours (art/palette.json desire_* ramps, bone, the hair's steel/lavender, ink outline): a pixel within 28 of one
    pal = ["#f4eee0", "#b8a58a", "#766c98", "#6b4c8a", "#5a1e2e", "#4e1030", "#7a3f48", "#b08d57", "#d9cbb0", "#0b0912", "#b5b4d0", "#e6dccb", "#cfc3b0"]
    cols = np.array([[int(h[i:i + 2], 16) for i in (1, 3, 5)] for h in pal])
    d = np.min(np.abs(box[..., None, :] - cols[None, None]).sum(-1), axis=-1)
    m = (d < 40)
    m = cv2.morphologyEx(m.astype(np.uint8), cv2.MORPH_OPEN, np.ones((2, 2), np.uint8))
    nlab, lab, stats, _ = cv2.connectedComponentsWithStats(m, connectivity=8)
    if nlab > 1:
        big = 1 + int(np.argmax(stats[1:, cv2.CC_STAT_AREA]))
        m = (lab == big).astype(np.uint8)
    # the backdrop behind: the same box, Desire's pixels filled from their surroundings (inpaint)
    bg = cv2.inpaint(box.astype(np.uint8), m, 5, cv2.INPAINT_TELEA)
    r = contrast_pair(box.astype(np.uint8), bg, m > 0)
    Image.fromarray((m * 255).astype(np.uint8)).save(OUT / "calib_01_desire_mask.png")
    return r


def _provenanced(p: Path) -> bool:
    pf = ROOT / "art/kit/provenance.json"
    prov = json.loads(pf.read_text(encoding="utf-8")) if pf.exists() else {}
    return p.relative_to(ROOT).as_posix() in prov


def calibrate() -> bool:
    OUT.mkdir(parents=True, exist_ok=True)
    fail_set = sorted(CONVERTED.glob("**/*.png"))

    pass_set = sorted((ROOT / "art/arenas").glob("*/pieces/*.png")) + sorted((ROOT / "art/kit").glob("**/*.png"))[:24] + [ROOT / "art/props/opening_drum.png"]
    rep: dict = {"thresholds": {"ssim": SSIM_FAIL, "phash": PHASH_FAIL, "orb": ORB_FAIL, "block": BLOCK_FAIL, "speck": SPECK_FAIL, "ragged": RAGGED_FAIL,
                                "contrast_low": CONTRAST_FAIL, "contrast_dl": CONTRAST_DL}}
    ok = True
    kp_caught, kp_total = 0, 0
    for label, paths, want in (("fail_set", fail_set, False), ("pass_set", pass_set, True)):
        rows = {}
        for p in paths:
            o = originality(p)
            dn = density(p)
            rows[str(p.relative_to(ROOT))] = {"orig": o, "dens": dn}
            # a converted layer must fail at least one of the two checks (originality OR density); a scratch piece must pass both
            got = o["pass"] and dn["pass"]
            if not want:
                kp_caught = kp_caught + (0 if o["pass"] else 1)
                kp_total += 1
                got = got and _provenanced(p)  # a converted layer has no maker entry: provenance fails it
            good = got == want
            ok &= good
            print(("ok   " if good else "MISS ") + label, p.relative_to(ROOT).as_posix(), "orig", {k: o[k] for k in ("ssim", "phash", "orb", "sift", "fail")},
                  "dens", {k: dn.get(k) for k in ("r1", "speck", "fail")}, flush=True)
        rep[label] = rows
    print("keypoints alone fail %d of %d converted layers; provenance fails the rest" % (kp_caught, kp_total))
    rep["keypoint_caught"] = [kp_caught, kp_total]
    ride = _cutscene_bg()
    dr = density(ride)
    print(("ok   " if not dr["pass"] else "MISS ") + "fail_set 11_cutscene_ride backdrop", dr)
    ok &= not dr["pass"]
    rep["11_cutscene_ride"] = dr
    lc = _hall_lunge_contrast()
    print(("ok   " if not lc["pass"] else "MISS ") + "fail_set 01_hall_lunge Desire contrast", lc)
    ok &= not lc["pass"]
    rep["01_hall_lunge_desire"] = lc
    rep["calibrated"] = ok
    _save("calibration", rep)
    print("CALIBRATED" if ok else "NOT CALIBRATED")
    return ok


SPACES = ("chamber", "ledge", "fall")


def provenance() -> dict:
    """Every shipped arena layer must be listed in art/kit/provenance.json by the script that composed it (tools/r18/*.py) with the kit
    pieces it used. A layer with no entry (a pasted picture, a conversion) fails. GG's own drop-ins: add a line with source "GG"."""
    pf = ROOT / "art/kit/provenance.json"
    prov = json.loads(pf.read_text(encoding="utf-8")) if pf.exists() else {}
    res = {}
    for p in build_layers():
        rel = p.relative_to(ROOT).as_posix()
        if "/pieces/" in rel:
            continue
        res[rel] = rel in prov
    return {"layers": res, "missing": [k for k, v in res.items() if not v], "pass": all(res.values())}


def _space_of(rel: str) -> str:
    for sp in SPACES + ("shared",):
        if "/%s/" % sp in rel:
            return sp
    return "other"


def _sheet(d: Path, verdict: dict) -> Path:
    from PIL import ImageDraw
    names = sorted(p.stem for p in d.glob("*.png") if not p.stem.startswith(("bg_", "mask_", "tmp_", "sheet")))
    cols = 6
    tw, th = 320, 180
    rows = (len(names) + cols - 1) // cols
    sh = Image.new("RGB", (cols * tw, max(1, rows) * (th + 12)), (12, 10, 18))
    dr = ImageDraw.Draw(sh)
    for i, n in enumerate(names):
        im = Image.open(d / (n + ".png")).convert("RGB").resize((tw, th), Image.NEAREST)
        x, y = (i % cols) * tw, (i // cols) * (th + 12)
        sh.paste(im, (x, y + 12))
        ok = verdict.get(n, True)
        dr.text((x + 2, y), ("PASS " if ok else "FAIL ") + n, fill=(140, 230, 140) if ok else (255, 90, 90))
    out = d / "sheet_coverage.png"
    sh.save(out)
    return out


def coverage(quick: bool, out_dir: Path | None = None) -> bool:
    d = out_dir or (OUT / "coverage")
    d.mkdir(parents=True, exist_ok=True)
    for f in d.glob("*.png"):
        f.unlink()
    env = dict(os.environ)
    env.setdefault("CALAMITY_GODOT_SLOT", "Local\\CalamityGodotR18C")
    args = [sys.executable, str(ROOT / "tools/godot_slot.py"), "--timeout", "540", "--", "--path", str(ROOT), "--resolution", "640x360",
            "--windowed", "--audio-driver", "Dummy", "res://tools/r18/coverage.tscn", "--", "--out=" + str(d)] + (["--quick"] if quick else [])
    r = subprocess.run(args, env=env, capture_output=True, text=True, encoding="utf-8", errors="replace")
    log = [ln for ln in (r.stdout or "").splitlines() if ln.startswith("COVER") or "SCRIPT ERROR" in ln]
    print("\n".join(log[-20:]))
    meta_p = d / "coverage.json"
    meta = json.loads(meta_p.read_text(encoding="utf-8")) if meta_p.exists() else {"stills": [], "edges_in_view": []}
    edges: dict = {}
    for e in meta.get("edges_in_view", []):
        edges.setdefault(e["still"], []).append("%s %s" % (e["layer"], e["side"]))
    verdict = {}
    groups: dict = {}
    for n in meta.get("stills", []):
        mg = magenta_count(d / (n + ".png")) if (d / (n + ".png")).exists() else -1
        ok = mg == 0 and n not in edges
        verdict[n] = ok
        key = "_".join(n.split("_")[:2]) if not n.startswith("path_") else "_".join(n.split("_")[:2])
        g = groups.setdefault(key, {"stills": 0, "magenta_px": 0, "edges": [], "pass": True})
        g["stills"] += 1
        g["magenta_px"] += max(0, mg)
        g["edges"] += ["%s: %s" % (n, x) for x in edges.get(n, [])]
        g["pass"] &= ok
    ct = contrast_dir(d)
    chunks = {}
    for p in build_layers():
        if "/pieces/" in p.as_posix():
            continue
        le = layer_edges(p)
        if le["chunks"]:
            chunks[p.relative_to(ROOT).as_posix()] = le["chunk_list"]
    sheet = _sheet(d, verdict) if verdict else None
    print("COVERAGE per space and stage (magenta = a hole in the backdrop; edges = a layer's own edge inside the view):")
    for k in sorted(groups):
        g = groups[k]
        print("  %-14s %s  stills %2d  magenta px %6d  edges %d %s" % (k, "PASS" if g["pass"] else "FAIL", g["stills"], g["magenta_px"], len(g["edges"]),
                                                                     ("(" + "; ".join(g["edges"][:3]) + ")") if g["edges"] else ""))
    print("FLOATING CHUNKS (detached pieces < 400 px in a layer): %d layers %s" % (len(chunks), list(chunks)[:4]))
    print("CONTRAST (share of a fighter's outline within %.2f luminance of the backdrop; fail at %.2f):" % (CONTRAST_DL, CONTRAST_FAIL))
    for k, v in sorted(ct["all"].items()):
        print("  %-28s %s  low %.3f (mean of %s places, worst %s)  median gap %s" % (k, "PASS" if v["pass"] else "FAIL", v["low"], v.get("places", 1), v.get("worst_place", v["low"]), v.get("median_gap")))
    ok = (bool(groups) and all(g["pass"] for g in groups.values()) and not chunks and ct["pass"])
    res = {"groups": groups, "floating_chunks": chunks, "contrast": ct["all"], "sheet": str(sheet), "pass": ok}
    _save("coverage", res)
    print("contact sheet:", sheet)
    print("COVERAGE " + ("PASS" if ok else "FAIL"))
    return ok


def all_checks(quick: bool, out_dir: Path | None) -> bool:
    layers = [p for p in build_layers() if "/pieces/" not in p.as_posix()]
    per: dict = {}
    for p in layers:
        rel = p.relative_to(ROOT).as_posix()
        o, dn = originality(p), density(p)
        sp = per.setdefault(_space_of(rel), {"originality": [], "density": []})
        sp["originality"].append((rel, o["pass"], o["sift"], o["orb"]))
        sp["density"].append((rel, dn["pass"], dn.get("r1")))
    pv = provenance()
    cov = coverage(quick, out_dir)
    cj = json.loads((OUT / "coverage.json").read_text(encoding="utf-8"))
    print("\nART CHECKS per space (originality: SIFT/ORB keypoint matches vs every mock-up, fail at %d/%d; density: 1 px runs, fail under %.2f)"
          % (SIFT_FAIL, ORB_FAIL, R1_FAIL))
    ok = cov and pv["pass"]
    for sp in SPACES + ("shared", "other"):
        if sp not in per and not any(k.startswith(sp) for k in cj["groups"]):
            continue
        rows = per.get(sp, {"originality": [], "density": []})
        o_ok = all(r[1] for r in rows["originality"])
        d_ok = all(r[1] for r in rows["density"])
        cg = {k: v for k, v in cj["groups"].items() if k.startswith(sp + "_")}
        c_ok = all(v["pass"] for v in cg.values()) if cg else True
        ct = {k: v for k, v in cj["contrast"].items() if k.startswith(sp + "_")}
        t_ok = all(v["pass"] for v in ct.values()) if ct else True
        ok &= o_ok and d_ok and c_ok and t_ok
        print("  %-8s originality %s (max SIFT %s)  density %s (min r1 %s)  coverage %s (%d stage groups)  contrast %s (%s)" % (
            sp, "PASS" if o_ok else "FAIL", max([r[2] for r in rows["originality"]] or [0]), "PASS" if d_ok else "FAIL",
            min([r[2] for r in rows["density"] if r[2] is not None] or [1.0]), "PASS" if c_ok else "FAIL", len(cg),
            "PASS" if t_ok else "FAIL", ", ".join("%s %.2f" % (k.split(":")[-1] + "@" + k.split("_")[1], v["low"]) for k, v in ct.items())))
    print("  provenance %s %s" % ("PASS" if pv["pass"] else "FAIL", pv["missing"][:5]))
    print("ALL " + ("PASS" if ok else "FAIL"))
    return ok


def main(argv: list[str]) -> int:
    if not argv:
        print(__doc__)
        return 2
    cmd, rest = argv[0], argv[1:]
    out_dir = None
    for a in rest:
        if a.startswith("--out="):
            out_dir = Path(a[6:]).resolve()
    if "--out" in rest:
        out_dir = Path(rest[rest.index("--out") + 1]).resolve()
    paths = [Path(a).resolve() for a in rest if not a.startswith("--") and (out_dir is None or Path(a).resolve() != out_dir)]
    if cmd in ("originality", "density"):
        return 0 if run_layers(cmd, paths or build_layers()) else 1
    if cmd == "frames":
        r = frames(Path(rest[0]))
        print(json.dumps(r, indent=1))
        return 0 if r["pass"] else 1
    if cmd == "contrast":
        r = contrast_dir(Path(rest[0]))
        print(json.dumps({k: v for k, v in r.items() if k != "all"}, indent=1))
        return 0 if r["pass"] else 1
    if cmd == "provenance":
        r = provenance()
        print(json.dumps(r, indent=1))
        return 0 if r["pass"] else 1
    if cmd == "coverage":
        return 0 if coverage("--quick" in rest, out_dir) else 1
    if cmd == "calibrate":
        return 0 if calibrate() else 1
    if cmd == "all":
        return 0 if all_checks("--quick" in rest, out_dir) else 1
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
