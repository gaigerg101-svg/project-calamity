#!/usr/bin/env python3
"""Run 20 lead (GG live R7): rebuild ONLY the Hall's near wall (art/arenas/chamber/s0/mid_near.png) with the new upper bays
(tools/r18/hall_rich.py, BAYS_R20). The far and mid_far layers are left as they are.

    python tools/r20/hall_upper.py
"""
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r18"))
import kit  # noqa: E402
import hall_rich  # noqa: E402

p = ROOT / "art/arenas/chamber/s0/mid_near.png"
cv = hall_rich.mid_near()
cv.save(p)
kit.record(p, "tools/r18/hall_rich.py (BAYS_R20) via tools/r20/hall_upper.py",
           ["pl20_tallbay_b", "pl20_bay_b", "pl_glass_tall", "pl_triforium", "pl_vault", "pl_rose128", "pl_books", "pl_pier", "pl_banner_red", "pl_candelabra", "kit.ashlar"])
print("wrote", p.relative_to(ROOT))
