#!/usr/bin/env python3
"""Run 53 lane V: score band-probe stills (tools/r53v/band_probe.gd --solo=1) against VISUAL.md / ANSWERS 2 (V).
  python tools/r53v/look_score.py <dir> [--json=<out.json>]
For every <tag>_<x>_<y> group in <dir> with solo stills it prints one line per band and one summary line:
  band  mean luma (Rec.601, 0-255) and mean saturation of the band's own pixels (pixels that differ from the air still), its luma spread (std)
  falloff  each band further back lighter than the next nearer one by >= STEP luma (far > mid > near), and less saturated (cooler / greyer)
  calm  the luma std of the background (all bands, no play layer) in the fighters' rows (y 170-300), lower = calmer
  pop   |mean luma of the play layer's own pixels - the background's mean luma in the same pixels| in the fighters' rows (the play layer reads off the background)
  layers  the band kinds that draw anything on this screen
The HUD corner (x < 170, y < 46) is ignored everywhere.
"""
import json
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image

STEP = 6.0
BANDS = ["sky", "far", "mid", "near"]
ROWS = (170, 300)


def load(p: Path) -> np.ndarray:
    return np.asarray(Image.open(p).convert("RGB")).astype(np.float32)


def luma(a: np.ndarray) -> np.ndarray:
    return a[..., 0] * 0.299 + a[..., 1] * 0.587 + a[..., 2] * 0.114


def sat(a: np.ndarray) -> np.ndarray:
    mx = a.max(axis=-1)
    mn = a.min(axis=-1)
    return np.where(mx > 0, (mx - mn) / np.maximum(mx, 1e-6), 0.0)


def hud_mask(shape) -> np.ndarray:
    m = np.ones(shape[:2], dtype=bool)
    m[:46, :170] = False
    return m


def score(d: Path) -> list[dict]:
    groups = sorted({re.sub(r"_(full|air|sky|far|mid|near|bg)\.png$", "", p.name) for p in d.glob("*_air.png")})
    out = []
    for g in groups:
        air = load(d / f"{g}_air.png")
        keep = hud_mask(air.shape)
        rec = {"group": g, "bands": {}}
        for b in BANDS:
            p = d / f"{g}_{b}.png"
            if not p.exists():
                continue
            im = load(p)
            m = (np.abs(im - air).sum(axis=-1) > 3) & keep
            n = int(m.sum())
            if n < 200:
                continue
            L = luma(im)[m]
            S = sat(im)[m]
            rec["bands"][b] = {"px": n, "luma": round(float(L.mean()), 1), "std": round(float(L.std()), 1), "sat": round(float(S.mean()), 3)}
        bg = d / f"{g}_bg.png"
        full = d / f"{g}_full.png"
        if bg.exists():
            B = load(bg)
            y0, y1 = ROWS
            rec["calm"] = round(float(luma(B[y0:y1])[keep[y0:y1]].std()), 1)
            if full.exists():
                F = load(full)
                pm = (np.abs(F - B).sum(axis=-1) > 12) & keep
                pm[:y0] = False
                pm[y1:] = False
                if pm.sum() > 200:
                    rec["pop"] = round(float(abs(luma(F)[pm].mean() - luma(B)[pm].mean())), 1)
                    rec["play_px"] = int(pm.sum())
        order = [b for b in ["far", "mid", "near"] if b in rec["bands"]]
        fails = []
        for a, b in zip(order, order[1:]):
            if rec["bands"][a]["luma"] < rec["bands"][b]["luma"] + STEP:
                fails.append(f"{a}<={b}+{STEP:g}")
        rec["falloff_ok"] = not fails
        rec["falloff_fails"] = fails
        rec["layers"] = [b for b in BANDS if b in rec["bands"]]
        out.append(rec)
    return out


def main() -> None:
    d = Path(sys.argv[1])
    js = next((a.split("=", 1)[1] for a in sys.argv[2:] if a.startswith("--json=")), "")
    recs = score(d)
    for r in recs:
        bs = "  ".join(f"{b}:L{v['luma']:.0f}/s{v['sat']:.2f}/sd{v['std']:.0f}" for b, v in r["bands"].items())
        print(f"{r['group']:28s} layers={len(r['layers'])} {bs}  calm={r.get('calm', '-')} pop={r.get('pop', '-')} falloff={'OK' if r['falloff_ok'] else 'FAIL ' + ','.join(r['falloff_fails'])}")
    if js:
        Path(js).write_text(json.dumps(recs, indent=1), encoding="utf-8", newline="\n")


if __name__ == "__main__":
    main()
