# Run 28 O: the R28 home (art/arenas/home28/): two rooms of the cottage in section at the hero's scale (PixelLab create_image_pro 344x192 each,
# the hero as the scale reference; docs/goal28/pixellab_log_o.md #10-#11), their thatched roofs (inpaint #12-#13), the dusk town sky behind
# (lane W's town sky and far roofs), the dark foundation under the floor, and the props sized by SCALE.md (#14-#16). Writes far.png, play.png,
# props.json. The floor line is 320 (each room's plank row 176). Usage: python tools/r28/o_home28.py
from PIL import Image, ImageEnhance
import json, os
W = 'C:/Users/gaige/calamity-demo-3-r28o'
P = W + '/proofs/r28/o/home/'
OUT = W + '/art/arenas/home28/'
os.makedirs(OUT, exist_ok=True)
FLOOR = 320
SHELL_FLOOR = 176
TOP = FLOOR - SHELL_FLOOR  # 144: where each room's picture starts
ROOM_W = 688


def solid(im):
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            px[x, y] = (r, g, b, 255) if a >= 128 else (0, 0, 0, 0)
    return im


def key_sky(im, rows=60):
    """The room picture's own sky (the flat dark blue in the gable corners) goes: the town sky shows through instead. Only colours
    within 18 of the corner's own sky colour, joined to the top edge, in the top `rows` rows (the loft's dark wood stays)."""
    px = im.load()
    refs = [px[0, 0][:3], px[im.width - 1, 0][:3], px[im.width // 2, 0][:3]]
    def skyish(c):
        return c[3] > 0 and min(sum(abs(c[i] - r[i]) for i in range(3)) for r in refs) <= 18
    def outside_gable(q):  # only the corners outside the roof's slope (y < 46 at the eaves, 0 at the peak): never under the roof
        return q[1] < 46.0 * abs(q[0] - im.width / 2.0) / (im.width / 2.0) - 3.0
    seen = set()
    st = [(x, 0) for x in range(im.width) if skyish(px[x, 0]) and outside_gable((x, 0))]
    for q in st:
        seen.add(q)
    while st:
        x, y = st.pop()
        px[x, y] = (0, 0, 0, 0)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            q = (x + dx, y + dy)
            if 0 <= q[0] < im.width and 0 <= q[1] < rows and q not in seen and skyish(px[q]) and outside_gable(q):
                seen.add(q)
                st.append(q)
    return im


# the dusk behind the house: lane W's town sky + its far roofs and the dead god on the horizon (art/arenas/town, Run 28 W), one plate
import colorsys


def flatten_hearth_glow(im):
    """The lead's judge (home take 1): the hearth's wall glow read as a round halo (an orb). On the plaster beside the hearth the warm
    wash is reshaped by the mantel and the floor: none above the mantel (y < 128), then three bands to full warmth at the floor; the
    stone of the chimney and the hearth is left alone."""
    px = im.load()
    for y in range(56, 172):
        w = 0.0 if y < 128 else (0.35 if y < 140 else (0.65 if y < 152 else 1.0))
        for x in range(140, 320):
            if (206 <= x <= 262 and y < 128) or (194 <= x <= 268 and y >= 124):
                continue
            r, g, b, a = px[x, y]
            h, sat, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
            warm = (h >= 340 / 360 or h <= 35 / 360) and sat > 0.15 and v > 0.3
            if not warm or w >= 1.0:
                continue
            cr, cg, cb = colorsys.hsv_to_rgb(300 / 360, 0.17, v * 0.92)
            px[x, y] = (int(cr * 255 * (1 - w) + r * w), int(cg * 255 * (1 - w) + g * w), int(cb * 255 * (1 - w) + b * w), a)
    return im


def _hull(pts):
    pts = sorted(set(pts))
    if len(pts) < 3:
        return pts
    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
    lo, hi = [], []
    for p in pts:
        while len(lo) >= 2 and cross(lo[-2], lo[-1], p) <= 0:
            lo.pop()
        lo.append(p)
    for p in reversed(pts):
        while len(hi) >= 2 and cross(hi[-2], hi[-1], p) <= 0:
            hi.pop()
        hi.append(p)
    return lo[:-1] + hi[:-1]


def solid_shaft(im):
    """The judge: the window's moonlight shaft had a dithered edge (GG's dotted light). Inside the shaft's own polygon the colour is
    remapped from a 2x2-smoothed luminance onto one cool ramp: one solid band, the stones' shapes kept as value."""
    from PIL import ImageDraw
    mask = Image.new('L', im.size, 0)
    q = im.load()
    lit = [(x, y) for y in range(95, 172) for x in range(236, 304) if q[x, y][2] > q[x, y][0] + 18 and q[x, y][2] > 70]
    hull = _hull(lit)  # the shaft's own shape: the convex hull of its lit pixels (window pixels excluded)
    ImageDraw.Draw(mask).polygon(hull, fill=255)
    lum = im.convert('L')
    lp, mp, px = lum.load(), mask.load(), im.load()
    ramp = [(46, 62, 104), (66, 86, 136), (92, 116, 168), (128, 152, 200)]
    out = {}
    for y in range(95, 172):
        for x in range(240, 310):
            if not mp[x, y]:
                continue
            vals = [lp[x + dx, y + dy] for dx in (0, 1) for dy in (0, 1) if mp[x + dx, y + dy]]
            v = sum(vals) / len(vals)
            k = 0 if v < 55 else (1 if v < 80 else (2 if v < 110 else 3))
            out[(x, y)] = ramp[k] + (255,)
    for q, c in out.items():
        px[q] = c
    return im


far = Image.new('RGBA', (680, 360), (0, 0, 0, 0))
_sky = Image.open(W + '/art/arenas/town/sky.png').convert('RGBA')
far.alpha_composite(_sky.crop((0, 0, min(680, _sky.width), 360)))
if _sky.width < 680:
    far.alpha_composite(_sky.crop((_sky.width - (680 - _sky.width), 0, _sky.width, 360)), (_sky.width, 0))
far.alpha_composite(Image.open(W + '/art/arenas/town/far.png').convert('RGBA').crop((60, 0, 740, 360)))
far.save(OUT + 'far.png')
play = Image.new('RGBA', (ROOM_W, 360), (0, 0, 0, 0))
for k, n in enumerate(('c', 'b')):  # left: the sleeping corner; right: the hearth room and the door
    x = k * 344
    shell = Image.open(P + 'shell_%s_344.png' % n).convert('RGBA')
    if n == 'b':  # the judge's orb note: the plaster beside the hearth repainted (inpaint #34: a low flat warm band, no halo);
        fix = Image.open(P + 'shell_b_fix.png').convert('RGBA')  # its top rows (the beam) are the original's (the inpaint drew flat bars there)
        for box in ((150, 72, 206, 169), (263, 72, 319, 169)):
            shell.paste(fix.crop(box), box[:2])
    else:
        shell = solid_shaft(shell)  # (keying its gable sky ate the loft: the roof covers it instead)
    roof = Image.open(P + 'roof_%s.png' % n).convert('RGBA').crop((0, 0, 344, 96))
    play.alpha_composite(roof, (x, TOP - 96))
    play.alpha_composite(shell, (x, TOP))
# the rooms' own sky in the V between the two gables and at the outer corners (a flat blue slab with a straight top): keyed out,
# joined to the top edge, colour within 18 of that sky, only in those columns and the top 44 rows (never under a roof)
ppx = play.load()
sky_ref = [Image.open(P + 'shell_%s_344.png' % n).convert('RGBA').getpixel((0, 0))[:3] for n in ('b', 'c')]
sky_ref += [Image.open(P + 'shell_%s_344.png' % n).convert('RGBA').getpixel((343, 0))[:3] for n in ('b', 'c')]
def sky_px(q):
    c = ppx[q]
    return c[3] > 0 and min(sum(abs(c[i] - r[i]) for i in range(3)) for r in sky_ref) <= 18
cols = [x for x in range(ROOM_W) if x < 24 or x >= ROOM_W - 24 or 296 <= x < 392]
seen = set()
st = [(x, TOP) for x in cols if sky_px((x, TOP))]
seen.update(st)
while st:
    x, y = st.pop()
    ppx[x, y] = (0, 0, 0, 0)
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        q = (x + dx, y + dy)
        if q[0] in cols and TOP <= q[1] < TOP + 44 and q not in seen and sky_px(q):
            seen.add(q)
            st.append(q)
found = Image.open(P + 'p_found.png').convert('RGBA')
found = ImageEnhance.Brightness(found).enhance(0.45)
play.alpha_composite(found.crop((0, 0, ROOM_W, 360 - (TOP + 184))), (0, TOP + 184))
items = [
    {"id": "cot_1", "kind": "cot", "piece": "in the room picture", "class": "prop", "rule": "furniture", "layer": "play", "rect": [205, 306, 105, 14]},
    {"id": "door_1", "kind": "door", "piece": "in the room picture", "class": "prop", "rule": "door", "layer": "play", "rect": [636, 249, 34, 71]},
    {"id": "hearth_1", "kind": "hearth", "piece": "in the room picture", "class": "prop", "rule": "furniture", "layer": "play", "rect": [556, 291, 30, 29]},
    {"id": "hearth_fire", "kind": "fire", "piece": "in the room picture", "class": "light", "rule": "brazier", "layer": "play", "rect": [562, 296, 22, 24],
     "note": "the hearth's own fire: the room's key light (its warm wash on the plaster)"},
]
for pid, kind, src, at in (("portrait_1", "portrait", "portrait", (468, 250)), ("sword_1", "sword", "sword", (138, 262)),
                           ("table_1", "table_lamp", "table", (488, 288))):
    im = solid(Image.open(P + 'p_%s.png' % src).convert('RGBA'))
    bb = im.getbbox()
    im = im.crop(bb)
    if kind == "portrait":  # its gilt frame -> dark wood (gold means parry only)
        q = im.load()
        import colorsys
        for yy in range(im.height):
            for xx in range(im.width):
                r, g, b, a = q[xx, yy]
                h, sat, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
                if a and 30 / 360 <= h <= 60 / 360 and sat >= 0.3 and v >= 0.5:
                    q[xx, yy] = (156, 106, 66, 255) if v > 0.75 else (107, 66, 48, 255)
    if kind == "table_lamp":
        at = (at[0], FLOOR - im.height)  # stands on the floor line
    play.alpha_composite(im, at)
    items.append({"id": pid, "kind": kind, "piece": "pixen:" + src, "class": "prop", "rule": "lamp" if kind == "table_lamp" else "wall",  # the lamp lights its table; wall-hung pieces: the detector's "wall" hang rule
                  "layer": "play", "rect": [at[0], at[1], im.width, im.height]})
# the judge: a solid 2 px contact shadow under the lamp table (the "candle crate") on the floor line
for it in items:
    if it["id"] == "table_1":
        x, y, w, h = it["rect"]
        for xx in range(x - 1, x + w + 1):
            for yy in (FLOOR - 1, FLOOR):
                if play.getpixel((xx, yy))[3]:
                    play.putpixel((xx, yy), (11, 9, 18, 255))
solid(play).save(OUT + 'play.png')
json.dump({"room": "home28", "made_by": "tools/r28/o_home28.py (Run 28 lane O)", "room_w": ROOM_W, "floor_y": FLOOR,
           "plates": {"far": far.width}, "sky": True, "items": items,
           "spots": {"HeroSpot": 250, "CorvinSpot": 534, "Door": 652, "ObjCot": 255, "ObjPortrait": 480, "ObjSword": 150}},
          open(OUT + 'props.json', 'w', newline='\n'), indent=1)
print('ok', play.size)

# (Run 28 O, the joins critic: the house's hard side walls at the frame's edges) fg.png also carries a dark ragged frame band at each side
# (made once by hand-run code in the 02:00 commit; this script does not rebuild fg.png)
