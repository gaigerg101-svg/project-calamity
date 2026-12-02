"""Run 27 lane S: Corvin, one seated drawing that breathes (assets/npc/corvin/corvin.png + .json, the NpcArt format). Drawings: the base, the head
1 px lower, the head and shoulders 1 px lower (rows above BREATH_Y), played base -> head -> breath -> head (a slow, deliberate breath).
python tools/r27/s_pack_corvin.py"""
import json, sys
from pathlib import Path
import numpy as np
from PIL import Image
ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r20"))
from anim_compare import ship  # noqa: E402
SRC = ROOT / "assets" / "npc" / "corvin" / "src" / "cand_00.png"
OUT = ROOT / "assets" / "npc" / "corvin"
CELL = (48, 40)
a = ship(Image.open(SRC).convert("RGBA"))[0]
ys, xs = np.where(a[..., 3] > 0)
a = a[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
h, w = a.shape[:2]
base = np.zeros((CELL[1], CELL[0], 4), np.uint8)
ox, oy = (CELL[0] - w) // 2, CELL[1] - 1 - h + 1 - 1
base[oy:oy + h, ox:ox + w] = a
top = oy  # his head's first row
HEAD_Y = top + 9  # rows above this: the head
BREATH_Y = top + 16  # rows above this: the head and shoulders


def lower(img: np.ndarray, rows: int) -> np.ndarray:
    b = img.copy()
    b[1:rows + 1] = img[0:rows]
    b[0] = 0
    b[rows] = np.where(b[rows][..., 3:4] > 0, b[rows], img[rows])
    return b


fr = [base, lower(base, BREATH_Y)]  # two drawings: the head-only step cut a seam across his back
sheet = np.zeros((CELL[1], CELL[0] * 2, 4), np.uint8)
for i, f in enumerate(fr):
    sheet[:, i * CELL[0]:(i + 1) * CELL[0]] = f
Image.fromarray(sheet, "RGBA").save(OUT / "corvin.png")
anchor = [CELL[0] // 2, CELL[1] - 1]
meta = {"id": "corvin", "cell": list(CELL), "anchor": anchor, "_holds": "a deliberate still pose: a grieving man breathing (holds over 12 ticks on purpose)",
        "clips": {"idle": {"row": 0, "frames": 2, "fps": 2, "loop": True, "holds": [26, 26]},
                  "breathe": {"row": 0, "frames": 2, "fps": 2, "loop": True, "holds": [26, 26]},
                  "sit": {"row": 0, "frames": 2, "fps": 2, "loop": True, "holds": [26, 26]}}}
(OUT / "corvin.json").write_text(json.dumps(meta, indent=1))
print("corvin", sheet.shape, "figure", (w, h), "anchor", anchor)
