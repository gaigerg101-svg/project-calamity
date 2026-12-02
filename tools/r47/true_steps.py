"""Run 47 lane A: the neighbour differences (%, the meter's own number) of a TRUE-form clip's played sequence. python tools/r47/true_steps.py --ext=DIR clip [clip ...]"""
from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import true_meter as TM  # noqa: E402

sys.path.insert(0, str(TM.ROOT / "tools/r46"))
import fluid_meter as fm  # noqa: E402


def main(argv: list[str]) -> int:
    o = dict(a[2:].split("=", 1) for a in argv[1:] if a.startswith("--") and "=" in a)
    pos = [a for a in argv[1:] if not a.startswith("--")]
    ext = Path(o["ext"]) if "ext" in o else None
    if ext is not None and not ext.is_absolute():
        ext = TM.ROOT / ext
    sh = TM.Sheets(ext)
    maps = sh.maps()
    for c in pos:
        m = [int(v) for v in maps[c]["tick_to_frame"]]
        seq, holds = TM.rle(m)
        out = []
        for i in range(len(seq) - 1):
            out.append(f"{seq[i]}>{seq[i + 1]}:{fm._diff(sh.cell(seq[i]), sh.cell(seq[i + 1])):.1f}")
        print(c, " ".join(out))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
