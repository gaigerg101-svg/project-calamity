#!/usr/bin/env python3
"""Stand-in hero strip for the movement lab (kickoff P1: "a 16x48 block is fine").
A block figure with a head, a facing eye and a scarf so motion reads in GIFs.
Cells are 32x48, feet on the bottom row, figure centred. Faces right (flip_h for left).

Writes rooms/test/standin_hero.png + rooms/test/standin_hero.json (frame names).
Test art only: it never goes in assets/approved/.
"""
from __future__ import annotations

import json
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
W, H = 32, 48
OUT = (0x14, 0x12, 0x1c, 255)    # outline
COAT = (0x34, 0x44, 0x78, 255)
COAT_L = (0x4c, 0x62, 0xa0, 255)
PANTS = (0x22, 0x22, 0x34, 255)
SKIN = (0xe0, 0xa8, 0x80, 255)
HAIR = (0x5a, 0x30, 0x20, 255)
SCARF = (0xff, 0x8a, 0x2a, 255)
EYE = (0x14, 0x12, 0x1c, 255)
BLADE = (0xd9, 0x4a, 0x4a, 255)
WHITE = (0xf4, 0xf0, 0xe8, 255)


def rect(img: Image.Image, x0: int, y0: int, x1: int, y1: int, c) -> None:
    """Filled rect, inclusive coords, clipped."""
    for y in range(max(0, y0), min(H, y1 + 1)):
        for x in range(max(0, x0), min(W, x1 + 1)):
            img.putpixel((x, y), c)


def figure(lean: int = 0, height: int = 48, width: int = 16, legs: str = "stand",
           hands_up: bool = False, scarf_back: int = 3, blade_down: bool = False,
           flash: bool = False) -> Image.Image:
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    cx = W // 2 + lean
    top = H - height
    x0 = cx - width // 2
    x1 = x0 + width - 1
    head_h = 10
    leg_h = max(6, height // 3)
    # outline box for body + head
    rect(img, x0 + 2, top, x1 - 2, top + head_h, OUT)
    rect(img, x0, top + head_h - 1, x1, H - leg_h, OUT)
    # head
    rect(img, x0 + 3, top + 1, x1 - 3, top + head_h - 1, SKIN)
    rect(img, x0 + 3, top + 1, x1 - 3, top + 3, HAIR)
    rect(img, x1 - 5, top + 5, x1 - 5, top + 6, EYE)  # eye on the facing side
    # coat
    rect(img, x0 + 1, top + head_h, x1 - 1, H - leg_h - 1, COAT)
    rect(img, x0 + 1, top + head_h, x0 + 3, H - leg_h - 1, COAT_L)
    # scarf
    rect(img, x0 + 1, top + head_h, x1 - 1, top + head_h + 1, SCARF)
    rect(img, x0 - scarf_back, top + head_h, x0, top + head_h + 1, SCARF)
    # legs
    ly = H - leg_h
    if legs == "stand":
        rect(img, x0 + 2, ly, x0 + 6, H - 1, OUT); rect(img, x0 + 3, ly, x0 + 5, H - 2, PANTS)
        rect(img, x1 - 6, ly, x1 - 2, H - 1, OUT); rect(img, x1 - 5, ly, x1 - 3, H - 2, PANTS)
    elif legs == "stride_a":
        rect(img, x0 - 1, ly, x0 + 3, H - 1, OUT); rect(img, x0, ly, x0 + 2, H - 2, PANTS)
        rect(img, x1 - 2, ly, x1 + 2, H - 1, OUT); rect(img, x1 - 1, ly, x1 + 1, H - 2, PANTS)
    elif legs == "stride_b":
        rect(img, x0 + 4, ly, x1 - 4, H - 1, OUT); rect(img, x0 + 5, ly, x1 - 5, H - 2, PANTS)
    elif legs == "tuck":
        rect(img, x0 + 2, ly, x1 - 2, ly + leg_h // 2, OUT); rect(img, x0 + 3, ly, x1 - 3, ly + leg_h // 2 - 1, PANTS)
    if hands_up:
        rect(img, x1 - 3, top - 4, x1, top + 2, OUT); rect(img, x1 - 2, top - 3, x1 - 1, top + 1, SKIN)
    if blade_down:
        rect(img, cx - 1, H - 10, cx + 1, H - 1, OUT); rect(img, cx, H - 9, cx, H - 2, BLADE)
    if flash:
        px = img.load()
        for y in range(H):
            for x in range(W):
                if px[x, y][3] and px[x, y] != OUT:
                    px[x, y] = WHITE
    return img


def ball(phase: int) -> Image.Image:
    """Roll: a 20x22 tucked ball, a stripe that turns with the phase."""
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    x0, x1, y0, y1 = 6, 25, 26, 47
    rect(img, x0 + 2, y0, x1 - 2, y1, OUT)
    rect(img, x0, y0 + 2, x1, y1 - 2, OUT)
    rect(img, x0 + 2, y0 + 1, x1 - 2, y1 - 1, COAT)
    rect(img, x0 + 1, y0 + 3, x1 - 1, y1 - 3, COAT)
    stripes = [(x0 + 3, y0 + 1, x0 + 5, y1 - 1), (x0 + 1, y0 + 9, x1 - 1, y0 + 11),
               (x1 - 5, y0 + 1, x1 - 3, y1 - 1), (x0 + 1, y1 - 7, x1 - 1, y1 - 5)]
    sx0, sy0, sx1, sy1 = stripes[phase % 4]
    rect(img, sx0, sy0, sx1, sy1, SCARF)
    return img


def main() -> int:
    frames: list[tuple[str, Image.Image]] = [
        ("idle_0", figure()), ("idle_1", figure(height=47)),
        ("run_0", figure(lean=1, legs="stride_a", scarf_back=4)), ("run_1", figure(lean=1, height=47, legs="stride_b", scarf_back=5)),
        ("run_2", figure(lean=1, legs="stride_a", scarf_back=4)), ("run_3", figure(lean=1, height=47, legs="stride_b", scarf_back=5)),
        ("dash_0", figure(lean=2, height=46, legs="stride_a", scarf_back=6)),
        ("skid_0", figure(lean=-2, height=45, legs="stride_a", scarf_back=1)),
        ("jumpsquat_0", figure(height=42, width=18)),
        ("rise_0", figure(legs="tuck", scarf_back=2)),
        ("apex_0", figure(height=46, legs="tuck", scarf_back=4)),
        ("fall_0", figure(legs="stride_b", scarf_back=1)),
        ("land_0", figure(height=42, width=18)),
        ("roll_0", ball(0)), ("roll_1", ball(1)), ("roll_2", ball(2)), ("roll_3", ball(3)),
        ("mantle_0", figure(height=44, hands_up=True, legs="tuck")), ("mantle_1", figure(height=40, width=18, legs="tuck")),
        ("pogo_0", figure(legs="tuck", blade_down=True)),
        ("hurt_0", figure(flash=True)),
    ]
    strip = Image.new("RGBA", (W * len(frames), H), (0, 0, 0, 0))
    for i, (_, f) in enumerate(frames):
        strip.paste(f, (i * W, 0))
    out = ROOT / "rooms/test/standin_hero.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    strip.save(out)
    meta = {"cell": [W, H], "frames": [n for n, _ in frames]}
    (ROOT / "rooms/test/standin_hero.json").write_text(json.dumps(meta, indent=1) + "\n", encoding="utf-8")
    print(f"wrote {out.relative_to(ROOT)} ({len(frames)} frames)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
