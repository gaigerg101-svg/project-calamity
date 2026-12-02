"""Run 48 M: a hop BEFORE (main's built extension) and AFTER (this worktree's segment folder) at 3x: the pinned r15 ends and every drawing between,
in sequence order, with each neighbour's pose step and the silhouette's top row.
  python tools/r48m/hopsheet.py <out.png> <phase>/<seg> [<phase>/<seg> ...]"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/r47f"))
sys.path.insert(0, str(Path(__file__).parent))
import inbetween as ib  # noqa: E402
from clip_check import Sheets  # noqa: E402
from hoppick import edges  # noqa: E402

MAIN = Path("C:/Users/gaige/calamity-demo-3/assets/bosses/desire_r47")


def chains(seg: str) -> tuple[list[np.ndarray], list[np.ndarray], str]:
    sd = ib.SRC / seg
    m = json.loads((sd / "seg.json").read_text(encoding="utf-8"))
    old = Sheets(MAIN)
    fr = np.array(Image.open(sd / "frames.png").convert("RGBA"))
    before, after = [], []
    for e in m["sequence"]:
        if "ref" in e:
            c = old.cell(int(e["ref"]))
            before.append(c)
            after.append(c)
        else:
            k = int(e["new"])
            nm = f"r47_{m['id']}_{k}"
            before.append(old.cell(old.names.index(nm)) if nm in old.names else np.zeros_like(fr[:, :160]))
            after.append(fr[:, k * 160:(k + 1) * 160])
    return before, after, f"{m['clip']} {m['id']}"


def main(argv: list[str]) -> int:
    out = Path(argv[1])
    rows = []
    for seg in argv[2:]:
        b, a, lab = chains(seg)
        rows += [("BEFORE " + lab, b), ("AFTER " + lab, a)]
    sc, w, h = 3, 160, 128
    ncol = max(len(r[1]) for r in rows)
    im = Image.new("RGBA", (ncol * w * sc, len(rows) * (h * sc + 14)), (38, 46, 74, 255))
    d = ImageDraw.Draw(im)
    for r, (lab, cells) in enumerate(rows):
        y0 = r * (h * sc + 14)
        for c, cell in enumerate(cells):
            im.alpha_composite(Image.fromarray(np.ascontiguousarray(cell)).resize((w * sc, h * sc), Image.NEAREST), (c * w * sc, y0 + 14))
            st = "" if c == 0 else f" step {ib.pose(cells[c - 1], cell):.2f}"
            d.text((c * w * sc + 3, y0 + 1), (lab + " | " if c == 0 else "") + f"top {edges(cell)[0]}{st}", fill=(255, 255, 255, 255))
    out.parent.mkdir(parents=True, exist_ok=True)
    im.convert("RGB").save(out)
    print(out)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
