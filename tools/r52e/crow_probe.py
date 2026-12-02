"""Run 52 E: a wing-rotation probe for the crow rig (bake only): python tools/r52e/crow_probe.py"""
import sys
from pathlib import Path
from PIL import Image
HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "tools" / "r45m")); sys.path.insert(0, str(HERE))
import clipkit as ck, bake52
SHEET = ROOT / "assets/enemies/forest/rot_crow/rot_crow_r45.png"
CELL = (160, 140)
WORK = ROOT / "proofs/r52/e/work/crow_probe"
src = ck.source_png(SHEET, CELL, 0, 3, CELL, (0, 0), WORK / "src.png")
ck.use_source_colours(src)
rel = str(src.relative_to(ROOT)).replace("\\", "/")
def rig(frames):
    return {"source": rel, "keep_source_colours": True, "parts": [
        {"name": "wing", "keep_cols": 0, "poly": [[48, 30], [92, 30], [92, 66], [84, 76], [70, 78], [50, 80]], "colours": "any", "pivot": [84, 70], "parent": "body", "z": 3},
        {"name": "head", "poly": [[90, 54], [122, 54], [122, 98], [100, 98], [90, 86]], "colours": "any", "pivot": [92, 76], "parent": "body", "z": 2},
        {"name": "tail", "poly": [[34, 92], [64, 92], [64, 122], [34, 122]], "colours": "any", "pivot": [62, 98], "parent": "body", "z": 0},
        {"name": "body", "poly": None, "pivot": [80, 90], "parent": None, "z": 1}], "frames": frames}
fr = [{"wing": {"rot": r}} for r in (-50, -30, -10, 0, 15, 30)]
im = [Image.open(q).convert("RGBA") for q in bake52.bake(rig(fr), WORK / "bake")]
box = (20, 20, 135, 128)
W, H = box[2] - box[0], box[3] - box[1]
sheet = Image.new("RGBA", (len(im) * W * 3, H * 3), (70, 66, 88, 255))
for i, f in enumerate(im):
    sheet.alpha_composite(f.crop(box).resize((W * 3, H * 3), Image.NEAREST), (i * W * 3, 0))
sheet.save(ROOT / "proofs/r52/e/crow_probe.png")
print(sheet.size)
