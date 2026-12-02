"""Run 29 W: an offline preview of a ForestRoom layout (rooms/forest/*.json): the far strips at their scroll, the chunks' play art, as
ForestRoom._process places them (screen x = layer.x + px - left * scroll; y = art_y0 + py - top * scroll). No Godot. A quick look only;
the judged strip is always the game's own capture.
  python tools/r29/w_preview.py rooms/forest/join_hall.json --lefts=0,320,640 --top=0 --out=proofs/r29/w/preview
"""
import json
import os
import re
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
Z = {"p0": -92, "gwf": -88, "l0": -90, "l1": -85, "l2": -80, "l3": -75, "l4": -70, "l5": -60, "fg": 30, "fgj": 30}


def res(p: str) -> str:
    return os.path.join(ROOT, p.replace("res://", ""))


def chunk_sprites(path: str):
    """(texture path, x, y, z) of each Sprite2D in a chunk scene."""
    txt = open(res(path), encoding="utf-8").read()
    ext = dict(re.findall(r'\[ext_resource type="Texture2D" path="([^"]+)" id="([^"]+)"\]', txt)[i][::-1] for i in range(len(re.findall(r'\[ext_resource type="Texture2D"', txt))))
    out = []
    for block in txt.split("[node ")[1:]:
        m = re.search(r'texture = ExtResource\("([^"]+)"\)', block)
        if not m or "Sprite2D" not in block.split("\n")[0]:
            continue
        pos = re.search(r"position = Vector2\(([-\d.]+), ([-\d.]+)\)", block)
        z = re.search(r"z_index = (-?\d+)", block)
        vis = "visible = false" not in block
        if not vis:
            continue
        out.append((ext[m.group(1)], float(pos.group(1)) if pos else 0.0, float(pos.group(2)) if pos else 0.0, int(z.group(1)) if z else 0,
                    "self_modulate" in block))
    return out


def render(d: dict, left: float, top: float) -> Image.Image:
    items = []
    y0 = float(d.get("art_y0", -360))
    for ld in d.get("layers", []):
        f = float(ld.get("scroll", 1.0))
        z = Z.get(ld["id"].split("_")[0], -70) + (1 if ld.get("emit") else 0)
        if ld.get("emit"):
            continue
        items.append((z, ld["path"], float(ld.get("x", 0.0)) - round(left * f) + round(left * (1 - f)) - round(left * (1 - f)) + 0, y0 - top * f, ld, f))
    for c in d.get("chunks", []):
        for tex, x, y, z, emit in chunk_sprites(c["path"]):
            if emit:
                continue
            items.append((z, tex, float(c["x0"]) + x - left, y - top, None, 1.0))
    items.sort(key=lambda t: t[0])
    img = Image.new("RGBA", (640, 360), (0x12, 0x24, 0x2F, 255))
    for z, tex, x, y, ld, f in items:
        if ld is not None:
            x = float(ld.get("x", 0.0)) + round(left * (1 - f)) - left
            y = y0 + round(top * (1 - f)) - top
        im = Image.open(res(tex)).convert("RGBA")
        img.alpha_composite(im, (0, 0), (0, 0)) if False else _paste(img, im, int(round(x)), int(round(y)))
    return img


def _paste(dst: Image.Image, src: Image.Image, x: int, y: int) -> None:
    sx0, sy0 = max(0, -x), max(0, -y)
    dx0, dy0 = max(0, x), max(0, y)
    w = min(src.width - sx0, dst.width - dx0)
    h = min(src.height - sy0, dst.height - dy0)
    if w <= 0 or h <= 0:
        return
    dst.alpha_composite(src.crop((sx0, sy0, sx0 + w, sy0 + h)), (dx0, dy0))


def main() -> None:
    path = sys.argv[1]
    lefts = [0.0]
    top = 0.0
    out = os.path.join(ROOT, "proofs", "r29", "w", "preview")
    for a in sys.argv[2:]:
        if a.startswith("--lefts="):
            lefts = [float(v) for v in a[8:].split(",")]
        elif a.startswith("--top="):
            top = float(a[6:])
        elif a.startswith("--out="):
            out = a[6:]
    d = json.load(open(os.path.join(ROOT, path) if not os.path.isabs(path) else path, encoding="utf-8"))
    os.makedirs(out, exist_ok=True)
    frames = [render(d, l, top) for l in lefts]
    sheet = Image.new("RGBA", (640, 362 * len(frames)), (255, 0, 255, 255))
    for i, fr in enumerate(frames):
        sheet.paste(fr, (0, i * 362))
    name = os.path.splitext(os.path.basename(path))[0]
    sheet.save(os.path.join(out, name + "_preview.png"))
    print("W PREVIEW", os.path.join(out, name + "_preview.png"), len(frames))


if __name__ == "__main__":
    main()
