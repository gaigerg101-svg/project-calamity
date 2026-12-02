"""Run 47 lane A: 5x crops of the halo area of true-form drawings (pins and new): python tools/r47/true_halo_crops.py out.png --ext=DIR idx,idx,..."""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
import true_meter as TM  # noqa: E402


def main(argv: list[str]) -> int:
    o = dict(a[2:].split("=", 1) for a in argv[1:] if a.startswith("--") and "=" in a)
    pos = [a for a in argv[1:] if not a.startswith("--")]
    ext = Path(o["ext"]) if "ext" in o else None
    if ext is not None and not ext.is_absolute():
        ext = TM.ROOT / ext
    sh = TM.Sheets(ext)
    names = sh.m["frame_names"] + ([f["filename"] for f in sh.x["frames"]] if sh.x else [])
    sockets = dict(sh.m["sockets"])
    if sh.x:
        sockets.update(sh.x["sockets"])
    idx = [int(v) for v in pos[1].split(",")]
    S = 5
    W, H = 70, 40
    out = Image.new("RGB", (len(idx) * W * S, H * S + 12), (38, 46, 74))
    d = ImageDraw.Draw(out)
    for k, i in enumerate(idx):
        hx, hy = sockets[names[i]]["halo"]
        x0, y0 = max(0, int(hx) - W // 2), max(0, int(hy) - 18)
        c = sh.cell(i)[y0:y0 + H, x0:x0 + W]
        bg = Image.new("RGBA", (W, H), (38, 46, 74, 255))
        bg.alpha_composite(Image.fromarray(c))
        out.paste(bg.resize((W * S, H * S), Image.NEAREST).convert("RGB"), (k * W * S, 12))
        d.text((k * W * S + 2, 0), f"#{i} {names[i]}", fill=(255, 255, 255))
    out.save(pos[0])
    print(out.size)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
