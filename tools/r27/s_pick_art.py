"""Run 27 lane S: the class pick's three silhouettes (assets/npc/pick/<class>_ink.png + <class>_rim.png).
Each is one of the hero's own drawings (the frozen PixelLab body, never redrawn) filled with ink, with a 1 px rim outside it (white: the game
tints it by modulate, the opal cycle on the chosen one). Native size; alpha 0/255 only.
python tools/r27/s_pick_art.py"""
import os
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, "assets", "approved", "hero_pl")
OUT = os.path.join(ROOT, "assets", "npc", "pick")
INK = (11, 9, 18, 255)
# class -> (strip, cell w, cell h, drawing)
POSES = {
    "sword": ("parry_ferrum.png", 64, 64, 1),
    "magic": ("magic_starfall.png", 64, 64, 2),  # both hands raised: reads as calling power (the cast_two crouch was 34 px, too small)
    "bow": ("bow_draw.png", 96, 80, 1),
}
PAD = 2
# class -> (weapon sheet, atlas cell, the body drawing's anchor): the weapon cell's anchor (40, 61) goes on the body's anchor
WEAPON = {
    "sword": ("ferrum_t1.png", 50, (32, 59)),
    "bow": ("sagitta.png", 2, "hand"),  # the bow's grip (weapon_base ~(55, 26) in its cell) on his front fist
}


def main() -> None:
    os.makedirs(OUT, exist_ok=True)
    for key, (strip, w, h, i) in POSES.items():
        im = Image.open(os.path.join(SRC, strip)).convert("RGBA").crop((i * w, 0, i * w + w, h))
        if key in WEAPON:  # his weapon layer for that drawing, laid on by the two anchors (the game's own sheets, as the game draws them)
            sheet, idx, anc = WEAPON[key]
            ax, ay = ("h", "a") if anc == "hand" else anc
            wim = Image.open(os.path.join(ROOT, "assets", "approved", "weapons", sheet)).convert("RGBA")
            cell = wim.crop(((idx % 25) * 80, (idx // 25) * 64, (idx % 25) * 80 + 80, (idx // 25) * 64 + 64))
            big = Image.new("RGBA", (w + 64, h + 64), (0, 0, 0, 0))
            big.alpha_composite(im, (32, 32))
            if (ax, ay) == ("h", "a"):  # "hand": the grip on the front fist (the rightmost body pixel above the belt)
                fx, fy = max(((x, y) for y in range(20, 60) for x in range(w) if im.getpixel((x, y))[3] > 0), key=lambda p: p[0])
                big.alpha_composite(cell, (32 + fx - 54, 32 + fy - 26))
            else:
                big.alpha_composite(cell, (32 + ax - 40, 32 + ay - 61))
            im = big
        bb = im.getbbox()
        im = im.crop(bb)
        cw, ch = im.size[0] + PAD * 2, im.size[1] + PAD * 2
        ink = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
        rim = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
        a = im.split()[3].load()
        solid = set()
        for y in range(im.size[1]):
            for x in range(im.size[0]):
                if a[x, y] >= 128:
                    solid.add((x + PAD, y + PAD))
        for (x, y) in solid:
            ink.putpixel((x, y), INK)
        for (x, y) in solid:
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                p = (x + dx, y + dy)
                if p not in solid and 0 <= p[0] < cw and 0 <= p[1] < ch:
                    rim.putpixel(p, (255, 255, 255, 255))
        ink.save(os.path.join(OUT, key + "_ink.png"))
        rim.save(os.path.join(OUT, key + "_rim.png"))
        print(key, ink.size)


if __name__ == "__main__":
    main()
