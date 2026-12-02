"""Run 48 M reserve: the leopard's (Rimefang) clip strips, per neighbour pair: pose step (1 - IoU), the meter %, the holds.
python tools/r48m/leopard_steps.py <clip> [--dir=assets/bosses/rimefang_r46]"""
import json, sys
from pathlib import Path
import numpy as np
from PIL import Image
ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/r46"))
sys.path.insert(0, str(Path(__file__).parent))
import fluid_meter as fm  # noqa: E402
from inbetween import pose  # noqa: E402


def cells(d: Path, clip: str):
    j = json.loads((d / f"{clip}.json").read_text(encoding="utf-8"))
    im = np.array(Image.open(d / f"{clip}.png").convert("RGBA"))
    cw, ch = j["cell"]
    n = int(j["frames"])
    cols = im.shape[1] // cw
    return j, [im[(i // cols) * ch:(i // cols + 1) * ch, (i % cols) * cw:(i % cols + 1) * cw] for i in range(n)]


def main(argv):
    args = dict(a[2:].split("=", 1) for a in argv[1:] if a.startswith("--") and "=" in a)
    d = ROOT / args.get("dir", "assets/bosses/rimefang_r46")
    for clip in [a for a in argv[1:] if not a.startswith("--")]:
        j, cs = cells(d, clip)
        h = j["holds"]
        print(f"{clip}: {len(cs)} frames, {sum(h)} ticks, events {j.get('events')}")
        for i in range(len(cs) - 1):
            p = pose(cs[i], cs[i + 1])
            flag = "  <==" if p >= 0.3 else ""
            print(f"  {i:2d}->{i + 1:2d} holds {h[i]},{h[i + 1]} pose {p:.2f} meter {fm._diff(cs[i], cs[i + 1]):.0f}%{flag}")


if __name__ == "__main__":
    main(sys.argv)
