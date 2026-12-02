"""Run 48 M: a 3x sheet of atlas drawings in a given order, each labelled with its index, name and hold, plus each neighbour's meter step.
  python tools/r48m/strip3x.py <out.png> <idx[:hold]>,<idx[:hold]>,...  [--ext=DIR] [--cols=8] [--clip=<name> uses the built clip's runs] [--x1=<out1x.png>]"""
from __future__ import annotations
import sys
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/r47f"))
sys.path.insert(0, str(ROOT / "tools/r46"))
import numpy as np  # noqa: E402
import fluid_meter as fm  # noqa: E402
from clip_check import Sheets, rle  # noqa: E402


def sheet(sh: Sheets, seq: list[int], holds: list[int], out: Path, cols: int = 8, sc: int = 3) -> None:
    w, h = 160, 128
    rows = (len(seq) + cols - 1) // cols
    im = Image.new("RGBA", (cols * w * sc, rows * (h * sc + 28)), (38, 46, 74, 255))
    d = ImageDraw.Draw(im)
    for i, idx in enumerate(seq):
        x, y = (i % cols) * w * sc, (i // cols) * (h * sc + 28)
        im.alpha_composite(Image.fromarray(sh.cell(idx)).resize((w * sc, h * sc), Image.NEAREST), (x, y + 28))
        step = "" if i == 0 else " step %.0f%%" % fm._diff(sh.cell(seq[i - 1]), sh.cell(idx))
        d.text((x + 3, y + 1), "#%d [%d] x%d%s" % (i, idx, holds[i], step), fill=(255, 255, 255, 255))
        d.text((x + 3, y + 13), str(sh.names[idx])[:40], fill=(190, 200, 230, 255))
    out.parent.mkdir(parents=True, exist_ok=True)
    im.convert("RGB").save(out)


def strip1x(sh: Sheets, seq: list[int], holds: list[int], out: Path) -> None:
    """The 1x moving strip: one cell per TICK (each drawing repeated for its hold), left to right, on the game's dark backdrop."""
    ticks = [i for i, hh in zip(seq, holds) for _ in range(hh)]
    im = Image.new("RGBA", (160 * len(ticks), 128), (38, 46, 74, 255))
    for t, idx in enumerate(ticks):
        im.alpha_composite(Image.fromarray(sh.cell(idx)), (160 * t, 0))
    out.parent.mkdir(parents=True, exist_ok=True)
    im.convert("RGB").save(out)


def main(argv: list[str]) -> int:
    args = dict(a[2:].split("=", 1) for a in argv[1:] if a.startswith("--") and "=" in a)
    pos = [a for a in argv[1:] if not a.startswith("--")]
    sh = Sheets(Path(args.get("ext", str(ROOT / "assets/bosses/desire_r47"))))
    if args.get("clip"):
        seq, holds = rle([int(v) for v in sh.ext["animations"][args["clip"]]["tick_to_frame"]])
    else:
        seq, holds = [], []
        for tok in pos[1].split(","):
            i, _, hh = tok.partition(":")
            seq.append(int(i))
            holds.append(int(hh or 1))
    sheet(sh, seq, holds, Path(pos[0]), int(args.get("cols", "8")))
    if args.get("x1"):
        strip1x(sh, seq, holds, Path(args["x1"]))
    print(pos[0], len(seq), "drawings", sum(holds), "ticks")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
