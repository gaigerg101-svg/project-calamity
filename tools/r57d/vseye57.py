"""Run 57 lane D: the new fight BESIDE the Warden's Eye, moment by moment (the lead's ON rule: "better at most moments and worse at none"), one sheet
per moment at 1x: the new fight's ticks on top (D's / W's in-game films on main's code, every --step ticks), the Eye's real fight below (the
lead's film C:/Users/gaige/calamity-demo-3-ci3/proofs/r57/eye_fight/fNNNNN.jpg, one JPEG every 2 ticks on the Eye's own balance stage) or its
arena / approach stills; where the Eye has no such moment its row says so.
python tools/r57d/vseye57.py <moment> <new frames dir> <new first,last tick> <new crop x,y,w,h> <eye source: dir|-> <eye first,last frame> <eye crop>
   [--step=4] [--note="..."] [--eye_note="..."] [--srgb=1 (the new frames were saved linear)]"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "proofs/r57/d/vs_eye"
PER_LINE = 8


def srgb(im: Image.Image) -> Image.Image:
    a = np.asarray(im.convert("RGB")).astype(np.float32) / 255.0
    b = np.where(a <= 0.0031308, a * 12.92, 1.055 * np.power(a, 1 / 2.4) - 0.055)
    return Image.fromarray((np.clip(b, 0, 1) * 255 + 0.5).astype(np.uint8))


def frames_new(d: Path, a: int, b: int, step: int) -> list[tuple[int, Path]]:
    out = []
    for t in range(a, b + 1, step):
        for name in (f"{t:04d}.png", f"tick_{t:04d}.png"):
            if (d / name).exists():
                out.append((t, d / name))
                break
    return out


def frames_eye(d: Path, a: int, b: int, step: int) -> list[tuple[int, Path]]:
    out = []
    for f in range(a, b + 1, max(1, step // 2)):
        p = d / f"f{f:05d}.jpg"
        if p.exists():
            out.append((f * 2, p))
    return out


def block(rows: list[tuple[int, Path]], crop: tuple[int, int, int, int], conv: bool, label: str) -> Image.Image:
    x, y, w, h = crop
    lines = max(1, (len(rows) + PER_LINE - 1) // PER_LINE)
    g = Image.new("RGB", (PER_LINE * (w + 2) + 2, 14 + lines * (h + 12)), (30, 28, 36))
    dr = ImageDraw.Draw(g)
    dr.text((4, 2), label, fill=(240, 230, 120))
    for i, (t, p) in enumerate(rows):
        im = Image.open(p).convert("RGB")
        if conv:
            im = srgb(im)
        cx = 2 + (i % PER_LINE) * (w + 2)
        cy = 14 + (i // PER_LINE) * (h + 12)
        g.paste(im.crop((x, y, x + w, y + h)), (cx, cy))
        dr.text((cx + 2, cy + h), f"t{t}", fill=(200, 200, 200))
    return g


def main() -> None:
    a = sys.argv[1:]
    moment, nd, nr, nc, ed, er, ec = a[:7]
    opt = {s[2:].split("=")[0]: s.split("=", 1)[1] for s in a[7:] if s.startswith("--")}
    step = int(opt.get("step", "4"))
    n0, n1 = (int(v) for v in nr.split(","))
    ncrop = tuple(int(v) for v in nc.split(","))
    top = block(frames_new(Path(nd), n0, n1, step), ncrop, opt.get("srgb", "0") == "1",
                f"NEW (the Iron Procession drawn, main's code): {moment}, every {step} ticks. {opt.get('note', '')}")
    if ed != "-":
        e0, e1 = (int(v) for v in er.split(","))
        ecrop = tuple(int(v) for v in ec.split(","))
        bot = block(frames_eye(Path(ed), e0, e1, step), ecrop, False,
                    f"THE EYE (its real fight on its balance stage, every {step} ticks). {opt.get('eye_note', '')}")
    else:
        bot = Image.new("RGB", (top.width, 40), (30, 28, 36))
        ImageDraw.Draw(bot).text((4, 12), "THE EYE: " + opt.get("eye_note", "no such moment (it never moves)"), fill=(240, 160, 140))
    W = max(top.width, bot.width)
    g = Image.new("RGB", (W, top.height + bot.height + 6), (60, 56, 70))
    g.paste(top, (0, 0))
    g.paste(bot, (0, top.height + 6))
    OUT.mkdir(parents=True, exist_ok=True)
    g.save(OUT / f"{moment}.png")
    print("sheet", OUT / f"{moment}.png", g.size)


if __name__ == "__main__":
    main()
