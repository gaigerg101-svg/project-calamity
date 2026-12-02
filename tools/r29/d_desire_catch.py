"""Lane D, the catch take 2 (the critic, 12:55: "the fist seems to grab his head ... a puppet in a party hat"). By hand, 0 generations:
  1. the dangling dark thing under Desire's fist (the model drew it holding an object) is erased; the sleeve keeps its outline;
  2. Desire's fingers wrap his wrist: a small front piece (desire_grip_front.png, 7x6) drawn IN FRONT of him, a dark outline band across
     his sleeve with four finger joints, so his own hand shows small above the grip;
  3. (in the scene) he hangs in his OWN drawing: grapple_hang_ledge (arm straight up, head under the arm), not the `hang` clip.
usage: python tools/r29/d_desire_catch.py [--cast]   (reads assets/story/desire_new/cand/*_take1.png)
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
D = ROOT / "assets/story/desire_new"
OUTLINE = (0x08, 0x06, 0x06, 255)
SKIN = {"a": OUTLINE, "r": (0xCC, 0xB4, 0x9A, 255), "s": (0xDF, 0xD4, 0xB3, 255), "p": (0xAB, 0x98, 0x7B, 255),
        "o": (0x94, 0x86, 0x79, 255), ".": (0, 0, 0, 0)}
GRIP_FRONT = [
    ".aaaaa.",
    "arsrrpa",
    "aoaoaoa",
    "arrrrpa",
    "apopooa",
    ".aaaaa.",
]


def clean(src: Path, dst: Path) -> None:
    im = Image.open(src).convert("RGBA")
    px = im.load()
    for y in range(53, 66):
        for x in range(22, 32):
            px[x, y] = (0, 0, 0, 0)
        if px[32, y][3]:
            px[32, y] = OUTLINE
    im.save(dst)


def main() -> int:
    clean(D / "cand/desire_catch_take1.png", D / "desire_catch.png")
    clean(D / "cand/desire_catch_offer_take1.png", D / "desire_catch_offer.png")
    g = Image.new("RGBA", (7, 6), (0, 0, 0, 0))
    for y, row in enumerate(GRIP_FRONT):
        for x, ch in enumerate(row):
            g.putpixel((x, y), SKIN[ch])
    g.save(D / "desire_grip_front.png")
    return 0




# The cast take 2 (the critic: "the raised hand too big, the wrist crooked, the fingers noisy: shrink it to the open palm's scale"):
# rows 6-15 above the forearm erased and a 7x7 open hand drawn on the forearm's top (fingers up, a little spread), in Desire's skin ramp.
CAST_HAND = [
    ".a.a.a.",
    "ananana",
    "annnnna",
    "annmnna",
    ".annnka",
    ".amnna.",
]
CAST_AT = (40, 10)


def cast_fix() -> None:
    im = Image.open(D / "cand/desire_cast_take1.png").convert("RGBA")
    px = im.load()
    for y in range(4, 16):
        for x in range(34, 52):
            px[x, y] = (0, 0, 0, 0)
    ramp = {"a": (0x02, 0x01, 0x01, 255), "n": (0xCC, 0xB2, 0x94, 255), "m": (0xA5, 0x95, 0x7C, 255), "k": (0x8D, 0x71, 0x54, 255)}
    for dy, row in enumerate(CAST_HAND):
        for dx, ch in enumerate(row):
            if ch in ramp:
                px[CAST_AT[0] + dx, CAST_AT[1] + dy] = ramp[ch]
    im.save(D / "desire_cast.png")


if __name__ == "__main__" and "--reach" not in sys.argv:
    if "--cast" in sys.argv:
        cast_fix()
        sys.exit(0)
    sys.exit(main())


# The catch take 2b (the strip: at 1x he hung against its robe and read as a lump): its arm reaches 12 px further: the fist (x 24-30,
# rows 44-53) moves left by EXT and a bare forearm (4 px: outline, two skin tones, shade, outline) joins it to the sleeve.
EXT = 12
ARM = {46: (0x08, 0x06, 0x06, 255), 47: (0xCC, 0xB4, 0x9A, 255), 48: (0xAB, 0x98, 0x7B, 255), 49: (0x94, 0x86, 0x79, 255),
       50: (0x7C, 0x6B, 0x5D, 255), 51: (0x08, 0x06, 0x06, 255)}  # skin, a step darker than the sleeve (the first take read as a cream pipe)


def reach(path: Path) -> None:
    im = Image.open(path).convert("RGBA")
    src = im.copy().load()
    px = im.load()
    for y in range(42, 55):
        for x in range(10, 31):
            px[x, y] = (0, 0, 0, 0)
    for y in range(42, 55):
        for x in range(22, 31):
            if src[x, y][3]:
                px[x - EXT, y] = src[x, y]
    for y, c in ARM.items():
        for x in range(31 - EXT, 31):
            px[x, y] = c
    im.save(path)


# Take 2b (the critic, 14:10: "no fingers closing on his wrist"): the front piece is a hand drawn wrapping a wrist seen from the side:
# its knuckles on the right (toward its forearm), four fingers crossing over the front of his wrist as 1 px skin bands with shade gaps.
GRIP_HAND = [  # 2c: two finger bands across his sleeve, no outline box (the 5x6 boxed piece read as a striped box on his chest)
    "rrrp",
    "kook",
    "rrrp",
]


def grip_front() -> None:
    ramp = {"a": (0x08, 0x06, 0x06, 255), "r": (0xCC, 0xB4, 0x9A, 255), "p": (0xAB, 0x98, 0x7B, 255),
            "o": (0x94, 0x86, 0x79, 255), "k": (0x7C, 0x6B, 0x5D, 255)}
    g = Image.new("RGBA", (len(GRIP_HAND[0]), len(GRIP_HAND)), (0, 0, 0, 0))
    for y, row in enumerate(GRIP_HAND):
        for x, ch in enumerate(row):
            if ch in ramp:
                g.putpixel((x, y), ramp[ch])
    g.save(D / "desire_grip_front.png")


if __name__ == "__main__" and "--reach" in sys.argv:
    main()
    reach(D / "desire_catch.png")
    reach(D / "desire_catch_offer.png")
    grip_front()
