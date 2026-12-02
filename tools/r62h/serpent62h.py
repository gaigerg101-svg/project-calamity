"""Run 62 lane H: the Rot Serpent's erupt strike (the trailer's big attack, ~0:26). Before: the breach's 22 ticks swapped strike_0 (the drawn maw)
and strike_1 (the maw with the wind-up's smear) every 6 ticks: a flicker. Now one new drawing, strike_2 = the maw thrown back 8 deg at the top of the
breach (the same drawn maw, rigid, RotSprite: no new body drawing), appended as the sheet's LAST row (every other row keeps its index), so the
strike row is [strike_0, strike_1, strike_2]; the one R62H hunk in game/bosses/forest/rot_serpent.gd plays the breach as smear (strike_1, ticks
0-5) -> maw (strike_0, 6-13) -> thrown back (strike_2, 14-21). Every other use of the strike row reads indices 0 / 1 only (unchanged).
python tools/r62h/serpent62h.py   (writes assets/bosses/r36_serpent/r58_heads.png (untracked, the full sheet), then packs it: r58_heads_packed.png
+ data/bosses/r58_serpent_head.json, through serpent58's own bake and pack)"""
from __future__ import annotations

import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r58b"))
import serpent58 as S  # noqa: E402

THROW_DEG = 8.0
_orig = S.drawings


def drawings() -> list:
    ds = _orig()
    maw = dict(ds)["strike_0"]
    ds.append(("strike_2", S.rock(maw, THROW_DEG)))
    return ds


S.drawings = drawings

if __name__ == "__main__":
    S.main()
    S.pack()
