#!/usr/bin/env python3
"""Run 20 B: before/after sheet for the replaced and fixed attacks: Run 19's gallery 6-frame sheet (top) over this run's (bottom), labelled.
  python tools/r19/gallery_before_after.py --out proofs/r20/b/before_after"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
PAIRS = [  # (phase, before move (Run 19), after move (Run 20))
    (1, "wisps", "rings"), (1, "candles", "rays"), (1, "volley", "volley"), (1, "lances", "lances"),
    (2, "moths", "eruption"), (2, "rain", "walls"), (2, "rake", "rake"),
    (3, "spiral", "converge"),
]


def main() -> int:
    out = ROOT / sys.argv[sys.argv.index("--out") + 1]
    out.mkdir(parents=True, exist_ok=True)
    for ph, b, a in PAIRS:
        pb = ROOT / "proofs" / "r19" / "lane_a" / f"gallery_p{ph}" / f"{b}_full.png"
        pa = ROOT / "proofs" / "r20" / "b" / f"gallery_p{ph}" / f"{a}_full.png"
        if not pb.exists() or not pa.exists():
            print("missing", pb if not pb.exists() else pa)
            continue
        ib, ia = Image.open(pb).convert("RGB"), Image.open(pa).convert("RGB")
        w = max(ib.width, ia.width)
        sheet = Image.new("RGB", (w, ib.height + ia.height + 40), (16, 10, 20))
        dr = ImageDraw.Draw(sheet)
        dr.text((6, 4), f"BEFORE (Run 19): {b}", fill=(240, 230, 210))
        sheet.paste(ib, (0, 20))
        dr.text((6, ib.height + 24), f"AFTER (Run 20 B): {a}", fill=(240, 230, 210))
        sheet.paste(ia, (0, ib.height + 40))
        sheet.save(out / f"p{ph}_{b}_to_{a}.png")
        print("wrote", out / f"p{ph}_{b}_to_{a}.png")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
