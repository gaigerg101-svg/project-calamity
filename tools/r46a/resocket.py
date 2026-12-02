"""Recompute a clip's per-frame sockets from its strip as it is now (after a pixel fix like thin_strokes.py erase).
  python tools/r46a/resocket.py <clip> [<clip> ...]"""
import json, sys
from pathlib import Path
import numpy as np
from PIL import Image
sys.path.insert(0, str(Path(__file__).resolve().parent))
import make_clip as M  # noqa: E402
DIR = Path(__file__).resolve().parents[2] / "assets/bosses/rimefang_r46"
for c in sys.argv[1:]:
    d = json.loads((DIR / f"{c}.json").read_text())
    cw, ch = d["cell"]
    M.CELL = (cw, ch)
    a = np.array(Image.open(DIR / f"{c}.png").convert("RGBA"))
    d["sockets"] = [M.sockets_from_silhouette(a[:, i * cw:(i + 1) * cw]) for i in range(d["frames"])]
    (DIR / f"{c}.json").write_text(json.dumps(d, separators=(",", ":")))
    print(c, "sockets", len(d["sockets"]))
