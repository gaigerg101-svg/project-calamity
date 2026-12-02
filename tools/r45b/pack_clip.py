"""Run 45 lane B: pack PixelLab skeleton-drawn Rimefang frames into a game strip (animation method step 4: snap and measure).

python tools/r45b/pack_clip.py <clip> <take_dir> <canvas_h> [--out assets/bosses/rimefang_r45] [--idx 0,1,2,...]
  take_dir   f0.png .. fN.png from animate_with_skeleton_v3 (256 x canvas_h; the standing body's feet at y 147 on the 176 canvas, 235 on the 240 canvas)
  -> <out>/<clip>.png   one row of CELL_W x CELL_H cells, every frame snapped to art/palette.json (alpha 0/255), the ground line at GROUND_Y in the cell
  -> proofs/r45/b/clips/<clip>_3x.png (+ _sil_3x.png: the colour removed, the silhouette test) and a one-line measure printed.
The cell window (x 16..240, y 40..240 of the 240 canvas) holds every pose (rear-up, leap); a frame whose body touches the window's edge is reported.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r20"))
sys.path.insert(0, str(ROOT / "tools" / "rig"))
from anim_compare import ship  # noqa: E402

CELL_W, CELL_H = 224, 200
WIN = (16, 40, 240, 240)  # x0, y0, x1, y1 on the 240-high canvas
GROUND_Y = 235 - WIN[1]  # the feet line inside the cell
ANCHOR_X = 127 - WIN[0]  # the body's middle


def to_tall(im: Image.Image, canvas_h: int) -> Image.Image:
    if canvas_h == 240:
        return im
    out = Image.new("RGBA", (256, 240), (0, 0, 0, 0))
    out.alpha_composite(im, (0, 240 - canvas_h))  # the 176 canvas stands 64 px higher in the tall one: feet 147 -> 211? no: shift so feet land on 235
    return out


def main(a: list[str]) -> None:
    clip, take, canvas_h = a[0], Path(a[1]), int(a[2])
    opt = {a[i]: a[i + 1] for i in range(3, len(a) - 1) if a[i].startswith("--")}
    out_dir = ROOT / opt.get("--out", "assets/bosses/rimefang_r45")
    files = sorted(take.glob("f*.png"), key=lambda p: int(p.stem[1:]))
    idx = [int(v) for v in opt["--idx"].split(",")] if "--idx" in opt else list(range(len(files)))
    feet = int(opt["--feet"]) if "--feet" in opt else (147 if canvas_h == 176 else 235)  # where the standing feet are in the take (147 on the native 176 canvas, 235 on the 240 one)
    shift = 235 - feet
    frames = []
    for i in idx:
        im = Image.open(files[i]).convert("RGBA")
        full = Image.new("RGBA", (256, 240), (0, 0, 0, 0))
        full.alpha_composite(im, (0, shift)) if shift >= 0 else full.alpha_composite(im.crop((0, -shift, 256, im.height)), (0, 0))
        arr = ship(full)[0]
        win = arr[WIN[1]:WIN[3], WIN[0]:WIN[2]]
        a_ = win[..., 3]
        ys, xs = np.where(a_ > 0)
        edge = ""
        if len(ys):
            if ys.min() <= 0:
                edge += " TOP"
            if xs.min() <= 0:
                edge += " LEFT"
            if xs.max() >= CELL_W - 1:
                edge += " RIGHT"
        frames.append((win, edge))
    strip = Image.new("RGBA", (CELL_W * len(frames), CELL_H), (0, 0, 0, 0))
    for k, (w, edge) in enumerate(frames):
        strip.alpha_composite(Image.fromarray(w), (k * CELL_W, 0))
        if edge:
            print(f"  frame {idx[k]} touches the window:{edge}")
    out_dir.mkdir(parents=True, exist_ok=True)
    strip.save(out_dir / f"{clip}.png")
    proofs = ROOT / "proofs/r45/b/clips"
    proofs.mkdir(parents=True, exist_ok=True)
    cols = 4
    rows = (len(frames) + cols - 1) // cols
    for name, grey in ((f"{clip}_3x.png", False), (f"{clip}_sil_3x.png", True)):
        sc = 2
        sheet = Image.new("RGBA", (cols * CELL_W * sc, rows * CELL_H * sc), (26, 21, 38, 255))
        for k in range(len(frames)):
            c = strip.crop((k * CELL_W, 0, (k + 1) * CELL_W, CELL_H))
            if grey:
                al = c.getchannel("A")
                c = Image.new("RGBA", c.size, (230, 230, 240, 255))
                c.putalpha(al)
            sheet.alpha_composite(c.resize((CELL_W * sc, CELL_H * sc), Image.NEAREST), ((k % cols) * CELL_W * sc, (k // cols) * CELL_H * sc))
        sheet.save(proofs / name)
    meta = {"cell": [CELL_W, CELL_H], "frames": len(frames), "ground_y": GROUND_Y, "anchor_x": ANCHOR_X}
    (out_dir / f"{clip}.json").write_text(json.dumps(meta))
    print(clip, len(frames), "frames ->", out_dir / f"{clip}.png", meta)


if __name__ == "__main__":
    main(sys.argv[1:])
