#!/usr/bin/env python3
"""Run 16 lane C: cut a picture down to an arena layer's exact size and put it where the game looks for it.

A picture from an image tool is never the layer's size and never in the game's colours. This does the four steps docs/design/ARENA_BRIEF.md
asks for, in whole pixels:

  1. crop     to the layer's proportions (the middle of the picture by default; --anchor moves the crop)
  2. resize   to the layer's exact size, nearest neighbour (no blending: one source pixel per game pixel)
  3. reduce   every pixel to the nearest colour of art/palette.json; alpha becomes 0 or 255. Behind the fighters (far, mid_far, mid_near)
              only colours no lighter than `lavender` are used, so the picture cannot be brighter than the rule allows (--no-cap lifts this)
  4. save     to art/arenas/<phase>/s<stage>/<layer>.png (the shared sky: art/arenas/shared/s<state>/far.png)

    python tools/r16/arena_fit.py picture.png shared 0 far
    python tools/r16/arena_fit.py hall_columns.png chamber 0 mid_near --anchor bottom
    python tools/r16/arena_fit.py dawn.png shared 3 far --out C:/somewhere/else.png      (look first, copy later)

Then start the game: a PNG in art/arenas/ always shows (F2 > DESIRE > ARENA BLOCKOUT is not needed). The sizes are ArenaStack.SIZES and
ArenaStack.SHARED_SIZE (game/world/arena/arena_stack.gd); `--sizes` prints them and checks them against that file.
"""
from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SIZES = {
    "chamber": {"far": (768, 400), "mid_far": (896, 440), "mid_near": (1024, 504), "fg": (1408, 672), "light": (1152, 568)},
    "ledge": {"far": (832, 400), "mid_far": (1024, 432), "mid_near": (1280, 496), "fg": (2536, 702), "light": (1904, 588)},
    "fall": {"far": (904, 496), "light": (1056, 480)},
    "shared": {"far": (1064, 496)},
}
BEHIND = ("far", "mid_far", "mid_near")  # layers behind the fighters: capped at lavender


def palette() -> dict[str, tuple[int, int, int]]:
    data = json.loads((ROOT / "art" / "palette.json").read_text(encoding="utf-8"))
    out: dict[str, tuple[int, int, int]] = {}

    def walk(o: object) -> None:
        if isinstance(o, dict):
            if "name" in o and ("hex" in o or "color" in o):
                h = str(o.get("hex") or o.get("color")).lstrip("#")
                out[str(o["name"])] = (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))
            for v in o.values():
                walk(v)
        elif isinstance(o, list):
            for v in o:
                walk(v)

    walk(data)
    return out


def luma(c: tuple[int, int, int]) -> float:
    return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]


def check_sizes() -> int:
    """The table above against ArenaStack: every 'Vector2i(w, h)' the game file names must be in it."""
    src = (ROOT / "game" / "world" / "arena" / "arena_stack.gd").read_text(encoding="utf-8")
    found = {(int(a), int(b)) for a, b in re.findall(r"Vector2i\((\d+), (\d+)\)", src)}
    bad = 0
    for phase, layers in SIZES.items():
        for layer, size in layers.items():
            ok = size in found
            bad += 0 if ok else 1
            print(f"  {phase:8s} {layer:9s} {size[0]:5d} x {size[1]:<4d} {'' if ok else '<- NOT in arena_stack.gd: this table is stale'}")
    return 1 if bad else 0


def fit(src: Path, phase: str, stage: int, layer: str, anchor: str, cap: bool, out: Path | None) -> Path:
    w, h = SIZES[phase][layer]
    im = Image.open(src).convert("RGBA")
    sw, sh = im.size
    # 1. crop to the layer's proportions
    if sw * h > sh * w:  # too wide
        cw, ch = round(sh * w / h), sh
    else:
        cw, ch = sw, round(sw * h / w)
    x0 = {"left": 0, "right": sw - cw}.get(anchor, (sw - cw) // 2)
    y0 = {"top": 0, "bottom": sh - ch}.get(anchor, (sh - ch) // 2)
    im = im.crop((x0, y0, x0 + cw, y0 + ch))
    # 2. the exact size, nearest neighbour
    im = im.resize((w, h), Image.NEAREST)
    # 3. the game's colours
    pal = palette()
    cols = list(pal.values())
    if cap and layer in BEHIND:
        top = luma(pal["lavender"])
        cols = [c for c in cols if luma(c) <= top + 0.01]
    flat: list[int] = []
    for c in cols:
        flat += list(c)
    flat += list(cols[0]) * (256 - len(cols))
    pimg = Image.new("P", (1, 1))
    pimg.putpalette(flat)
    alpha = im.getchannel("A").point(lambda a: 255 if a >= 128 else 0)
    rgb = im.convert("RGB").quantize(palette=pimg, dither=Image.Dither.NONE).convert("RGB")
    res = Image.merge("RGBA", (*rgb.split(), alpha))
    if layer == "far":
        res.putalpha(255)  # the far backdrop is opaque
    # 4. where the game looks
    if out is None:
        out = ROOT / "art" / "arenas" / phase / f"s{stage}" / f"{layer}.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    res.save(out)
    used = len(res.convert("RGB").getcolors(maxcolors=1 << 24) or [])
    print(f"{src.name}: {sw} x {sh} -> crop {cw} x {ch} at ({x0}, {y0}) -> {w} x {h}, {used} palette colours"
          f"{', capped at lavender' if cap and layer in BEHIND else ''} -> {out}")
    return out


def main() -> int:
    ap = argparse.ArgumentParser(description="Cut a picture down to an arena layer (crop, nearest resize, palette, save).")
    ap.add_argument("picture", nargs="?")
    ap.add_argument("phase", nargs="?", choices=sorted(SIZES))
    ap.add_argument("stage", nargs="?", type=int, choices=[0, 1, 2, 3])
    ap.add_argument("layer", nargs="?")
    ap.add_argument("--anchor", default="center", choices=["center", "top", "bottom", "left", "right"])
    ap.add_argument("--no-cap", action="store_true", help="allow colours lighter than lavender behind the fighters")
    ap.add_argument("--out", help="save here instead of art/arenas/...")
    ap.add_argument("--sizes", action="store_true", help="print the layer sizes and check them against arena_stack.gd")
    a = ap.parse_args()
    if a.sizes:
        return check_sizes()
    if not (a.picture and a.phase and a.stage is not None and a.layer):
        ap.error("picture, phase, stage and layer are needed (or --sizes)")
    if a.layer not in SIZES[a.phase]:
        ap.error(f"{a.phase} has no layer '{a.layer}': {', '.join(SIZES[a.phase])}")
    fit(Path(a.picture), a.phase, a.stage, a.layer, a.anchor, not a.no_cap, Path(a.out) if a.out else None)
    return 0


if __name__ == "__main__":
    sys.exit(main())
