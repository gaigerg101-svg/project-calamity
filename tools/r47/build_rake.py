"""Run 47 lane A (reserve): the leopard's rake with REAL in-betweens instead of a one-tick snap, into assets/bosses/rimefang_r47/ (rimefang_r46 stays untouched).

Run 46's rake went cocked paw -> lunged paw in ONE tick (the model painted a slash crescent / whip line over its in-betweens, which were cut). A new pixminimax take
(rake_t2: pinned on the cleaned cocked and lunged drawings, a "plain body movement" prompt) came back with no effects: its frames 1-3 are the paw swinging down and
forward. They are spliced into Run 46's own composite take (rake1_k2y) between its frames 9 and 11, cleaned by the same chain (tools/r46a/clean.py), each shown 1 tick.

  python tools/r47/build_rake.py            writes assets/bosses/rimefang_r47/rake1{,_red,_gold}.{png,json} and a meter table (no rotation scan) in proofs/r47/a/rake/
"""
from __future__ import annotations

import json
import shutil
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/r46a"))
sys.path.insert(0, str(ROOT / "tools/r45b"))
sys.path.insert(0, str(ROOT / "tools/r47"))
import build_clips as B  # noqa: E402

R46 = ROOT / "assets/bosses/rimefang_r46"
R47 = ROOT / "assets/bosses/rimefang_r47"
TK46 = R46 / "src/takes"
TK47 = R47 / "src/takes"
NEW = ROOT / "assets/wip/r47a/takes/rake_t2"
R = B.R

PIECES = [("rake1_k2", i) for i in range(0, 10)] + [("NEW", i) for i in (1, 2, 3)] + [("rake1_k2", 11), ("rake1_k2", 12)] + [("rake1_rec1", i) for i in range(1, 13)]


def compose() -> None:
    d = TK47 / "rake1_k2z"
    d.mkdir(parents=True, exist_ok=True)
    for old in d.glob("f*.png"):
        old.unlink()
    for k, (take, i) in enumerate(PIECES):
        src = NEW / f"f{i}.png" if take == "NEW" else TK46 / take / f"f{i}.png"
        shutil.copy(src, d / f"f{k}.png")
    (d / "pieces.json").write_text(json.dumps([f"{t}:{i}" for t, i in PIECES]))


def main() -> int:
    compose()
    B.TAKES = TK47
    B.PROOF = ROOT / "proofs/r47/a/rake"
    B.M.DEST = R47
    # composite: 0-9 the cocked tell, 10-12 the NEW in-betweens, 13 the lunged drawing (Run 46's snap), 14 its follow-up, 15-26 the recovery
    B.SPECS["rake1"] = {"take": "rake1_k2z", "h": 176, "kind": "motion", "segments": [(R(1, 12), 30, 16), (R(13, 14), 10, 10), (R(15, 26), 26, 26)],
                        "recock": (6, 9), "fast": [10, 11, 12, 13]}
    print("rake1", B.build("rake1", B.SPECS["rake1"]))
    # the tell variants: the same recolour as Run 46 (tools/r46a/variants.py), pointed at the new strip
    import recolour_clip as RC  # noqa: E402
    import subprocess
    a = np.array(Image.open(R47 / "rake1.png").convert("RGBA"))
    for tag in ("red", "gold"):
        img = RC.recolour(a, RC.RAMPS[tag])
        Image.fromarray(img).save(R47 / f"rake1_{tag}.png")
        subprocess.run([sys.executable, str(ROOT / "tools/r46a/snap_palette.py"), str(R47 / f"rake1_{tag}.png")], check=True, capture_output=True)
        shutil.copy(R47 / "rake1.json", R47 / f"rake1_{tag}.json")
    m = json.loads((R47 / "rake1.json").read_text())
    print("frames", m["frames"], "holds", m["holds"], "events", m["events"], "recock", m.get("recock"))
    return 0


if __name__ == "__main__":
    sys.exit(main())
