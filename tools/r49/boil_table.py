"""Run 49 lead: boil before/after per Rimefang clip for the report (reported beside the still-part check, never a pass bar).
before = the clip the game showed with R49 RIG ANIMATION OFF (rimefang_r48m, then r47, then r46: rimefang_clips.gd _dir_for order); after = rimefang_r49.
  python tools/r49/boil_table.py"""
import json, sys
from pathlib import Path
import numpy as np
from PIL import Image
ROOT = Path(__file__).resolve().parents[2]
B = ROOT / "assets/bosses"
sys.argv = [sys.argv[0], "__none__"]
src = (ROOT / "tools/r46a/boil.py").read_text(encoding="utf-8")
change = None
exec(src.split("names = sys.argv")[0])  # change()


def frames(j: Path) -> list:
    d = json.loads(j.read_text(encoding="utf-8")); cw, ch = d["cell"]
    im = np.array(Image.open(j.with_suffix(".png")).convert("RGBA"))
    cols = im.shape[1] // cw
    return [im[(i // cols) * ch:(i // cols + 1) * ch, (i % cols) * cw:(i % cols + 1) * cw] for i in range(d["frames"])]


def boil(j: Path) -> float:
    f = frames(j)
    return float(np.median([change(f[i], f[i + 1]) for i in range(len(f) - 1)])) if len(f) > 1 else 0.0


print("| clip | before (dir) | boil before | boil after (rig) |\n|---|---|---|---|")
for j in sorted((B / "rimefang_r49").glob("*.json")):
    n = j.stem
    if n.endswith(("_red", "_gold")):
        continue
    old = next((B / d / f"{n}.json" for d in ("rimefang_r48m", "rimefang_r47", "rimefang_r46") if (B / d / f"{n}.json").exists()), None)
    print(f"| {n} | {old.parent.name if old else '-'} | {boil(old):.2f} | {boil(j):.2f} |" if old else f"| {n} | - | - | {boil(j):.2f} |")
