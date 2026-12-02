"""Run 35 lane U, item 2: the HUD weapon mock (640x360 native pixels). The scene behind is one of our own walk stills (a mood background only, no shipped art comes from it).

python u_mock_hud.py            -> docs/goal35/ui/hud_mock_sword.png, hud_mock_magic.png, hud_mock_bow.png, hud_mock_before.png
0 words on the HUD (rule U1): the weapon in hand is the biggest, brightest, framed thing; its special is a smaller badge on the frame's corner that fills with mana.
"""
from __future__ import annotations

import os
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(__file__))
from u_ui_lib import Canvas, ROOT, rgb  # noqa: E402

OUT = "docs/goal35/ui/"
SCENE = os.path.join("C:/Users/gaige/calamity-demo-3-r34u", "proofs/r34/u/gg6_h5/4_forest_attack_cap.png")
ICONS = {"sword": "assets/ui/icons/r10/ferrum.png", "magic": "assets/ui/icons/r35/staff.png", "bow": "assets/ui/icons/r10/sagitta.png"}
SPECIALS = {"sword": "assets/ui/icons/specials/sword_dash_slash_16.png", "magic": "assets/ui/icons/specials/magic_beam_16.png", "bow": "assets/ui/icons/specials/bow_laser_16.png"}


def scene() -> Canvas:
    c = Canvas("ink")
    im = Image.open(SCENE).convert("RGB")
    # paint over the old HUD and the dialogue with the scene's own pixels from lower down (a seamless dark band)
    patch = im.crop((0, 52, 330, 96))
    im.paste(patch, (0, 0))
    im.paste(im.crop((262, 282, 312, 326)), (200, 282))  # the "ATTACK" cap on the floor: not part of this mock
    c.img = im
    from PIL import ImageDraw
    c.d = ImageDraw.Draw(c.img)
    c.d.fontmode = "1"
    return c


def bars(c: Canvas, x: int, y: int) -> None:
    """The health and mana bars as they are today (6 hit points, mana a third full), at the right of the weapon cluster."""
    c.rect(x, y, 98, 11, "ink", "lav")
    for i in range(6):
        c.rect(x + 2 + i * 16, y + 2, 14, 7, "f3")
        c.rect(x + 2 + i * 16, y + 2, 14, 2, "f4")
    c.rect(x, y + 15, 98, 8, "ink", "lav")
    c.rect(x + 2, y + 17, 36, 4, "a3")
    c.rect(x + 2, y + 17, 36, 1, "a4")


def weapon_cluster(c: Canvas, kind: str, mana_frac: float = 0.6, x: int = 8, y: int = 8) -> None:
    # the weapon in hand: 30x30, bright 2 px frame, a lit plate; the biggest thing in the HUD
    c.rect(x, y, 30, 30, "ink")
    c.rect(x + 1, y + 1, 28, 28, "white")
    c.rect(x + 3, y + 3, 24, 24, "dusk")
    c.rect(x + 3, y + 3, 24, 1, "cloth")
    c.paste_icon(ICONS[kind], x + 6, y + 6)
    # its special: a ROUND vessel on the frame's lower-right corner (a circle is not a weapon: a stranger took the square badge for a spare weapon).
    # It fills from the bottom with mana (the part not yet paid for is dark); the move's glyph is etched on it in one pale tone.
    cx, cy, r = x + 33, y + 28, 11
    c.disc(cx, cy, r, fill="ink")
    c.disc(cx, cy, r - 1, fill="night", line="lav", ring=1)
    level = round(2 * (r - 2) * mana_frac)  # px of liquid, from the bottom of the vessel up
    top_y = cy + (r - 2) - level
    for yy in range(cy - r, cy + r + 1):
        for xx in range(cx - r, cx + r + 1):
            d = ((xx + 0.5 - cx) ** 2 + (yy + 0.5 - cy) ** 2) ** 0.5
            if d <= r - 2 and yy >= top_y:
                c.px(xx, yy, "a4" if yy == top_y else ("a3" if yy < top_y + 3 else "a2"))
    # the glyph, etched: dark over the liquid, pale over the empty part (one tone each, so it reads on both)
    gl = Image.open(os.path.join(ROOT, SPECIALS[kind])).convert("RGBA")
    gp = gl.load()
    for j in range(gl.height):
        for i in range(gl.width):
            if gp[i, j][3]:
                yy = cy - 8 + j
                c.px(cx - 8 + i, yy, "ink" if yy >= top_y else "steel")


def after(kind: str, mana_frac: float = 0.6) -> str:
    c = scene()
    # the plate: ink back, a brass-free steel rim so the cluster reads on the dark forest
    c.rect(4, 4, 168, 46, "night", "cloth")
    weapon_cluster(c, kind, mana_frac, 8, 8)
    bars(c, 58, 12)
    # one Ichor counter under the plate, as today (a number, 0 words)
    return c.save(OUT + "hud_mock_%s.png" % kind)


def before() -> str:
    c = Canvas("ink")
    im = Image.open(SCENE).convert("RGB")
    patch = im.crop((330, 52, 640, 96))  # only the dialogue line is hidden: the old HUD stays as GG sees it
    im.paste(patch, (100, 0))
    c.img = im
    return c.save(OUT + "hud_mock_before.png")


if __name__ == "__main__":
    for k in ("sword", "magic", "bow"):
        print(after(k))
    print(before())
