"""Run 47 lane A: every built clip MOVING beside its Run 37 (r15) twin, at the real tick rate, plus strips of the drawings.

  python tools/r47/clip_compare.py [--ext=DIR (a built extension, default proofs/r47/a/ext_build)] [--out=proofs/r47/a/compare] [clip ...]

Per clip: <clip>_compare.gif (left = Run 37, right = Run 47; the clip then its extension loop once; 20 ms frames = 50 fps, each tick-time shows the drawing the
tick map has at that moment; 2x, nearest), <clip>_new.png / <clip>_old.png (one 2x cell per distinct run, labelled with its ticks), and a text line of numbers:
distinct drawings per second and the longest hold, for both. The GIF is for the lead's eye at 1x in time; GG judges by playing.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
R15 = ROOT / "assets/bosses/desire_r15"
CELL = (160, 128)
BG = (38, 46, 74)


class Atlas2:
    def __init__(self, ext_dir: Path) -> None:
        self.m15 = json.loads((R15 / "desire.json").read_text(encoding="utf-8-sig"))
        self.b15 = np.array(Image.open(R15 / "desire.png").convert("RGBA"))
        self.ext = json.loads((ext_dir / "desire_r47.json").read_text(encoding="utf-8-sig"))
        self.bx = np.array(Image.open(ext_dir / "desire_r47.png").convert("RGBA"))
        self.base = int(self.ext["base"])

    def cell(self, idx: int) -> np.ndarray:
        if idx < self.base:
            f = self.m15["frames"][idx]["frame"]
            return self.b15[f["y"]:f["y"] + CELL[1], f["x"]:f["x"] + CELL[0]]
        f = self.ext["frames"][idx - self.base]["frame"]
        return self.bx[f["y"]:f["y"] + CELL[1], f["x"]:f["x"] + CELL[0]]

    def old_map(self, clip: str) -> list[int]:
        return [int(v) for v in self.m15["animations"][clip]["tick_to_frame"]]

    def new_map(self, clip: str) -> tuple[list[int], list[int]]:
        a = self.ext["animations"][clip]
        return [int(v) for v in a["tick_to_frame"]], [int(v) for v in (a.get("ext") or [])]


def runs(m: list[int]) -> list[tuple[int, int]]:
    out: list[list[int]] = []
    for v in m:
        if out and out[-1][0] == v:
            out[-1][1] += 1
        else:
            out.append([v, 1])
    return [(a, b) for a, b in out]


def numbers(m: list[int]) -> str:
    r = runs(m)
    secs = len(m) / 60.0
    return f"{len(r) / secs:5.1f} runs/s, longest hold {max(b for _, b in r):2d} ticks, {len(r)} runs in {len(m)} ticks"


def render(at: Atlas2, idx: int, scale: int = 2) -> Image.Image:
    im = Image.new("RGBA", CELL, BG + (255,))
    im.alpha_composite(Image.fromarray(at.cell(idx)))
    return im.resize((CELL[0] * scale, CELL[1] * scale), Image.NEAREST)


def strip(at: Atlas2, m: list[int], path: Path, label: str, scale: int = 2, cols: int = 8) -> None:
    r = runs(m)
    w, h = CELL[0] * scale, CELL[1] * scale
    rows = (len(r) + cols - 1) // cols
    sh = Image.new("RGB", (cols * w, rows * (h + 12)), BG)
    d = ImageDraw.Draw(sh)
    t = 0
    for k, (idx, n) in enumerate(r):
        x, y = (k % cols) * w, (k // cols) * (h + 12)
        sh.paste(render(at, idx, scale).convert("RGB"), (x, y + 12))
        d.text((x + 2, y), f"{label} #{idx} t{t}+{n}", fill=(255, 255, 255))
        t += n
    path.parent.mkdir(parents=True, exist_ok=True)
    sh.save(path)


def gif(at: Atlas2, old: list[int], new: list[int], path: Path, scale: int = 2) -> None:
    n_ms = int(max(len(old), len(new)) * 1000 / 60)
    frames = []
    for k in range(0, n_ms, 20):
        t = k * 60 // 1000
        i_old = old[min(t, len(old) - 1)]
        i_new = new[min(t, len(new) - 1)]
        a, b = render(at, i_old, scale), render(at, i_new, scale)
        both = Image.new("RGB", (a.width * 2 + 4, a.height), (10, 10, 20))
        both.paste(a.convert("RGB"), (0, 0))
        both.paste(b.convert("RGB"), (a.width + 4, 0))
        frames.append(both)
    path.parent.mkdir(parents=True, exist_ok=True)
    frames[0].save(path, save_all=True, append_images=frames[1:], duration=20, loop=0, optimize=False)


def main(argv: list[str]) -> int:
    pos = [a for a in argv[1:] if not a.startswith("--")]
    o = dict(a[2:].split("=", 1) for a in argv[1:] if a.startswith("--") and "=" in a)
    ext_dir = Path(o.get("ext", str(ROOT / "proofs/r47/a/ext_build")))
    out = Path(o.get("out", str(ROOT / "proofs/r47/a/compare")))
    at = Atlas2(ext_dir)
    clips = pos or sorted(c for c, a in at.ext["animations"].items() if a.get("r47"))
    lines = []
    for c in clips:
        old = at.old_map(c)
        new, ext = at.new_map(c)
        # the clip, then (when it has one) the extension loop once, so the eye sees what an outlasted move shows; the old clip holds its last drawing
        new_play = new + (ext[1:] if ext else [])
        old_play = old + [old[-1]] * (len(new_play) - len(old)) if len(new_play) > len(old) else old
        gif(at, old_play, new_play, out / f"{c}_compare.gif")
        strip(at, old, out / f"{c}_old.png", "r15")
        strip(at, new_play, out / f"{c}_new.png", "r47")
        line = f"{c:20s} OLD {numbers(old)}\n{'':20s} NEW {numbers(new)}" + (f"\n{'':20s} EXT {numbers(ext)}" if ext else "")
        print(line)
        lines.append(line)
    (out / "numbers.txt").write_text("\n".join(lines) + "\n", encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
