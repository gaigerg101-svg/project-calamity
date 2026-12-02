"""Run 42 A: a before | after sheet at 1x: python tools/r42a/pair_sheet.py <before_dir> <after_dir> <out.png> <name> [<name> ...]  (names = at_<x>_<y>; left = before, right = after, a magenta gutter)."""
import sys
from pathlib import Path

from PIL import Image


def main() -> int:
    b, a, out = Path(sys.argv[1]), Path(sys.argv[2]), Path(sys.argv[3])
    names = sys.argv[4:]
    rows = []
    for n in names:
        lb, la = b / (n + ".png"), a / (n + ".png")
        if lb.exists() and la.exists():
            rows.append((Image.open(lb).convert("RGB"), Image.open(la).convert("RGB")))
    sh = Image.new("RGB", (644 * 2, 364 * len(rows)), (255, 0, 255))
    for i, (l, r) in enumerate(rows):
        sh.paste(l, (0, i * 364))
        sh.paste(r, (644, i * 364))
    sh.save(out)
    print("pairs", len(rows), "->", out)
    return 0


if __name__ == "__main__":
    sys.exit(main())
