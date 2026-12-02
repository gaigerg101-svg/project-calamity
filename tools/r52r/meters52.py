"""Run 52 R: Run 50's meters (spacing, slide, still-part) on the far-leg rig: python tools/r52r/meters52.py <spacing|slide|still> <that tool's own arguments>
  python tools/r52r/meters52.py spacing --r50 gallop
  python tools/r52r/meters52.py slide --r50 gallop --speed 6.5 --by distance
  python tools/r52r/meters52.py still gallop"""
from __future__ import annotations

import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
for sub in ("tools/r49r", "tools/r50r", "tools/r51r", "tools/r52r"):
    sys.path.insert(0, str(ROOT / sub))
import gallop52  # noqa: E402

gallop52.use_rig52()


def main() -> None:
    tool = sys.argv[1]
    sys.argv = [tool] + sys.argv[2:]
    mod = {"spacing": "spacing", "slide": "slide", "still": "still50"}[tool]
    m = __import__(mod)
    m.main()


if __name__ == "__main__":
    main()
