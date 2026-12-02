"""Run 50 R: Run 49's still-part check (tools/r49r/still_parts.py: a part whose world transform did not change between neighbouring drawings keeps
IDENTICAL pixels; target 0 changed) on Run 50's clips, with Run 50's rigs (leap50) loaded.
  python tools/r50r/still50.py gallop gallop_in skid coil"""
from __future__ import annotations

import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1] / "tools/r49r"))
sys.path.insert(0, str(HERE))
import clip49  # noqa: E402
import clip50  # noqa: E402
import still_parts  # noqa: E402
import tracks50  # noqa: E402


def main() -> int:
    clip49.load_rigs = clip50.load_rigs
    bad = 0
    for n in sys.argv[1:]:
        r = still_parts.check(tracks50.SPECS[n][0]())
        print(f"STILL {n}: {r['pairs']} pairs ({r['crossings']} crossings), {r['compared_px']} px of unchanged parts compared, {r['changed_px']} changed (target 0); "
              f"{100 * r['still_share']:.0f} % of visible pixels from an unchanged part")
        bad += 1 if r["changed_px"] else 0
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
