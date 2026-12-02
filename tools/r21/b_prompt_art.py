#!/usr/bin/env python3
"""Run 21 lane B (P2): the opening's drawn key-cap prompts, at native size (no scaling in Godot).

  art/arenas/opening/prompts/cap.png     11 x 20  a key cap in three parts the room tiles across: columns 0-4 the left side, column 5 the
                                                  face (repeated to the glyph's width), columns 6-10 the right side. A dark stone cap: ink
                                                  outline, a cool face with one lit row on top, a 4 px lip in shadow (it reads pressed-able)
  art/arenas/opening/prompts/mouse.png   13 x 20  a mouse, its LEFT button lit (the attack's mouse binding)
  art/arenas/opening/prompts/arrow.png    5 x 7   a small arrow (pointing left; the room flips it for right)

Colours: art/palette.json (no gold: gold is the parry tell's only).
    python tools/r21/b_prompt_art.py
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "art" / "arenas" / "opening" / "prompts"
sys.path.insert(0, str(ROOT / "tools" / "r18"))
import kit  # noqa: E402

_P = {e["name"]: e["hex"] for e in (lambda p: p["master"] + p["extended"])(json.load(open(ROOT / "art/palette.json", encoding="utf-8")))}


def col(name: str) -> tuple[int, int, int, int]:
    h = _P[name].lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255)


INK, LIP, LIP_LO, FACE, FACE_HI, FACE_LO, RIM = (col("ink"), col("dusk"), col("night"), col("cloth_mid"), col("dream_06"),
                                                  col("dream_04"), col("lavender"))
H = 20
FACE_ROWS = range(1, 15)  # the cap's face; 15..18 the lip; 0 and 19 the outline


def cap_column(kind: str) -> list:
    """One column of the cap: kind 'edge' (outline), 'side' (the face's shaded edge), 'face' (the middle)."""
    out = []
    for y in range(H):
        if y == 0 or y == H - 1:
            out.append(INK if kind != "edge" else (0, 0, 0, 0))
        elif kind == "edge":
            out.append(INK)
        elif y in FACE_ROWS:
            if y == 1:
                out.append(FACE_HI if kind == "face" else RIM)
            elif y == 14:
                out.append(FACE_LO)
            else:
                out.append(FACE if kind == "face" else FACE_LO)
        elif y == 15:
            out.append(LIP)
        else:
            out.append(LIP if kind == "face" else LIP_LO)
    return out


def cap() -> Image.Image:
    cols = ["edge", "side", "face", "face", "face", "face", "face", "face", "face", "side", "edge"]
    im = Image.new("RGBA", (11, H), (0, 0, 0, 0))
    for x, k in enumerate(cols):
        for y, p in enumerate(cap_column(k)):
            im.putpixel((x, y), p)
    # the corners rounded by one pixel
    for x, y in ((1, 0), (9, 0), (1, H - 1), (9, H - 1)):
        im.putpixel((x, y), (0, 0, 0, 0))
    for x, y in ((1, 1), (9, 1), (1, H - 2), (9, H - 2)):
        im.putpixel((x, y), INK)
    return im


def mouse() -> Image.Image:
    rows = [
        "....xxxxx....",
        "..xxLLxRRxx..",
        ".xLLLLxRRRRx.",
        ".xLLLLxRRRRx.",
        "xLLLLLxRRRRRx",
        "xLLLLLxRRRRRx",
        "xLLLLLxRRRRRx",
        "xxxxxxxxxxxxx",
        "xBBBBBBBBBBBx",
        "xBBBBBBBBBBBx",
        "xBBBBBBBBBBBx",
        "xBBBBBBBBBBBx",
        "xBBBBBBBBBBBx",
        "xbBBBBBBBBBbx",
        ".xbBBBBBBBbx.",
        ".xbbBBBBBbbx.",
        "..xbbbbbbbx..",
        "...xxxxxxx...",
    ]
    m = {"x": INK, "L": col("dream_08"), "R": FACE_LO, "B": FACE, "b": LIP, ".": (0, 0, 0, 0)}
    im = Image.new("RGBA", (13, H), (0, 0, 0, 0))
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            im.putpixel((x, y + 1), m[ch])
    im.putpixel((3, 3), col("dream_09"))  # the lit button's highlight
    return im


def arrow() -> Image.Image:
    rows = ["...x.", "..xx.", ".xxxx", "xxxxx", ".xxxx", "..xx.", "...x."]
    im = Image.new("RGBA", (5, 7), (0, 0, 0, 0))
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if ch == "x":
                im.putpixel((x, y), col("golem_ivory"))
    return im


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for name, im in (("cap", cap()), ("mouse", mouse()), ("arrow", arrow())):
        p = OUT / f"{name}.png"
        im.save(p)
        kit.record(p, "tools/r21/b_prompt_art.py", ["code: drawn key cap / mouse / arrow"])
        print("wrote", p.relative_to(ROOT), im.size)


if __name__ == "__main__":
    main()
