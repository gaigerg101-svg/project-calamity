"""Run 38 U: the skill tree MOCK at 640x360 (design reference only: the game draws it in GDScript from the same numbers; nothing here ships as art).
usage: python tools/r38u/tree_mock.py [movement|bow|other] -> docs/goal38/ui/tree_mock_<page>.png (+ _3x)"""
import sys, os, random, math
from PIL import Image, ImageDraw, ImageFont, ImageFilter
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
def C(h): h = h.lstrip("#"); return tuple(int(h[i:i+2], 16) for i in (0, 2, 4)) + (255,)
INK, NIGHT, DUSK, CLOTH, DIM, SOFT, CREAM = C("0b0912"), C("1a1526"), C("2e2742"), C("4a4166"), C("766c98"), C("b5b4d0"), C("f8f2e0")
GOLD_LOW, GOLD_MID, GOLD, GOLD_HI = C("8a4410"), C("e08a14"), C("ffc934"), C("fff08a")
WARN, GOOD = C("e0314a"), C("86e03a"); LEATHER_DARK, LEATHER, LEATHER_TAN = C("3b221f"), C("6b4230"), C("9c6a42")
ACCENT = {"sword": C("b5b4d0"), "staff": C("8f80f0"), "bow": C("2ed0be"), "move": C("f8f2e0"), "other": C("ff7a66")}
FONT = ImageFont.truetype(os.path.join(ROOT, "assets/ui/fonts/m5x7.ttf"), 16)
S = 36  # node frame size
def ICON(n): return Image.open(os.path.join(ROOT, "assets/ui/r36/icons", n + ".png")).convert("RGBA")
def tint(c, k): return tuple(min(255, int(c[i] * (1 - k) + 255 * k)) for i in range(3)) + (255,)
def dark(c, k=.34): return tuple(int(c[i] * k + 14) for i in range(3)) + (255,)

def text(im, xy, s, col, anchor="la"):
    d = ImageDraw.Draw(im); d.fontmode = "1"; d.text(xy, s, font=FONT, fill=col, anchor=anchor)

def recolor(ic, sat, val, add=(0, 0, 0)):
    out = ic.copy(); px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            r, g, b, a = px[x, y]
            if a == 0: continue
            l = 0.3 * r + 0.59 * g + 0.11 * b
            r, g, b = (l + (r - l) * sat) * val + add[0], (l + (g - l) * sat) * val + add[1], (l + (b - l) * sat) * val + add[2]
            px[x, y] = (min(255, int(r)), min(255, int(g)), min(255, int(b)), 255)
    return out
def derive_locked(ic): return recolor(ic, .25, .38, (12, 10, 24))   # the game does the same per pixel
def derive_dim(ic): return recolor(ic, .8, .62)

def shape_mask(kind, w=S, h=S):
    m = Image.new("1", (w, h), 0); d = ImageDraw.Draw(m); c = w // 2
    if kind == "sword":   d.polygon([(6, 0), (w-7, 0), (w-1, 6), (w-1, h-7), (w-7, h-1), (6, h-1), (0, h-7), (0, 6)], fill=1)
    elif kind == "staff": d.ellipse([0, 0, w-1, h-1], fill=1)
    elif kind == "bow":   d.polygon([(c-1, 0), (c, 0), (w-1, 9), (w-1, h-10), (c, h-1), (c-1, h-1), (0, h-10), (0, 9)], fill=1)
    elif kind == "move":  d.rounded_rectangle([3, 3, w-4, h-4], radius=9, fill=1); d.polygon([(0, 9), (5, 6), (5, 20), (0, 17)], fill=1); d.polygon([(w-1, 9), (w-6, 6), (w-6, 20), (w-1, 17)], fill=1)
    else:                 d.polygon([(1, 0), (w-2, 0), (w-1, 3), (w-1, h//2), (c, h-1), (0, h//2), (0, 3)], fill=1)
    return m
def erode(m): return m.convert("L").filter(ImageFilter.MinFilter(3)).point(lambda v: 255 if v > 128 else 0).convert("1")
def dilate(m): return m.convert("L").filter(ImageFilter.MaxFilter(3)).point(lambda v: 255 if v > 128 else 0)

def glow(im, cx, cy, col, r=34):
    """the selected node is a light source: ordered-dither glow of its accent over the page (alpha 0/255 only)"""
    px = im.load(); bay = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]
    for y in range(cy - r, cy + r):
        for x in range(cx - r, cx + r):
            if not (70 < x < 420 and 34 < y < 340): continue
            dd = math.hypot(x - cx, (y - cy) * 1.1)
            if dd < r and (1 - dd / r) * 16 * .55 > bay[y & 3][x & 3]:
                p = px[x, y]; px[x, y] = tuple(int(p[i] * .6 + col[i] * .4) for i in range(3)) + (255,)

def node(im, cx, cy, kind, icon, state, accent, selected=False, label=None, cost=None):
    """state: owned | buy | short | locked"""
    m = shape_mask(kind); inner = erode(m); inner2 = erode(inner); x0, y0 = cx - S // 2, cy - S // 2
    rim = {"owned": accent, "buy": CREAM, "short": CREAM, "locked": CLOTH}[state]
    body = {"owned": dark(accent, .30), "buy": NIGHT, "short": NIGHT, "locked": INK}[state]
    ol = Image.new("1", (S + 2, S + 2), 0); ol.paste(m, (1, 1)); im.paste(INK, (x0 - 1, y0 - 1), dilate(ol))
    im.paste(rim, (x0, y0), m); im.paste(DUSK if state != "owned" else tint(accent, .15), (x0, y0), inner); im.paste(body, (x0, y0), inner2)
    d = ImageDraw.Draw(im)
    ic = ICON(icon); ic = derive_locked(ic) if state == "locked" else ic
    im.alpha_composite(ic, (cx - 16, cy - 16))
    if state == "owned":  # tick plate bottom right
        d.rectangle([x0 + S - 10, y0 + S - 10, x0 + S - 1, y0 + S - 1], fill=INK); d.rectangle([x0 + S - 9, y0 + S - 9, x0 + S - 2, y0 + S - 2], fill=accent)
        for (a, b) in [(S-8, S-6), (S-7, S-5), (S-6, S-4), (S-5, S-5), (S-4, S-6), (S-3, S-7)]: im.putpixel((x0 + a, y0 + b), INK)
    if state in ("buy", "short"):  # a steady lit notch on each side: buyable reads by light, not by colour
        for (a, b) in [(S // 2, 0), (S // 2 - 1, 0), (S // 2, S - 1), (S // 2 - 1, S - 1), (0, S // 2), (S - 1, S // 2)]: im.putpixel((x0 + a, y0 + b), GOLD_HI if state == "buy" else WARN)
    if selected:
        for (ax, ay, dx, dy) in [(x0 - 4, y0 - 4, 1, 1), (x0 + S + 3, y0 - 4, -1, 1), (x0 - 4, y0 + S + 3, 1, -1), (x0 + S + 3, y0 + S + 3, -1, -1)]:
            for k in range(6): im.putpixel((ax + dx * k, ay), CREAM); im.putpixel((ax, ay + dy * k), CREAM)
    if label: text(im, (cx, cy + 21), label, CREAM if state != "locked" else DIM, "ma")
    if cost is not None:
        col = GOLD_HI if state == "buy" else (WARN if state == "short" else DIM)
        s = str(cost); wt = int(FONT.getlength(s)); x = cx - (wt + 7) // 2
        d.rectangle([x, cy + 34, x + 3, cy + 38], fill=GOLD_MID if state != "locked" else GOLD_LOW); d.rectangle([x + 1, cy + 32, x + 2, cy + 33], fill=GOLD if state != "locked" else GOLD_LOW)
        text(im, (x + 6, cy + 30), s, col)

def groove(im, p0, p1, lit, accent):
    """carved groove: 3 px, ink channel + 1 px lit edge; accent-lit up to the last owned node. Axis-aligned (a drawn book)."""
    d = ImageDraw.Draw(im); (x0, y0), (x1, y1) = p0, p1
    if y0 == y1:
        xa, xb = sorted((x0, x1)); d.rectangle([xa, y0 - 2, xb, y0 + 2], fill=INK); d.rectangle([xa, y0 - 1, xb, y0 + 1], fill=DUSK)
        d.line([xa, y0, xb, y0], fill=(tint(accent, .1) if lit else CLOTH)); d.line([xa, y0 - 1, xb, y0 - 1], fill=(accent if lit else DUSK))
    else:
        ya, yb = sorted((y0, y1)); d.rectangle([x0 - 2, ya, x0 + 2, yb], fill=INK); d.rectangle([x0 - 1, ya, x0 + 1, yb], fill=DUSK)
        d.line([x0, ya, x0, yb], fill=(tint(accent, .1) if lit else CLOTH)); d.line([x0 - 1, ya, x0 - 1, yb], fill=(accent if lit else DUSK))

def frame_and_page(im, box, ring=True):
    x0, y0, x1, y1 = box; d = ImageDraw.Draw(im); rnd = random.Random(7); px = im.load()
    for y in range(y0, y1):
        for x in range(x0, x1):
            px[x, y] = DUSK if (((x * 3 + y * 5) % 11 == 0 and rnd.random() < .5) or rnd.random() < .03) else NIGHT
    cxm, cym = (x0 + x1) / 2, (y0 + y1) / 2
    if ring:  # a ring of runes and a sigil behind the nodes: the page has something on it everywhere
        ccx, ccy = int(cxm), int(cym) + 6
        dd = ImageDraw.Draw(im)
        for rx, ry, col in [(158, 126, DUSK), (112, 90, DUSK), (70, 56, DUSK)]:
            dd.ellipse([ccx - rx, ccy - ry, ccx + rx, ccy + ry], outline=col)
        for i in range(0, 360, 10):  # rune ticks on the outer ring
            a = math.radians(i); x = int(ccx + 146 * math.cos(a)); y = int(ccy + 116 * math.sin(a))
            if x0 + 4 < x < x1 - 4 and y0 + 4 < y < y1 - 4: dd.rectangle([x - 1, y - 1, x + 1, y + 1], outline=CLOTH)
        for k in range(12):  # twelve spokes between the rings
            a = math.radians(k * 30 + 15)
            for t in range(116, 146, 2):
                x = int(ccx + t * 1.0 * math.cos(a)); y = int(ccy + t * .8 * math.sin(a))
                if x0 + 4 < x < x1 - 4 and y0 + 4 < y < y1 - 4: px[x, y] = DUSK
    for y in range(y0, y1):  # vignette (ordered dither to ink)
        for x in range(x0, x1):
            e = max(abs(x - cxm) / ((x1 - x0) / 2), abs(y - cym) / ((y1 - y0) / 2))
            if e > .78 and (((x & 1) + 2 * (y & 1)) / 4.0 < (e - .78) * 3.6): px[x, y] = INK
    d.rectangle([x0 - 1, y0 - 1, x1, y1], outline=INK); d.rectangle([x0 - 4, y0 - 4, x1 + 3, y1 + 3], outline=CLOTH); d.rectangle([x0 - 3, y0 - 3, x1 + 2, y1 + 2], outline=DUSK)
    d.rectangle([x0 - 5, y0 - 5, x1 + 4, y1 + 4], outline=INK); d.line([x0 - 4, y0 - 4, x1 + 3, y0 - 4], fill=DIM); d.line([x0 - 4, y0 - 4, x0 - 4, y1 + 3], fill=DIM)
    for (ox, oy, sx, sy) in [(x0 - 5, y0 - 5, 1, 1), (x1 + 4, y0 - 5, -1, 1), (x0 - 5, y1 + 4, 1, -1), (x1 + 4, y1 + 4, -1, -1)]:
        for k in range(10):
            for j in range(3): px[ox + sx * k, oy + sy * j] = LEATHER_TAN if k < 9 else INK; px[ox + sx * j, oy + sy * k] = LEATHER_TAN if k < 9 else INK
        px[ox + sx * 3, oy + sy * 3] = GOLD_LOW; px[ox + sx * 4, oy + sy * 4] = GOLD_MID

def wrap(s, width):
    words = s.split(); row = ""; rows = []
    for w in words:
        if FONT.getlength((row + " " + w).strip()) > width: rows.append(row.strip()); row = w
        else: row += " " + w
    rows.append(row.strip()); return rows

def desc_panel(im, box, name, family, accent, line, stat, req, nxt, cost, have, state_txt, clip_icon="ferrum_t1", keys=("E",), keytxt="near a wall"):
    x0, y0, x1, y1 = box; d = ImageDraw.Draw(im); frame_and_page(im, box, ring=False)
    dither_px = im.load()
    for y in range(y0, y1):
        for x in range(x0, x1): dither_px[x, y] = DUSK if (x + y) % 9 == 0 and y > y0 + 2 else NIGHT
    text(im, (x0 + 9, y0 + 6), name, GOLD_HI); text(im, (x0 + 9, y0 + 16), family, DIM)
    cw = (x0 + 8, y0 + 29, x1 - 8, y0 + 29 + 100)
    d.rectangle([cw[0] - 1, cw[1] - 1, cw[2] + 1, cw[3] + 1], outline=INK)
    for y in range(cw[1], cw[3] + 1):  # the lab: dusk wall fading down to a stone floor
        k = (y - cw[1]) / 100.0; d.line([cw[0], y, cw[2], y], fill=tuple(int(NIGHT[i] * (1 - k) + C("2a2240")[i] * k) for i in range(3)) + (255,))
    d.rectangle([cw[0], cw[3] - 14, cw[2], cw[3]], fill=C("201a32")); d.line([cw[0], cw[3] - 14, cw[2], cw[3] - 14], fill=CLOTH)
    for x in range(cw[0] + 8, cw[2], 22): d.line([x, cw[3] - 14, x - 4, cw[3]], fill=DUSK)
    clip = Image.open(os.path.join(ROOT, "assets/ui/r36/clips/%s.png" % clip_icon)).convert("RGBA").crop((80 * 8, 0, 80 * 9, 80))
    im.alpha_composite(clip, ((cw[0] + cw[2]) // 2 - 40, cw[3] - 80 - 1)); text(im, (cw[0] + 4, cw[1] + 3), "REPLAY", DIM)
    ty = cw[3] + 7
    for r in wrap(line, x1 - x0 - 18): text(im, (x0 + 9, ty), r, CREAM); ty += 9
    ty += 4; d.line([x0 + 9, ty, x1 - 9, ty], fill=CLOTH); ty += 4
    text(im, (x0 + 9, ty), stat[0], SOFT); text(im, (x1 - 9, ty), "%s  ->  %s" % (stat[1], stat[2]), GOOD, "ra"); ty += 11
    text(im, (x0 + 9, ty), "NEEDS", DIM); text(im, (x1 - 9, ty), req, SOFT, "ra"); ty += 10
    text(im, (x0 + 9, ty), "OPENS", DIM); text(im, (x1 - 9, ty), nxt, SOFT, "ra"); ty += 13
    for (lab, frac, col) in [("NOW", stat[3], DIM), ("AFTER", stat[4], accent)]:   # before / after as two bars
        text(im, (x0 + 9, ty - 1), lab, DIM); bx = x0 + 44; bw = x1 - 9 - bx
        d.rectangle([bx - 1, ty, bx + bw, ty + 6], fill=INK); d.rectangle([bx, ty + 1, bx + bw - 1, ty + 5], fill=DUSK); d.rectangle([bx, ty + 1, bx + int((bw - 1) * frac), ty + 5], fill=col); d.line([bx, ty + 1, bx + int((bw - 1) * frac), ty + 1], fill=tint(col, .35))
        ty += 11
    ty += 3
    text(im, (x0 + 9, ty), "USE", DIM)
    kx = x0 + 34
    for k in keys:
        wk = int(FONT.getlength(k)) + 6; d.rectangle([kx, ty - 2, kx + wk, ty + 9], fill=INK); d.rectangle([kx + 1, ty - 1, kx + wk - 1, ty + 8], fill=CLOTH); d.rectangle([kx + 1, ty - 1, kx + wk - 1, ty + 6], fill=DUSK)
        text(im, (kx + 4, ty - 1), k, CREAM); kx += wk + 4
    text(im, (kx + 2, ty), keytxt, SOFT)
    d.rectangle([x0 + 8, y1 - 40, x1 - 8, y1 - 8], fill=INK); d.rectangle([x0 + 9, y1 - 39, x1 - 9, y1 - 9], fill=DUSK); d.rectangle([x0 + 10, y1 - 38, x1 - 10, y1 - 10], fill=NIGHT)
    d.rectangle([x0 + 16, y1 - 31, x0 + 20, y1 - 25], fill=GOLD_MID); d.rectangle([x0 + 17, y1 - 33, x0 + 19, y1 - 32], fill=GOLD)
    text(im, (x0 + 25, y1 - 35), str(cost), GOLD_HI); text(im, (x0 + 25, y1 - 24), "HAVE %d" % have, DIM)
    bx0, bx1 = x1 - 80, x1 - 13
    d.rectangle([bx0, y1 - 35, bx1, y1 - 13], fill=INK); d.rectangle([bx0 + 1, y1 - 34, bx1 - 1, y1 - 14], fill=CREAM); d.rectangle([bx0 + 2, y1 - 33, bx1 - 2, y1 - 15], fill=DUSK)
    text(im, ((bx0 + bx1) // 2, y1 - 29), state_txt, CREAM, "ma")

def page_tabs(im, sel, x=11, y=30):
    kinds = ["sword", "staff", "bow", "move", "other"]; icons = ["ferrum_t1", "arcanum_t1", "sagitta_t1", "gear_gale", "gear_lantern"]; names = ["SWORD", "STAFF", "BOW", "MOVE", "OTHER"]
    d = ImageDraw.Draw(im)
    for i, k in enumerate(kinds):
        yy = y + i * 61; on = (k == sel)
        d.rectangle([x, yy, x + 44, yy + 54], fill=INK); d.rectangle([x + 1, yy + 1, x + 43, yy + 53], fill=(ACCENT[k] if on else CLOTH))
        d.rectangle([x + 3, yy + 3, x + 41, yy + 51], fill=(DUSK if on else NIGHT))
        ic = ICON(icons[i]); ic = ic if on else derive_dim(ic)
        im.alpha_composite(ic, (x + 6, yy + 5)); text(im, (x + 22, yy + 40), names[i], (CREAM if on else DIM), "ma")
        if on: d.polygon([(x + 45, yy + 22), (x + 51, yy + 27), (x + 45, yy + 32)], fill=ACCENT[k])
    text(im, (x + 22, y + 306), "Q   E", DIM, "ma")

def make(page):
    im = Image.new("RGBA", (640, 360), INK); rnd = random.Random(3); px = im.load()
    for y in range(360):
        for x in range(640): px[x, y] = C("2b1816") if rnd.random() < .12 else LEATHER_DARK
    d = ImageDraw.Draw(im)
    d.rectangle([232, 3, 407, 21], fill=INK); d.rectangle([233, 4, 406, 20], fill=CLOTH); d.rectangle([235, 6, 404, 18], fill=NIGHT)
    text(im, (320, 6), "SKILLS", CREAM, "ma")
    for (a, b) in [(224, 7), (411, 7)]: d.polygon([(a, b + 5), (a + 4, b), (a + 8, b + 5), (a + 4, b + 10)], fill=LEATHER_TAN)
    ich = 342; d.rectangle([566, 8, 572, 16], fill=GOLD_MID); d.rectangle([567, 6, 571, 8], fill=GOLD); text(im, (576, 5), str(ich), GOLD_HI)
    sel = {"movement": "move", "bow": "bow", "other": "other"}[page]; page_tabs(im, sel)
    PG = (66, 30, 424, 343); frame_and_page(im, PG); A = ACCENT[sel]; kind = sel
    cap = {"move": ("MOVE", "found above, bought below"), "bow": ("BOW", "choose one path at the fork"), "other": ("OTHER", "defence and small helps")}[sel]
    text(im, (PG[0] + 10, PG[1] + 8), cap[0], A); text(im, (PG[0] + 12 + int(FONT.getlength(cap[0])) + 6, PG[1] + 8), cap[1].upper(), DIM)
    if page == "bow":
        cols = [96, 166, 236, 306, 376]; trunk, ya, yb = 186, 104, 268
        ids = ["sagitta_t1", "sagitta_t2", "sagitta_t3", "sagitta_a4", "sagitta_a8", "sagitta_b4", "sagitta_b8"]
        pos = [(cols[0], trunk), (cols[1], trunk), (cols[2], trunk), (cols[3], ya), (cols[4], ya), (cols[3], yb), (cols[4], yb)]
        names = ["LONGBOW", "WAXED", "TEAL LIMB", "FROST", "DEEP FROST", "SPIRIT", "HOST"]
        states = ["owned", "owned", "buy", "buy", "locked", "locked", "locked"]; costs = [None, None, 60, 90, 140, 90, 140]
        h = 18; f = cols[2] + 36
        for (p0, p1, lit) in [((cols[0] + h, trunk), (cols[1] - h, trunk), True), ((cols[1] + h, trunk), (cols[2] - h, trunk), True), ((cols[2] + h, trunk), (f, trunk), False),
                              ((f, ya), (f, yb), False), ((f, ya), (cols[3] - h, ya), False), ((f, yb), (cols[3] - h, yb), False),
                              ((cols[3] + h, ya), (cols[4] - h, ya), False), ((cols[3] + h, yb), (cols[4] - h, yb), False)]: groove(im, p0, p1, lit, A)
        glow(im, cols[2], trunk, A)
        for i, (cx, cy) in enumerate(pos): node(im, cx, cy, kind, ids[i], states[i], A, selected=(i == 2), label=names[i], cost=costs[i])
        desc_panel(im, (432, 30, 633, 343), "TEAL LIMB", "BOW - STEP 3", A, "Teal limbs: arrows fly farther and truer.", ("ARROW RANGE", "11", "14", .55, .70), "WAXED (OWNED)", "FROST OR SPIRIT", 60, ich, "ENTER BUY", "sagitta_t3", ("MOUSE R",), "hold to draw")
    elif page == "movement":
        xs = [96 + 50 * i for i in range(7)]; r1, r2 = 100, 200; h = 18
        earned = [("jump", "JUMP"), ("double_jump", "2 JUMP"), ("grapple", "HOOK"), ("dash", "DASH"), ("dash2", "DASH 2"), ("float", "FLOAT"), ("wings", "WINGS")]
        lower = [(0, "gear_gale", "LEDGE", "owned", None, False), (1, "gear_veil", "LEAP", "buy", 80, False), (2, "gear_ember", "REACH", "buy", 60, True), (3, "gear_anchor", "PULL", "locked", 90, False), (5, "gear_lantern", "DRIFT", "locked", 70, False)]
        for i in range(6): groove(im, (xs[i] + h, r1), (xs[i + 1] - h, r1), i < 4, A)
        for (col, _i, _n, st, _c, _s) in lower: groove(im, (xs[col], r1 + h), (xs[col], r2 - h), st != "locked", A)
        groove(im, (xs[0] + h, r2), (xs[1] - h, r2), True, A); groove(im, (xs[2] + h, r2), (xs[3] - h, r2), False, A)
        glow(im, xs[2], r2, A)
        for i, (ic, nm) in enumerate(earned): node(im, xs[i], r1, "move", ic, "owned" if i < 4 else "buy" if i == 4 else "locked", A, label=nm)
        for (col, icon, nm, st, cost, sel_) in lower: node(im, xs[col], r2, "move", icon, st, A, selected=sel_, label=nm, cost=cost)
        text(im, (PG[0] + 12, r1 - 33), "FOUND", DIM); text(im, (PG[0] + 12, r2 + 40), "BOUGHT", DIM)
        ky = 296
        for j, (st, lab) in enumerate([("owned", "OWNED"), ("buy", "CAN BUY"), ("locked", "LOCKED")]):
            kx = 112 + j * 104; node(im, kx, ky, "move", "dash", st, A); text(im, (kx + 24, ky - 4), lab, SOFT)
        desc_panel(im, (432, 30, 633, 343), "HOOK REACH", "MOVE - UPGRADE", A, "The hook flies farther before it falls short.", ("REACH", "8", "11 TILES", .50, .70), "HOOK (OWNED)", "PULL", 60, ich, "ENTER BUY", "ferrum_t1", ("E",), "aim, then hold")
    else:
        cols = [96, 166, 236, 306, 376]; y1, y2 = 120, 232; h = 18
        spec = [("gear_coat", "HEART", "owned", None), ("gear_gale", "HEART 2", "buy", 70), ("gear_ember", "WARD", "locked", 120), ("gear_anchor", "PARRY", "buy", 60), ("gear_veil", "DODGE", "locked", 90), ("gear_lantern", "WELL", "buy", 50), ("gear_wings", "MAGNET", "locked", 40)]
        pos = [(cols[0], y1), (cols[1], y1), (cols[2], y1), (cols[0], y2), (cols[1], y2), (cols[3], y1), (cols[3], y2)]
        for (a, b, lit) in [(0, 1, True), (1, 2, False), (3, 4, False)]: groove(im, (pos[a][0] + h, pos[a][1]), (pos[b][0] - h, pos[b][1]), lit, A)
        glow(im, cols[1], y1, A)
        for i, (ic, nm, st, c) in enumerate(spec): node(im, pos[i][0], pos[i][1], "other", ic, st, A, selected=(i == 1), label=nm, cost=c)
        desc_panel(im, (432, 30, 633, 343), "HEART 2", "OTHER - DEFENCE", A, "One more heart of health. Shown as a full pip.", ("HEALTH", "5", "6", .62, .75), "HEART (OWNED)", "WARD", 70, ich, "ENTER BUY", "ferrum_t1", ("AUTO",), "always on")
    return im

if __name__ == "__main__":
    page = sys.argv[1] if len(sys.argv) > 1 else "movement"
    out = os.path.join(ROOT, "docs/goal38/ui"); os.makedirs(out, exist_ok=True)
    im = make(page).convert("RGB"); p = os.path.join(out, "tree_mock_%s.png" % page); im.save(p); im.resize((1920, 1080), Image.NEAREST).save(p.replace(".png", "_3x.png"))
    if page == "movement": im.save(os.path.join(out, "tree_mock.png")); im.resize((1920, 1080), Image.NEAREST).save(os.path.join(out, "tree_mock_3x.png"))
    print(p)
