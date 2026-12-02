"""Run 45 lane M (GG 22 Nov: "the ichor icon needs to look better"): three candidate Ichor icons, 9 x 11 native pixels (the HUD counter's icon box), the same 3 as 7 x 9 pickup shards.
python tools/r45m/ichor_icon.py page      -> proofs/fx_pick/r45_m_ichor_icon.html + proofs/r45/m/ichor_icon/cands.png (1x on the HUD plate, 3x, 6x)
python tools/r45m/ichor_icon.py emit <A|B|C>  -> the picked design as GDScript rows for game/ui/ichor_icon.gd (printed)
Each design is rows of characters: K ink, d dark amber, o orange, g gold, h hot gold, w white glint. Whole pixels, alpha 0 / 255, the Ichor ramp (never red, never the parry's exact gold on a sign: it is the currency colour).
"""
from __future__ import annotations

import base64
import io
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
COL = {"K": (0x0b, 0x09, 0x12), "d": (0x8a, 0x44, 0x10), "o": (0xe0, 0x8a, 0x14), "g": (0xff, 0xc9, 0x34), "h": (0xff, 0xe0, 0x6a), "w": (0xff, 0xf8, 0xe0), "b": (0xb8, 0x68, 0x0f)}

# 9 x 11: HUD icon candidates
DESIGNS: dict[str, list[str]] = {
    "A": [  # a faceted teardrop crystal: lit left, shaded right, a white glint
        "....K....",
        "...KhK...",
        "...KgoK..",
        "..KhgooK.",
        "..KwgooK.",
        ".KhggoooK",
        ".KhgggooK",
        ".KgggoooK",
        ".KdgooodK",
        "..KdoodK.",
        "...KKK...",
    ],
    "B": [  # a long diamond shard with a split facet
        "....K....",
        "...KhK...",
        "..KhgoK..",
        "..KwgoK..",
        ".KhgKodK.",
        ".KgggoodK",
        ".KhgKodK.",
        "..KgoodK.",
        "..KdoodK.",
        "...KddK..",
        "....K....",
    ],
    "C": [  # a round-bellied drop with a curled tip and an inner glint
        "....KK...",
        "....KhK..",
        "...KhgoK.",
        "..KhgoodK",
        "..KgwgooK",
        ".KhgggooK",
        ".KgggoooK",
        ".KdgooodK",
        "..KdoodK.",
        "...KKKK..",
        ".........",
    ],
}
SHARD: dict[str, list[str]] = {  # 7 x 9 pickup shards (same designs, smaller)
    "A": ["...K...", "..KhK..", "..KgoK.", ".KwgooK", ".KgggoK", ".KgoodK", "..KddK.", "...KK..", "......."],
    "B": ["...K...", "..KhK..", ".KhgoK.", ".KwKodK", ".KgoodK", "..KdodK", "...KdK.", "...KK..", "......."],
    "C": ["...KK..", "...KhK.", "..KhgoK", ".KhwgoK", ".KgggoK", ".KgoodK", "..KddK.", "...KK..", "......."],
}


def render(rows: list[str]) -> Image.Image:
    h, w = len(rows), max(len(r) for r in rows)
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch in COL:
                im.putpixel((x, y), COL[ch] + (255,))
    return im


def plate(icon: Image.Image, text: str = "21") -> Image.Image:
    """A HUD-like counter plate (brass border, dark panel), 40 x 16, the icon at its box, the number beside it."""
    pl = Image.new("RGBA", (40, 16), (0x2a, 0x1a, 0x14, 255))
    d = ImageDraw.Draw(pl)
    d.rectangle([0, 0, 39, 15], outline=(0x8a, 0x5a, 0x1e, 255))
    pl.alpha_composite(icon, (4, 2))
    d.text((16, 2), text, fill=(0xff, 0xc9, 0x34, 255))
    return pl


def page() -> None:
    out = ROOT / "proofs/r45/m/ichor_icon"
    out.mkdir(parents=True, exist_ok=True)
    cands = Image.new("RGBA", (3 * 130, 120), (20, 18, 30, 255))
    dr = ImageDraw.Draw(cands)
    html = ["<!doctype html><meta charset=utf-8><title>r45 M pick: Ichor icon</title><style>body{background:#10142a;color:#cfe;font:14px monospace;margin:16px}canvas,img{image-rendering:pixelated;margin:8px;background:#1a1426}</style><h2>Run 45 lane M: the Ichor icon, 3 candidates at 1x (left), 3x, 6x; the plate is the HUD counter</h2>"]
    for i, k in enumerate("ABC"):
        ic = render(DESIGNS[k])
        sh = render(SHARD[k])
        pl = plate(ic)
        x0 = i * 130
        cands.alpha_composite(pl, (x0 + 4, 4))
        cands.alpha_composite(pl.resize((120, 48), Image.NEAREST), (x0 + 4, 24))
        cands.alpha_composite(ic.resize((54, 66), Image.NEAREST), (x0 + 4, 52))
        cands.alpha_composite(sh.resize((42, 54), Image.NEAREST), (x0 + 68, 52))
        dr.text((x0 + 4, 108), k, fill=(255, 255, 255, 255))
        buf = io.BytesIO()
        pl.save(buf, "PNG")
        b64 = base64.b64encode(buf.getvalue()).decode()
        html.append(f"<h3>{k}</h3><img src='data:image/png;base64,{b64}' width=40 height=16><img src='data:image/png;base64,{b64}' width=120 height=48><img src='data:image/png;base64,{b64}' width=240 height=96>")
    cands.save(out / "cands.png")
    p = ROOT / "proofs/fx_pick/r45_m_ichor_icon.html"
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_text("".join(html), encoding="utf-8")
    print(p, out / "cands.png")


def emit(k: str) -> None:
    for name, tab in (("ICON", DESIGNS[k]), ("SHARD", SHARD[k])):
        print(f"const {name}_ROWS: Array[String] = [")
        for r in tab:
            print(f'\t"{r}",')
        print("]")


if __name__ == "__main__":
    if sys.argv[1] == "page":
        page()
    else:
        emit(sys.argv[2])
