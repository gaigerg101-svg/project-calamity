"""Run 62 lane M: the map's grey-box at 640x360 (the paper's picture). Layout numbers are the ones in docs/goal62/MAP_DESIGN.md
and data/map/route.json. Usage: python tools/r62m/greybox.py <out_dir> [state]  (state: mid = his copy, Wasteland; fresh; done)"""
import sys, os
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
BODY = ImageFont.truetype(os.path.join(ROOT, "assets/ui/fonts/m5x7.ttf"), 16)
TITLE = ImageFont.truetype(os.path.join(ROOT, "assets/approved/fonts/NotJamBlkltr16.ttf"), 16)
CX = [64, 166, 268, 370, 472, 574]
EMB_Y = 132; BOSS_Y = 70; NAME_Y = 170; HERE_Y = 182
PANEL = (16, 206, 624, 302)
INK = (11, 9, 18); NIGHT = (26, 21, 38); DUSK = (46, 39, 66); LAV = (118, 108, 152); STEEL = (181, 180, 208); WHITE = (248, 242, 224)
OPAL = [(232, 238, 248), (126, 232, 240), (180, 140, 255), (240, 160, 200)]
AREAS = [
    ("HOME", "HOME VALLEY", None, "-", "-", "WEAPON, DASH, PARRY"),
    ("FOREST", "THE ICHOR FOREST", None, "-", "WEAPON", "ICHOR, LEVELS"),
    ("THE DEEP", "THE DEEP", "THE ROT SERPENT", "THE ROT SERPENT", "DASH  SHIFT,  PARRY  F", "DOUBLE JUMP,  GRAPPLE  E"),
    ("THE SNOW", "THE SNOW", "RIMEFANG", "RIMEFANG", "DOUBLE JUMP,  GRAPPLE  E", "THE ROAD EAST"),
    ("WASTELAND", "THE WASTELAND", "THE IRON PROCESSION", "THE IRON PROCESSION", "GRAPPLE  E", "THE ROAD TO CAIRNSPIRE"),
    ("CAIRNSPIRE", "CAIRNSPIRE", "THE HEADMASTER", "THE HEADMASTER", "LEVEL 7", "END OF CHAPTER 1"),
]


def text(d, xy, s, font, fill, anchor="la"):
    d.fontmode = "1"
    d.text(xy, s, font=font, fill=fill, anchor=anchor)


def draw(state: str) -> Image.Image:
    here = {"fresh": 0, "mid": 4, "done": 5}[state]
    beaten = {"fresh": set(), "mid": {2, 3}, "done": {2, 3, 4, 5}}[state]
    nxt = {"fresh": 2, "mid": 4, "done": -1}[state]
    sel = here
    im = Image.new("RGB", (640, 360), NIGHT)
    d = ImageDraw.Draw(im)
    # the illustration's place (D): six land bands left to right, flat greys in the grey-box
    for i, cx in enumerate(CX):
        x0 = 0 if i == 0 else (CX[i - 1] + cx) // 2
        x1 = 640 if i == 5 else (cx + CX[i + 1]) // 2
        g = 34 + (i % 2) * 8
        d.rectangle((x0, 30, x1 - 1, 200), fill=(g, g - 4, g + 14))
    text(d, (16, 8), "MAP", TITLE, WHITE)
    text(d, (624, 12), "M  CLOSE", BODY, STEEL, "ra")
    # the road (code-drawn, 3 px, solid): walked = white, ahead = lavender
    for i in range(5):
        col = WHITE if i < here else DUSK if i > here else LAV
        d.rectangle((CX[i] + 32, EMB_Y - 1, CX[i + 1] - 32, EMB_Y + 1), fill=col)
    for i, a in enumerate(AREAS):
        cx = CX[i]
        # emblem 64x64
        d.rectangle((cx - 32, EMB_Y - 32, cx + 31, EMB_Y + 31), fill=(70, 64, 92) if i <= here else (52, 46, 70), outline=STEEL)
        text(d, (cx, EMB_Y - 4), "EMBLEM", BODY, LAV, "mm")
        text(d, (cx, EMB_Y + 8), "64x64", BODY, LAV, "mm")
        if a[2]:
            lit = i == nxt
            box = (cx - 16, BOSS_Y - 16, cx + 15, BOSS_Y + 15)
            if lit:  # the next goal: a 2 px lit ring (cyan-white, never gold)
                d.rectangle((box[0] - 3, box[1] - 3, box[2] + 3, box[3] + 3), outline=OPAL[1], width=2)
            d.rectangle(box, fill=(96, 40, 70) if not (i in beaten) else (60, 56, 72), outline=STEEL)
            text(d, (cx, BOSS_Y), "BOSS", BODY, WHITE if i not in beaten else LAV, "mm")
            if i in beaten:  # beaten: a bone-white X over the dimmed icon
                d.line((box[0] + 3, box[1] + 3, box[2] - 3, box[3] - 3), fill=WHITE, width=2)
                d.line((box[0] + 3, box[3] - 3, box[2] - 3, box[1] + 3), fill=WHITE, width=2)
            d.line((cx, BOSS_Y + 17, cx, EMB_Y - 34), fill=DUSK)
        text(d, (cx, NAME_Y), a[0], BODY, WHITE if i <= here else STEEL, "ma")
    # you are here: an opal ring (the eye's cycle: silver-white, cyan, violet, rose) + the words
    cx = CX[here]
    for k, c in enumerate(OPAL):
        r = 36 + (k % 2)
        d.rectangle((cx - r - k, EMB_Y - r - k, cx + r - 1 + k, EMB_Y + r - 1 + k), outline=c) if k < 2 else None
    d.rectangle((cx - 37, EMB_Y - 37, cx + 36, EMB_Y + 36), outline=OPAL[1], width=2)
    text(d, (cx, HERE_Y), "YOU ARE HERE", BODY, OPAL[1], "ma")
    # the selection cursor: corner ticks on the selected emblem
    # the panel: the selected area's three lines
    d.rectangle(PANEL, fill=INK, outline=LAV)
    a = AREAS[sel]
    text(d, (PANEL[0] + 12, PANEL[1] + 8), a[1], TITLE, WHITE)
    status = "YOU ARE HERE" if sel == here else ("BEATEN" if sel in beaten else "NEXT" if sel == nxt else "AHEAD")
    text(d, (PANEL[2] - 12, PANEL[1] + 12), status, BODY, OPAL[1] if sel == here else STEEL, "ra")
    for j, (lab, val) in enumerate((("BOSS", a[3]), ("NEED", a[4]), ("GIVES", a[5]))):
        y = PANEL[1] + 40 + j * 18
        text(d, (PANEL[0] + 12, y), lab, BODY, STEEL)
        text(d, (PANEL[0] + 72, y), val, BODY, WHITE)
    text(d, (16, 340), "A D   SELECT     CLICK   SELECT     M   CLOSE", BODY, LAV)
    text(d, (624, 340), "GREY BOX r62m", BODY, DUSK, "ra")
    return im


if __name__ == "__main__":
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    for st in (sys.argv[2:] or ["fresh", "mid", "done"]):
        im = draw(st)
        im.save(os.path.join(out, "map_greybox_%s_1x.png" % st))
        im.resize((1920, 1080), Image.NEAREST).save(os.path.join(out, "map_greybox_%s_3x.png" % st))
    print("ok", out)
