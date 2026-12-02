"""Run 47 lane M: contact sheet of a take's raw frames (or cleaned ones).
  python tools/r47m/take_sheet.py <take> [--scale=2] [--cols=7] [--clean=1] [--out=path.png]"""
from __future__ import annotations
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).parent))
import atlas
import cleanm

ROOT = atlas.ROOT


def frames_of(take: str, phase: str = "fall") -> list[Path]:
    d = ROOT / "assets/wip/r47m/takes" / take
    fs = sorted(d.glob("f*.png"), key=lambda p: int(p.stem[1:]))
    return fs


def main() -> None:
    take = sys.argv[1]
    o = dict(a[2:].split("=", 1) for a in sys.argv[2:] if a.startswith("--"))
    phase = o.get("phase", "fall")
    sc = int(o.get("scale", 2))
    cols = int(o.get("cols", 7))
    fs = frames_of(take, phase)
    ims = [Image.open(f).convert("RGBA") for f in fs]
    if o.get("clean") == "1":
        ims = [Image.fromarray(cleanm.clean(i)) for i in ims]
    w, h = ims[0].size
    rows = (len(ims) + cols - 1) // cols
    sh = Image.new("RGBA", (cols * w * sc, rows * (h * sc + 14)), (38, 46, 74, 255))
    d = ImageDraw.Draw(sh)
    for i, im in enumerate(ims):
        x, y = (i % cols) * w * sc, (i // cols) * (h * sc + 14)
        sh.alpha_composite(im.resize((w * sc, h * sc), Image.NEAREST), (x, y + 14))
        d.text((x + 3, y + 1), f"{take} f{i}", fill=(255, 255, 255, 255))
    out = Path(o.get("out", str(ROOT / "proofs/r47/m" / f"{take}{'_c' if o.get('clean') == '1' else ''}.png")))
    out.parent.mkdir(parents=True, exist_ok=True)
    sh.convert("RGB").save(out)
    print(out, len(ims), "frames", ims[0].size)


if __name__ == "__main__":
    main()
