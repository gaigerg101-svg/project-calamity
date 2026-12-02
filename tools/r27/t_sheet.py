#!/usr/bin/env python3
"""Run 27 lane T: a contact sheet (sheet.png) for every join strip folder (NNNN.png at 12 fps) under a strips dir.

Usage: python tools/r27/t_sheet.py proofs/r27/strips [--cols=6] [--scale=0.5]
Frames in rows, in order, each labelled with its number; the critic reads the sheet first, then any frame at full size.
"""
import sys
from pathlib import Path
from PIL import Image, ImageDraw


def sheet(folder: Path, cols: int, scale: float) -> Path | None:
    frames = sorted(p for p in folder.glob("[0-9][0-9][0-9][0-9].png"))
    if not frames:
        return None
    w0, h0 = Image.open(frames[0]).size
    w, h = int(w0 * scale), int(h0 * scale)
    rows = (len(frames) + cols - 1) // cols
    out = Image.new("RGB", (cols * w, rows * (h + 12)), (11, 9, 18))
    d = ImageDraw.Draw(out)
    for i, f in enumerate(frames):
        im = Image.open(f).convert("RGB").resize((w, h), Image.NEAREST)
        x, y = (i % cols) * w, (i // cols) * (h + 12)
        out.paste(im, (x, y + 12))
        d.text((x + 2, y), f.stem, fill=(248, 242, 224))
    p = folder / "sheet.png"
    out.save(p)
    return p


def main() -> None:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    opts = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    root = Path(args[0] if args else "proofs/r27/strips")
    cols, scale = int(opts.get("cols", 6)), float(opts.get("scale", 0.5))
    for d in sorted(p for p in root.iterdir() if p.is_dir()):
        p = sheet(d, cols, scale)
        print(f"{d.name}: {len(list(d.glob('[0-9]*.png')))} frames -> {p}")


if __name__ == "__main__":
    main()
