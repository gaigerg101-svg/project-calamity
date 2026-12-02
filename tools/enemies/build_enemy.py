#!/usr/bin/env python3
"""build_enemy: turn a PixelLab character ZIP (get_character download) into one enemy sheet for the game.

    python -I tools/enemies/build_enemy.py <id> <zip> idle=idle walk=walk:8 tell=bark:10 ... [--rotation east]

Each clip arg is  <game clip>=<pixellab animation name>[:fps][:once]  (fps default 10; 'rot' = the east rotation alone,
one frame). Every frame is palette-snapped to the 32 master colours of art/palette.json (nearest RGB), alpha forced to
0 / 255, cropped to the union box of all clips (+1 px margin), laid out one row per clip.
Writes assets/enemies/<id>/<id>.png + <id>.json  {cell: [w, h], anchor: [x, y] (feet, in the cell), clips: {name: {row,
frames, fps, loop}}} and a 3x contact sheet proofs/r11b/<id>_contact_x3.png (every frame, a row per clip, labelled).
"""
from __future__ import annotations

import io
import json
import sys
import zipfile
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]


def master() -> list[tuple[int, int, int]]:
    p = json.loads((ROOT / "art/palette.json").read_text(encoding="utf-8"))
    out = []
    for c in p["master"]:
        h = c["hex"].lstrip("#")
        out.append((int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)))
    return out


def snap(img: Image.Image, pal: list[tuple[int, int, int]]) -> Image.Image:
    img = img.convert("RGBA")
    px = img.load()
    cache: dict[tuple[int, int, int], tuple[int, int, int]] = {}
    for y in range(img.height):
        for x in range(img.width):
            r, g, b, a = px[x, y]
            if a < 128:
                px[x, y] = (0, 0, 0, 0)
                continue
            k = (r, g, b)
            if k not in cache:
                # weighted RGB distance (redmean)
                best = None
                bd = 1e18
                for q in pal:
                    rm = (r + q[0]) / 2.0
                    d = (2 + rm / 256) * (r - q[0]) ** 2 + 4 * (g - q[1]) ** 2 + (2 + (255 - rm) / 256) * (b - q[2]) ** 2
                    if d < bd:
                        bd = d
                        best = q
                cache[k] = best
            q = cache[k]
            px[x, y] = (q[0], q[1], q[2], 255)
    return img


def main() -> int:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    rot = "east"
    recolor: dict[tuple[int, int, int], tuple[int, int, int]] = {}
    if "--recolor" in sys.argv:  # --recolor ffc934:e08a14,e08a14:8a4410  (after the snap; both sides master colours)
        spec = sys.argv[sys.argv.index("--recolor") + 1]
        args = [a for a in args if a != spec]
        for pair in spec.split(","):
            a_, b_ = pair.split(":")
            recolor[tuple(int(a_[i:i + 2], 16) for i in (0, 2, 4))] = tuple(int(b_[i:i + 2], 16) for i in (0, 2, 4))
    if "--rotation" in sys.argv:
        rot = sys.argv[sys.argv.index("--rotation") + 1]
        args = [a for a in args if a != rot]
    eid, zpath, clip_args = args[0], args[1], args[2:]
    z = zipfile.ZipFile(zpath)
    names = z.namelist()
    pal = master()
    clips: list[tuple[str, list[Image.Image], int, bool]] = []
    for ca in clip_args:
        game, spec = ca.split("=", 1)
        parts = spec.split(":")
        src = parts[0]
        fps = int(parts[1]) if len(parts) > 1 and parts[1] else 10
        loop = not (len(parts) > 2 and parts[2] == "once")
        skip = int(parts[3]) if len(parts) > 3 and parts[3] else 0  # drop the first N frames (v3 keeps the reference pose as frame 0)
        if src == "rot":
            fr = [n for n in names if n.endswith(f"rotations/{rot}.png")][:1]
        else:
            fr = sorted(n for n in names if f"animations/{src}/{rot}/frame_" in n)[skip:]
        if not fr:
            print(f"no frames for {src} ({rot})")
            return 1
        imgs = [snap(Image.open(io.BytesIO(z.read(n))), pal) for n in fr]
        if recolor:
            for im in imgs:
                px = im.load()
                for y in range(im.height):
                    for x in range(im.width):
                        r_, g_, b_, a_ = px[x, y]
                        if a_ and (r_, g_, b_) in recolor:
                            px[x, y] = recolor[(r_, g_, b_)] + (255,)
        clips.append((game, imgs, fps, loop))
    # PixelLab stores v3 clips on a larger canvas than the rotation (72 vs 52): centre every frame on one common canvas
    cw = max(im.width for c in clips for im in c[1])
    ch = max(im.height for c in clips for im in c[1])
    for c in clips:
        for i, im in enumerate(c[1]):
            if im.size != (cw, ch):
                big = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
                big.alpha_composite(im, ((cw - im.width) // 2, (ch - im.height) // 2))
                c[1][i] = big
    # union box
    box = None
    for _, imgs, _, _ in clips:
        for im in imgs:
            b = im.getbbox()
            if b is None:
                continue
            box = b if box is None else (min(box[0], b[0]), min(box[1], b[1]), max(box[2], b[2]), max(box[3], b[3]))
    x0, y0, x1, y1 = box
    x0 -= 1
    y0 -= 1
    x1 += 1
    w, h = x1 - x0, y1 - y0
    first = clips[0][1][0].getbbox()
    anchor = [int(round((first[0] + first[2]) / 2.0)) - x0, first[3] - y0]
    ncol = max(len(c[1]) for c in clips)
    sheet = Image.new("RGBA", (w * ncol, h * len(clips)), (0, 0, 0, 0))
    meta = {"id": eid, "cell": [w, h], "anchor": anchor, "clips": {}}
    for r, (game, imgs, fps, loop) in enumerate(clips):
        for i, im in enumerate(imgs):
            sheet.alpha_composite(im.crop((x0, y0, x1, y1)), (i * w, r * h))
        meta["clips"][game] = {"row": r, "frames": len(imgs), "fps": fps, "loop": loop}
    out = ROOT / "assets/enemies" / eid
    out.mkdir(parents=True, exist_ok=True)
    sheet.save(out / f"{eid}.png")
    (out / f"{eid}.json").write_text(json.dumps(meta, indent=1), encoding="utf-8")
    # contact sheet x3 with labels
    lab = 60
    cs = Image.new("RGBA", (lab + w * ncol, h * len(clips)), (46, 39, 66, 255))
    cs.alpha_composite(sheet, (lab, 0))
    d = ImageDraw.Draw(cs)
    for r, (game, imgs, fps, _) in enumerate(clips):
        d.text((2, r * h + 2), f"{game}\n{len(imgs)}f {fps}fps", fill=(248, 242, 224, 255))
        for i in range(ncol + 1):
            d.line([(lab + i * w, r * h), (lab + i * w, r * h + h - 1)], fill=(26, 21, 38, 255))
    cs = cs.resize((cs.width * 3, cs.height * 3), Image.NEAREST)
    pr = ROOT / "proofs/r11b"
    pr.mkdir(parents=True, exist_ok=True)
    cs.save(pr / f"{eid}_contact_x3.png")
    # measures: height of the body in the first frame, colours, alpha
    alphas = set(a for im in [sheet] for (_, _, _, a) in im.get_flattened_data())
    cols = set((r_, g_, b_) for (r_, g_, b_, a_) in sheet.get_flattened_data() if a_ == 255)
    print(f"{eid}: cell {w}x{h} anchor {anchor} body h {first[3] - first[1]} clips {[(c[0], len(c[1])) for c in clips]} "
          f"alpha {sorted(alphas)} colours {len(cols)} all-in-palette {cols <= set(pal)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
