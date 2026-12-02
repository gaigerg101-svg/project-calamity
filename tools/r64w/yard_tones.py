#!/usr/bin/env python3
"""Run 64 W (P2, GG 2 Dec 07:56: "quickly remove statue from tutorial that random tree at the start and anything else that contrast too heavy").

Measures every yard landmark against its own room's back walls (art/arenas/yard63/place63.json): CIELAB lightness L* (0 black .. 100 white) of the
opaque pixels, darkest 2 % (p2) and palest 2 % (p98), and the share of the landmark's pixels outside the walls' own [min, max]. A landmark is OUT
when its p2 is more than TOL L* under the walls' darkest tone or its p98 more than TOL over the walls' palest (both get the same set tint in game, so
the raw files compare like for like). Reads the placed landmarks AND the ones Run 64 un-placed ("_r64w_unplaced"), so the table shows before and after.

Run:  python tools/r64w/yard_tones.py [--json out.json]
Prints one line per landmark and `R64W TONES placed=<n> placed_out=<n> unplaced=<n>`; exit 1 when a PLACED landmark is OUT.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
PLACE = ROOT / "art/arenas/yard63/place63.json"
KIT_DIR = ROOT / "assets/world/tutorial58"
TOL = 5.0  # L* units: a just-visible step


def res(p: str) -> Path:
    return ROOT / p[len("res://"):] if p.startswith("res://") else KIT_DIR / p


def lstar(path: Path) -> np.ndarray:
    a = np.asarray(Image.open(path).convert("RGBA")).astype(np.float64)
    m = a[..., 3] > 0
    c = a[..., :3][m] / 255.0
    lin = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    y = lin @ np.array([0.2126, 0.7152, 0.0722])
    return np.where(y > 216 / 24389, 116 * np.cbrt(y) - 16, y * 24389 / 27)


def main() -> int:
    d = json.loads(PLACE.read_text(encoding="utf-8"))
    unplaced = d.get("_r64w_unplaced", {})
    rows = []
    for rid, rc in d["rooms"].items():
        walls = [p for p in rc.get("pieces", []) if not str(p["name"]).startswith("lm_")]
        wl = np.concatenate([lstar(res(p["png"])) for p in walls]) if walls else np.array([0.0, 100.0])
        wmin, wmax = float(wl.min()), float(wl.max())
        lms = [(p, "placed") for p in rc.get("pieces", []) if str(p["name"]).startswith("lm_")]
        lms += [(p, "unplaced") for p in unplaced.get(rid, [])]
        for p, state in lms:
            L = lstar(res(p["png"]))
            p2, p50, p98 = (float(np.percentile(L, q)) for q in (2, 50, 98))
            dark = float((L < wmin).mean())
            pale = float((L > wmax).mean())
            out = p2 < wmin - TOL or p98 > wmax + TOL
            rows.append({"room": rid, "landmark": p["name"], "png": p["png"], "state": state, "wall_min": round(wmin, 1), "wall_max": round(wmax, 1),
                         "min": round(float(L.min()), 1), "p2": round(p2, 1), "p50": round(p50, 1), "p98": round(p98, 1), "max": round(float(L.max()), 1),
                         "darker_share": round(dark, 3), "paler_share": round(pale, 3), "verdict": "OUT" if out else "in"})
    print("%-11s %-13s %-9s %-13s %-28s %-9s %s" % ("room", "landmark", "state", "wall L* min-max", "landmark L* min/p2/p50/p98/max", "out share", "verdict"))
    for r in rows:
        print("%-11s %-13s %-9s %5.1f - %5.1f   %5.1f/%5.1f/%5.1f/%5.1f/%5.1f    %4.0f%% dk %3.0f%% pl  %s" % (
            r["room"], r["landmark"], r["state"], r["wall_min"], r["wall_max"], r["min"], r["p2"], r["p50"], r["p98"], r["max"],
            100 * r["darker_share"], 100 * r["paler_share"], r["verdict"]))
    placed = [r for r in rows if r["state"] == "placed"]
    bad = [r for r in placed if r["verdict"] == "OUT"]
    print("R64W TONES placed=%d placed_out=%d unplaced=%d (tol %.0f L*)" % (len(placed), len(bad), len(rows) - len(placed), TOL))
    if "--json" in sys.argv:
        Path(sys.argv[sys.argv.index("--json") + 1]).write_text(json.dumps(rows, indent=1), encoding="utf-8")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
