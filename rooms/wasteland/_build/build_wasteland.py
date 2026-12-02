# Run 31 W: writes the Wasteland's place (docs/goal31/WASTELAND.md): rooms/wasteland/wasteland.json, chunks/c<N>.tscn, wasteland.tscn,
# the Snow-side join stub join_snow.tscn (+ its json and chunk j0), and composes each chunk's play art (art/arenas/wasteland/c<N>_play.png)
# from the kit pieces in art/arenas/wasteland/props/ (PixelLab pieces, specs in docs/goal31/ASSET_SPECS.md W): the ground strip tiled by
# world x, earth banks under every solid, props on their ground with contact shadows, collidable props' colliders taken from their pixels.
# The layout below is the one source. World px; floor y 320; one screen = 640x360. Run: python build_wasteland.py <worktree>
import json, math, os, sys
from PIL import Image

W = sys.argv[1] if len(sys.argv) > 1 else '.'
TROOPER = 'res://game/enemies/wasteland/trooper.tscn'
GREN = 'res://game/enemies/wasteland/grenadier.tscn'
MULE = 'res://game/enemies/wasteland/mule.tscn'
FLOOR = 320
ART = os.path.join(W, 'art/arenas/wasteland')
PROPS = os.path.join(ART, 'props')
PLAY_H = 420  # the play art covers local y 0..420

# props: (kind, centre x, surface y, collide). A collidable prop's collider = its drawn columns from its top (+ inset) to the surface.
# W1 the Ash Line (c0, c1) | W2 the Wire Field (c2, c3) | W3 the Bleeding Pipe (c4, c5)
CHUNKS = [
    {  # c0: the Snow's pillar behind, the plain ahead; the fallen soldier at the picket (Q, x 312); a lantern post; the first wire to jump
        'gaps': [], 'walls': [], 'platforms': [], 'vents': [], 'enemies': [],
        'props': [('lantern', 170, FLOOR, False), ('soldier_s', 312, FLOOR, False), ('wire_s', 486, FLOOR, True)],
    },
    {  # c1: the abandoned trench (a 24 px drop, 200 wide, a step out), a lantern, then the first Trooper alone
        'gaps': [(120, 320)], 'walls': [(120, 344, 200, 76)], 'platforms': [], 'vents': [],
        'enemies': [{'scene': TROOPER, 'x': 520}],
        'props': [('lantern', 400, FLOOR, False), ('sandbags_s', 96, FLOOR, False)],
        'trench_back': (120, 320, 312),
    },
    {  # c2: no-man's-land: two wire rows, a sandbag pile as a step, a pair of Troopers
        'gaps': [], 'walls': [], 'platforms': [], 'vents': [],
        'enemies': [{'scene': TROOPER, 'x': 340}, {'scene': TROOPER, 'x': 570}],
        'props': [('wire_s', 104, FLOOR, True), ('sandbags_s2', 236, FLOOR, True), ('wire_s2', 440, FLOOR, True)],
    },
    {  # c3: the wrecked truck (climb its canvas roof), a Trooper, the sandbag nest with the Grenadier behind it
        'gaps': [], 'walls': [], 'platforms': [], 'vents': [],
        'enemies': [{'scene': TROOPER, 'x': 330}, {'scene': GREN, 'x': 580}],
        'props': [('lorry', 130, FLOOR, True), ('lantern', 270, FLOOR, False), ('sandbags_s', 462, FLOOR, True), ('sandbags_s3', 500, FLOOR, True)],
    },
    {  # c4: the ditch under the pipe (floor 344) with the first vent against the far wall; the pipe's embankment beyond rises 170 px
        'gaps': [(140, 640)], 'walls': [(140, 344, 200, 76), (340, 194, 34, 226), (374, 150, 266, 270)], 'platforms': [], 'vents': [(250, 90, 90, 254)],
        'enemies': [],
        'props': [('vent', 272, 344, False)], 'slopes': [(298, 344, 340, 314)],
    },
    {  # c5: the embankment to x 100; a wide ditch with two vents and a broken pipe on a trestle between; the far bank (y 160), a Trooper
        'gaps': [(0, 640)], 'walls': [(0, 150, 72, 270), (72, 186, 28, 234), (100, 344, 320, 76), (420, 204, 30, 216), (450, 160, 190, 260)], 'platforms': [],
        'vents': [(110, 90, 80, 254), (340, 90, 80, 254)],
        'enemies': [{'scene': TROOPER, 'x': 560, 'y': 160}],
        'props': [('vent3', 150, 344, False), ('vent2', 362, 344, False), ('pipe', 262, 'pipe172', True)],
        'slopes': [(134, 344, 100, 318), (392, 344, 420, 320)],
    },
    # W4 the Trench (c6, c7): the army's own line, sunk below the plain: duckboards, a lantern, a dying soldier who salutes his eye
    {  # c6: the far bank ends; down a sandbag step into the trench (floor 344); the dying soldier (x 300, the salute); a Trooper
        'gaps': [(0, 640)], 'walls': [(0, 160, 70, 260), (70, 250, 50, 170), (120, 344, 520, 76)], 'platforms': [], 'vents': [],
        'enemies': [{'scene': TROOPER, 'x': 470, 'y': 344}],
        'props': [('sandbags_s', 96, 250, False), ('soldier_s2', 300, 344, False), ('lantern', 200, 344, False)], 'slopes': [(150, 344, 120, 320)],
        'trench_back': (120, 640),
    },
    {  # c7: the Mule plods along the trench; a lantern; a vent at the trench's end lifts him out onto the plain (y 200) and on
        'gaps': [(0, 640)], 'walls': [(0, 344, 560, 76), (560, 200, 80, 220)], 'platforms': [],
        'vents': [(480, 60, 80, 284)],
        'enemies': [{'scene': MULE, 'x': 260, 'y': 344}],
        'props': [('wire_s2', 380, 344, True), ('vent', 520, 344, False)], 'slopes': [(528, 344, 560, 316)],
        'trench_back': (0, 560),
    },
]
INSET = {'pipe': 8}


def load_prop(kind):
    """A kit piece recoloured to the scene's light (the sticker check: a prop no more saturated than the painting round it): its
    saturation cut to 60 % toward a warm dust grey, luma kept."""
    p = os.path.join(PROPS, kind + '.png')
    if not os.path.exists(p):
        return None
    im = Image.open(p).convert('RGBA')
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a:
                l = 0.299 * r + 0.587 * g + 0.114 * b
                gr = (l * 1.06, l * 0.98, l * 0.94)  # the dust's warm grey at the same value
                k = 0.8 if kind.startswith('wire') or kind.startswith('soldier') else (0.6 if kind.startswith('sandbags') or kind == 'lantern' else 0.4)  # the wire's rust is the most saturated thing in the kit
                px[x, y] = (min(255, int(r + (gr[0] - r) * k)), min(255, int(g + (gr[1] - g) * k)), min(255, int(b + (gr[2] - b) * k)), 255)
    return im


def prop_box(kind, cx, surf):
    """The prop's placed box (x0, y0, w, h) with its bottom on the surface; the pipe: its body's top at y 172 (a ledge)."""
    im = load_prop(kind)
    if im is None:
        return None
    w, h = im.size
    x0 = int(cx - w // 2)
    if surf == 'pipe172':
        return (x0, 172 - INSET['pipe'], w, h)
    return (x0, int(surf) - h, w, h)


def colliders(c):
    walls = list(c['walls'])
    plats = list(c['platforms'])
    for kind, cx, surf, col in c['props']:
        if not col:
            continue
        b = prop_box(kind, cx, surf)
        if b is None:
            continue
        x0, y0, w, h = b
        if kind == 'pipe':
            plats.append((x0 + 4, y0 + INSET['pipe'], w - 8, 8))
            continue
        # the drawn silhouette: each column's first opaque row; runs of columns whose tops agree within 6 px become one solid each
        # (the truck's cab is lower than its canvas: one collider across both had air under its edge: checks30 "invisible")
        im = load_prop(kind)
        tops = []
        for xx in range(w):
            t = next((yy for yy in range(h) if im.getpixel((xx, yy))[3] > 0), h)
            tops.append(t)
        runs = []
        for xx, t in enumerate(tops):
            if t >= h - 4:
                runs.append(None)
                continue
            if runs and runs[-1] is not None and abs(runs[-1][2] - t) <= 5:
                r = runs[-1]
                runs[-1] = (r[0], xx, r[2], r[3] + [t])
            else:
                runs.append((xx, xx, t, [t]))
        for r in runs:
            if r is None or r[1] - r[0] + 1 < 8:
                continue
            ts = sorted(r[3])
            top = y0 + ts[len(ts) // 2] + 1  # the run's median top: its edges are within 5 px of the drawn line
            walls.append((x0 + r[0], top, r[1] - r[0] + 1, (y0 + h) - top))
    return walls, plats


# ---- the play art -------------------------------------------------------------------------------------------------------------------
def ground_tile():
    g = Image.open(os.path.join(PROPS, 'ground.png')).convert('RGBA')
    px = g.load()
    for y in range(g.height):
        for x in range(g.width):
            r, gg, b, a = px[x, y]
            if y < 5 or (r > 250 and gg > 250 and b > 250):
                px[x, y] = (0, 0, 0, 0)  # the sky rows the picture came with
            elif 0.299 * r + 0.587 * gg + 0.114 * b > 150:
                px[x, y] = (0xbd, 0x9d, 0x8a, 255)  # the lit lip held under luma 150 (the hero stays the brightest)
    return g


def paint_earth(img, gt, rect, wx0, lip):
    """Fill a solid rect with the ground strip's rubble (rows 30..95, tiled by world x), its top edge with the strip's lit lip (rows 5..20)."""
    x, y, w, h = [int(v) for v in rect]
    for yy in range(max(0, y), min(PLAY_H, y + h)):
        d = yy - y
        band = 0
        if lip and d < 16:
            sy = 5 + d
        else:
            dd = d - (16 if lip else 0)
            sy = 30 + dd % 34  # the strip's rubble rows again and again; each 34-row band shifted along x
            band = dd // 34
        k = max(0.6, 1.0 - 0.07 * band)  # deeper = a step darker, the texture kept (never a flat black panel)
        if lip and d < 16 and y < 280:
            k = 0.82  # a high bank's path against the bright dusk sky: a step darker, so the edge reads (checks30 invisible)
        for xx in range(max(0, x), min(640, x + w)):
            p = gt.getpixel(((wx0 + xx + band * 97) % gt.width, sy))
            if p[3] == 0:
                p = gt.getpixel(((wx0 + xx) % gt.width, sy + 4))
            img.putpixel((xx, yy), (int(p[0] * k), int(p[1] * k), int(p[2] * k), 255))
    if lip and h >= 60:  # a tall bank (the pipe's embankment, the far bank): a timber revetment so it reads built, not a flat panel
        wood = [(0x6b, 0x5a, 0x44, 255), (0x4a, 0x3c, 0x30, 255), (0x2a, 0x24, 0x1c, 255)]
        for py in (y + 18,):
            for yy in range(py, min(PLAY_H, py + 5)):
                for xx in range(max(0, x), min(640, x + w)):
                    img.putpixel((xx, yy), wood[0] if yy == py else (wood[2] if yy == py + 4 else wood[1]))


def covered(others, px, py):
    """True when (px, py) lies inside another solid (an edge there is buried: no lip, no face, no root)."""
    for o in others:
        ox, oy, ow, oh = [int(v) for v in o]
        if ox <= px < ox + ow and oy <= py < oy + oh:
            return True
    return False


def hn(n, salt=0):
    """A small deterministic hash noise 0..1 (world x based: chunks join without a seam)."""
    v = (n * 374761393 + salt * 668265263) & 0xffffffff
    v = ((v ^ (v >> 13)) * 1274126177) & 0xffffffff
    return (v & 0xffff) / 65535.0


def wander(wx, amp, period=23):
    """A slow wandering offset 0..amp along world x (two octaves of the hash, smoothed)."""
    a = wx // period
    t = (wx % period) / period
    t = t * t * (3 - 2 * t)
    v = hn(a, 1) * (1 - t) + hn(a + 1, 1) * t
    return int(round(v * amp + (hn(wx, 2) > 0.85)))


def erode(img, gt, x, y, w, h, wx0, others=()):
    """GG (Run 31 lead, head 2): no ruler-straight banks. The top lip wanders 0-3 px down (the collider stays at y: a dip <= 3 px still
    reads as the edge), stones sit on it; a tall bank's exposed face is eroded (it leans back 0-6 px in steps, rubble spills at its foot);
    the sun lights the top edge and the left face, the right face is in shadow."""
    LIT = (0xa5, 0x89, 0x83, 255)
    RIM = (0x8d, 0x75, 0x78, 255)
    DARK = (0x13, 0x12, 0x1c, 255)
    x1 = x + w
    for xx in range(max(0, x), min(640, x1)):
        if covered(others, xx, y - 1) or covered(others, xx, y):
            continue
        dip = min(1, wander(wx0 + xx, 2))  # 0-1 px: the checks read 2 px under the collider's top (a deeper dip reads as 'nothing drawn')
        for yy in range(y, min(PLAY_H, y + dip)):
            img.putpixel((xx, yy), (0, 0, 0, 0))
        ty = y + dip
        if 0 <= ty < PLAY_H:
            img.putpixel((xx, ty), LIT)  # the lit edge, following the broken lip
            if ty - 1 >= 0 and img.getpixel((xx, ty - 1))[3] == 0:
                img.putpixel((xx, ty - 1), (0x29, 0x26, 0x36, 255))  # a dark outline over it: the edge reads against a bright dusk sky
        if hn(wx0 + xx, 3) > 0.9 and ty - 2 >= 0:  # a stone on the lip
            for sx in range(2 + int(hn(wx0 + xx, 4) * 3)):
                if xx + sx < min(640, x1):
                    img.putpixel((xx + sx, ty - 1), gt.getpixel(((wx0 + xx + sx) % gt.width, 9)))
                    img.putpixel((xx + sx, ty - 2), LIT if sx == 0 else gt.getpixel(((wx0 + xx + sx) % gt.width, 7)))
    if h < 60:
        for yy in range(max(0, y), min(PLAY_H, y + h)):
            if 0 < x < 640 and not covered(others, x - 1, yy):
                img.putpixel((x, yy), RIM)
            if 0 <= x1 - 1 < 639 and not covered(others, x1, yy):
                img.putpixel((x1 - 1, yy), DARK)
        return
    for xx in range(max(0, x + 10), min(640, x1 - 10)):  # roots hanging from the lip down the face (dark, 1 px, a lit side)
        if h > 120 and hn(wx0 + xx, 6) > 0.95 and not covered(others, xx, y):  # roots only down a tall bank's face
            ln = 8 + int(hn(wx0 + xx, 7) * 22)
            rx = xx
            for k in range(ln):
                yy = y + 4 + k
                if hn(wx0 + xx + k, 8) > 0.7:
                    rx += 1 if hn(wx0 + xx, 9) > 0.5 else -1
                if 0 <= rx < 639 and yy < PLAY_H:
                    img.putpixel((rx, yy), (0x2a, 0x24, 0x1c, 255))
                    img.putpixel((rx + 1, yy), (0x4a, 0x3c, 0x30, 255))
    # the tall faces: an eroded profile (leaning back in steps), a talus of rubble at the foot (outside the rect: art only, < 14 px tall)
    for side in ((x, 1), (x1 - 1, -1)):
        fx, inward = side
        if not (0 < fx < 639):
            continue  # a face at the chunk's edge continues into the next chunk
        for yy in range(y, min(PLAY_H, y + h)):
            d = yy - y
            if covered(others, fx - inward, yy) or covered(others, fx, yy):
                continue
            cut = min(9, int(wander(yy * 7 + fx, 9, 13)))
            if d < 3:
                cut = min(cut, 1)  # the top rows stay over the collider's edge (nothing to stand on in the air)
            elif d < 18:
                cut = max(cut, int((18 - d) * 0.6))  # under the lip the shoulder crumbles back (an overhang of the lip, not a right angle)
            for k in range(cut):
                img.putpixel((fx + inward * k, yy), (0, 0, 0, 0))
            img.putpixel((fx + inward * cut, yy), RIM if inward == 1 else DARK)
        for k in range(1, 18):  # the talus spilling outward from the foot, onto the ground there
            tx = fx - inward * k
            if not (0 <= tx < 640):
                break
            foot = next((yy for yy in range(y, PLAY_H) if img.getpixel((tx, yy))[3] > 0), PLAY_H) - 1
            if foot >= PLAY_H - 1:
                continue
            th = int(max(0, 14 - k * 0.9 + (hn(tx + wx0, 5) - 0.5) * 4))
            for yy in range(foot - th, foot + 1):
                if 0 <= yy < PLAY_H and img.getpixel((tx, yy))[3] == 0:
                    p = gt.getpixel(((wx0 + tx) % gt.width, 26 + (yy % 30)))
                    img.putpixel((tx, yy), (int(p[0] * 0.85), int(p[1] * 0.85), int(p[2] * 0.85), 255))
            if 0 <= foot - th - 1 < PLAY_H and th > 0:
                img.putpixel((tx, foot - th), LIT if inward == 1 else gt.getpixel(((wx0 + tx) % gt.width, 12)))


def paint_talus(img, gt, t, wx0):
    """A rubble ramp at a bank's foot (WastelandChunk.slopes): rubble rows inside the triangle, its slope edge lit (the sun from the
    left: a ramp facing left is lit, one facing right a step darker) with a dark outline above, stones along it."""
    x0, foot, fx, top = [int(v) for v in t]
    lo, hi = min(x0, fx), max(x0, fx)
    for xx in range(max(0, lo), min(640, hi + 1)):
        u = abs(xx - x0) / max(1, abs(fx - x0))
        ty = int(round(foot + (top - foot) * u))
        for yy in range(ty, min(PLAY_H, foot + 2)):
            p = gt.getpixel(((wx0 + xx) % gt.width, 30 + (yy * 3 + xx) % 34))
            img.putpixel((xx, yy), (int(p[0] * 0.9), int(p[1] * 0.9), int(p[2] * 0.9), 255))
        img.putpixel((xx, ty), (0xa5, 0x89, 0x83, 255) if fx > x0 else (0x8d, 0x75, 0x78, 255))
        if ty - 1 >= 0 and img.getpixel((xx, ty - 1))[3] == 0:
            img.putpixel((xx, ty - 1), (0x29, 0x26, 0x36, 255))
        if hn(wx0 + xx, 11) > 0.8 and ty + 3 < PLAY_H:
            img.putpixel((xx, ty + 2), gt.getpixel(((wx0 + xx) % gt.width, 9)))


def paint_bank(img, gt, rect, wx0, ground_y=344, others=()):
    """A tall bank (h >= 100) as a mass, not a panel (the lead, head 3): strata bands that bend (warm ochre and cool dark, each its own
    rows of the ground strip), bigger rocks with a lit top-left and a shadowed bottom-right, a lit face toward the sky (the left 8 px)
    fading in, a broken pipe mouth flush in the face leaking a dim amber drip, and the foot sinking into shadow toward the ground."""
    x, y, w, h = [int(v) for v in rect]
    for yy in range(max(0, y), min(PLAY_H, y + h)):
        d = yy - y
        for xx in range(max(0, x), min(640, x + w)):
            wx = wx0 + xx
            if d < 16:
                p = gt.getpixel((wx % gt.width, 5 + d))
                k = 0.7  # the high path a step darker than the bright dusk behind it (checks30 invisible)
                img.putpixel((xx, yy), (int(p[0] * k), int(p[1] * k), int(p[2] * k), 255))
                continue
            bend = 7.0 * math.sin(wx / 47.0) + 3.0 * math.sin(wx / 13.0 + d / 30.0)
            band = int((d + bend) // 26)
            warm = band % 3 == 1
            sy = 30 + (d + band * 7) % 32
            p = gt.getpixel(((wx + band * 61) % gt.width, sy))
            k = 0.94 if warm else 0.8
            if band % 3 == 2:
                k = 0.7  # a narrower step between strata: the local gradient near the style bible's (checks30 contrast)
            depth = max(0.0, (yy - (ground_y - 48)) / 48.0)  # the foot sinks into shadow toward the ground
            k *= 1.0 - 0.4 * min(1.0, depth)
            lit = max(0.0, 1.0 - (xx - x) / 9.0) if x > 0 and not covered(others, x - 1, yy) else 0.0  # the face toward the sky (the low sun from the left)
            r, g, b = p[0] * k * (1.12 if warm else 1.0), p[1] * k * (1.02 if warm else 1.0), p[2] * k * (0.9 if warm else 1.0)
            if lit > 0:
                r, g, b = r + (0xa5 - r) * 0.45 * lit, g + (0x89 - g) * 0.45 * lit, b + (0x83 - b) * 0.45 * lit
            img.putpixel((xx, yy), (int(r), int(g), int(b), 255))
    if x > 0:  # the face: eroded back 0-4 px in uneven runs (a lit rim follows it), the lip overhanging it by 2 px
        for yy in range(max(0, y + 16), min(PLAY_H, y + h)):
            if covered(others, x - 1, yy):
                continue  # the face is buried by the step in front of it
            cut = min(4, wander(yy * 5 + wx0 + x, 4, 9))
            for k in range(cut):
                img.putpixel((x + k, yy), (0, 0, 0, 0))
            img.putpixel((x + cut, yy), (0x8d, 0x75, 0x78, 255))
    # bigger rocks: dug in the face, lit top-left, shadowed bottom-right
    for j in range(int(w * h / 2600)):
        cx = x + 8 + int(hn(wx0 + x + j * 31, 21) * (w - 16))
        cy = y + 24 + int(hn(wx0 + x + j * 17, 22) * (h - 30))
        rx = 3 + int(hn(j + wx0, 23) * 5)
        ry = max(3, rx - 2)
        for yy in range(cy - ry, cy + ry + 1):
            for xx in range(cx - rx, cx + rx + 1):
                if not (0 <= xx < 640 and 0 <= yy < PLAY_H and x <= xx < x + w and y + 18 <= yy < y + h):
                    continue
                e = ((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2
                if e > 1.0:
                    continue
                q = (xx - cx) + (yy - cy)
                tint = (0x6b, 0x5a, 0x44, 255) if q < -rx * 0.6 else ((0x2a, 0x24, 0x1c, 255) if q > rx * 0.5 else (0x4a, 0x3c, 0x30, 255))
                if e > 0.8:
                    tint = (0x1d, 0x1b, 0x29, 255)
                img.putpixel((xx, yy), tint)
    # a broken pipe mouth flush in the face (where the bank is wide enough), a dim amber drip below it
    if w >= 200 and h >= 150:
        px0, py0 = x + w // 3, y + 56
        for yy in range(py0 - 11, py0 + 12):
            for xx in range(px0 - 11, px0 + 12):
                if not (0 <= xx < 640 and 0 <= yy < PLAY_H):
                    continue
                e = (xx - px0) ** 2 + (yy - py0) ** 2
                if e <= 121:
                    img.putpixel((xx, yy), (0x6b, 0x5a, 0x44, 255) if e > 81 else ((0x8a, 0x7a, 0x58, 255) if e > 64 and yy < py0 else (0x13, 0x12, 0x1c, 255)))
        for k in range(30):
            yy = py0 + 9 + k
            if yy < PLAY_H:
                img.putpixel((px0 + (1 if k > 14 else 0), yy), (0x8a, 0x44, 0x10, 255) if k % 9 else (0x6b, 0x42, 0x30, 255))


def paint_trench_back(img, gt, span, wx0, top=290, floor=344):
    """W4: the trench's far wall behind the walk line (art only, no collider): earth in shadow (half the bank's value, so it never reads as
    something to stand on), timber posts every 64 px with a plank revetment, a sandbag row along its lip against the sky."""
    a, b = span
    for xx in range(max(0, a), min(640, b)):
        wx = wx0 + xx
        lip = top + wander(wx, 4, 19)
        for yy in range(lip, floor):
            p = gt.getpixel(((wx + 31) % gt.width, 30 + (yy * 2 + wx // 7) % 34))
            k = 0.45 + 0.1 * (yy - lip) / max(1, floor - lip)
            img.putpixel((xx, yy), (int(p[0] * k), int(p[1] * k), int(p[2] * k), 255))
        if (wx % 64) < 5:  # a post
            for yy in range(lip - 4, floor):
                img.putpixel((xx, yy), (0x4a, 0x3c, 0x30, 255) if wx % 64 else (0x6b, 0x5a, 0x44, 255))
        for py in (lip + 14, lip + 30):  # planks
            if py < floor and wx % 64 >= 5:
                img.putpixel((xx, py), (0x3a, 0x32, 0x26, 255))
        for yy in range(lip - 7, lip):  # sandbags on the lip: 12 px bags in two tones, lit tops
            u = (wx + (yy // 4) * 6) % 12
            col = (0x6b, 0x5a, 0x44, 255) if yy == lip - 7 or u == 1 else ((0x29, 0x24, 0x1c, 255) if u == 0 else (0x5c, 0x50, 0x38, 255))
            img.putpixel((xx, yy), col)


def compose(i, c):
    img = Image.new('RGBA', (640, PLAY_H), (0, 0, 0, 0))
    gt = ground_tile()
    wx0 = i * 640
    solids = []
    x0 = 0
    for g in c['gaps']:
        if g[0] > x0:
            solids.append(((x0, FLOOR, g[0] - x0, PLAY_H - FLOOR), True))
        x0 = g[1]
    if x0 < 640:
        solids.append(((x0, FLOOR, 640 - x0, PLAY_H - FLOOR), True))
    for w in c['walls']:
        solids.append((w, True))
    for r, lip in solids:
        if r[3] >= 100 and r[1] < 300:
            paint_bank(img, gt, r, wx0, 344, [q for q, _l in solids if q is not r])
        else:
            paint_earth(img, gt, r, wx0, lip)
    if 'trench_back' in c:
        tb = c['trench_back']
        paint_trench_back(img, gt, tb[:2], wx0, *(tb[2:3] or [290]))
    for t in c.get('slopes', []):
        paint_talus(img, gt, t, wx0)
    for r, lip in solids:  # after every solid is painted: the talus finds the ground at each face's foot
        erode(img, gt, *[int(v) for v in r], wx0, [q for q, _l in solids if q is not r])
    for kind, cx, surf, _col in c['props']:
        im = load_prop(kind)
        b = prop_box(kind, cx, surf)
        if im is None or b is None:
            continue
        x, y, w, h = b
        if kind == 'pipe':  # the trestle's legs carried down to the ditch floor (dark timber, two flat tones)
            leg_top = y + h - 4
            LIT, MID, DRK = (0x6b, 0x5a, 0x44, 255), (0x4a, 0x3c, 0x30, 255), (0x2a, 0x24, 0x1c, 255)
            la, lb = x + 30, x + w - 40
            for lx in (la, lb):  # timber legs, lit on the sun's side, a dark outline
                for yy in range(leg_top, 344):
                    for xx in range(lx - 1, lx + 9):
                        img.putpixel((xx, yy), DRK if xx in (lx - 1, lx + 8) else (LIT if xx < lx + 2 else MID))
            for (y0, y1) in ((leg_top + 4, 340), (340, leg_top + 4)):  # an X brace between them (4 px planks)
                for xx in range(la + 8, lb):
                    t = (xx - la - 8) / max(1, lb - la - 8)
                    yc = int(round(y0 + (y1 - y0) * t))
                    for k in range(4):
                        img.putpixel((xx, yc + k), DRK if k in (0, 3) else MID)
            for yy in range(leg_top + 30, leg_top + 34):  # a crossbar
                for xx in range(la + 8, lb):
                    img.putpixel((xx, yy), DRK if yy in (leg_top + 30, leg_top + 33) else LIT)
        img.alpha_composite(im, (x, y))
        if kind == 'lantern':  # its pool on the walk line: one flat step lighter on the lip, 2:1 wide (a source within 24 px)
            for xx in range(max(0, cx - 26), min(640, cx + 26)):
                for yy in range(int(surf), int(surf) + 3):
                    r, g2, bb, a = img.getpixel((xx, yy))
                    if a:
                        img.putpixel((xx, yy), (min(255, r + 18), min(255, g2 + 12), min(255, bb + 4), 255))
    out = os.path.join(ART, 'c%d_play.png' % i)
    img.save(out)
    return 'res://art/arenas/wasteland/c%d_play.png' % i


# ---- the scenes -----------------------------------------------------------------------------------------------------------------------
def v2(a):
    return 'Vector2(%s, %s)' % (a[0], a[1])


def r2(a):
    return 'Rect2(%s, %s, %s, %s)' % tuple(a)


def arr(kind, items, f):
    if not items:
        return 'Array[%s]([])' % kind
    return 'Array[%s]([%s])' % (kind, ', '.join(f(i) for i in items))


def enemy_dict(e):
    s = '{"scene": "%s", "x": %s' % (e['scene'], float(e['x']))
    if 'y' in e:
        s += ', "y": %s' % float(e['y'])
    return s + '}'


def write_chunk(path, name, c, play_tex):
    walls, plats = colliders(c)
    ext = ['[ext_resource type="Script" path="res://game/world/wasteland/wasteland_chunk.gd" id="1_chunk"]']
    if play_tex:
        ext.append('[ext_resource type="Texture2D" path="%s" id="2_play"]' % play_tex)
    lines = ['[gd_scene load_steps=%d format=3]' % (len(ext) + 1), ''] + ext + ['',
             '[node name="%s" type="Node2D"]' % name, 'script = ExtResource("1_chunk")', 'width = 640.0',
             'gaps = %s' % arr('Vector2', c['gaps'], v2), 'platforms = %s' % arr('Rect2', plats, r2),
             'walls = %s' % arr('Rect2', walls, r2), 'vents = %s' % arr('Rect2', c['vents'], r2),
             'slopes = %s' % arr('Vector4', c.get('slopes', []), lambda t: 'Vector4(%s, %s, %s, %s)' % tuple(t)),
             'enemies = %s' % arr('Dictionary', c['enemies'], enemy_dict), 'greybox = %s' % ('false' if play_tex else 'true')]
    if play_tex:
        lines += ['', '[node name="Play" type="Sprite2D" parent="."]', 'z_index = -10', 'texture = ExtResource("2_play")',
                  'centered = false', 'texture_filter = 1']
    open(path, 'w', newline='\n').write('\n'.join(lines) + '\n')


ROOM_TSCN = '''[gd_scene load_steps=5 format=3]

[ext_resource type="Script" path="res://game/world/wasteland/wasteland_room.gd" id="1_room"]
[ext_resource type="PackedScene" path="res://game/actors/hero.tscn" id="2_hero"]
[ext_resource type="Script" path="res://game/world/pixel_camera.gd" id="3_cam"]

[node name="World" type="Node2D"]
script = ExtResource("1_room")
data_path = "%s"

[node name="Chunks" type="Node2D" parent="."]

[node name="LandSpot" type="Marker2D" parent="."]
position = Vector2(%d, 320)

[node name="Hero" parent="." instance=ExtResource("2_hero")]

[node name="Effects" type="Node2D" parent="." groups=["fx_layer"]]

[node name="Camera" type="Camera2D" parent="."]
script = ExtResource("3_cam")
target_path = NodePath("../Hero")
'''


def layers():
    """The painted bands (art/arenas/wasteland/*.png). Spans for a 3840 px place: far 0.047 (one 792 picture), mid 0.15 (1120 px:
    mid_a 0..700, mid_b from 690), near 0.3 (1600 px: near_a, near_b, near_a flipped)."""
    A = 'art/arenas/wasteland/'
    def have(n):
        return os.path.exists(os.path.join(W, A + n + '.png'))
    out = []
    if have('sky_far'):
        out.append({'id': 'far_0', 'path': 'res://' + A + 'sky_far.png', 'scroll': 0.035, 'x': 0, 'y': 0})  # 640 + 0.035 * 4480 = 797 px: one 792 picture
    if have('mid_a'):
        out.append({'id': 'mid_0', 'path': 'res://' + A + 'mid_a.png', 'scroll': 0.15, 'x': 0, 'y': 24})
    if have('mid_b'):
        out.append({'id': 'mid_1', 'path': 'res://' + A + 'mid_b.png', 'scroll': 0.15, 'x': 690, 'y': 36})
    if have('near_a'):
        out.append({'id': 'near_0', 'path': 'res://' + A + 'near_a.png', 'scroll': 0.3, 'x': 0, 'y': 40})
    if have('near_c'):  # bottom-aligned with near_a's bank (near_a's drawn rows end at y 325 + 40)
        out.append({'id': 'near_1', 'path': 'res://' + A + 'near_c.png', 'scroll': 0.3, 'x': 780, 'y': 365 - 192})  # a gap before it: the mid band shows through (no wall of trench)
    if have('near_a'):
        out.append({'id': 'near_2', 'path': 'res://' + A + 'near_a.png', 'scroll': 0.3, 'x': 1240, 'y': 40, 'flip': True})
    if have('near_c'):
        out.append({'id': 'near_3', 'path': 'res://' + A + 'near_c.png', 'scroll': 0.3, 'x': 1640, 'y': 365 - 192, 'flip': True})
    return out


def prop_rects():
    """Every kit prop's world rect (x0, y0, x1, y1) for the checks (tools/r29/checks.py frames, tools/r30/checks30.py floating)."""
    out = []
    for i, c in enumerate(CHUNKS):
        for kind, cx, surf, col in c['props']:
            b = prop_box(kind, cx, surf)
            if b is None:
                continue
            x, y, w, h = b
            out.append({'name': '%s_c%d_%d' % (kind, i, cx), 'texture': 'props/%s.png' % kind, 'collide': col,
                        'rect': [i * 640 + x, y, i * 640 + x + w, y + h]})
    return out


def main():
    os.makedirs(os.path.join(W, 'rooms/wasteland/chunks'), exist_ok=True)
    have_kit = os.path.exists(os.path.join(PROPS, 'ground.png'))
    rows = []
    for i, c in enumerate(CHUNKS):
        name = 'c%d' % i
        play = compose(i, c) if have_kit else None
        write_chunk(os.path.join(W, 'rooms/wasteland/chunks/%s.tscn' % name), name.upper(), c, play)
        rows.append({'id': name, 'path': 'res://rooms/wasteland/chunks/%s.tscn' % name, 'x0': i * 640, 'x1': (i + 1) * 640})
    data = {'_about': 'Run 31 W: the Wasteland, rooms W1-W3 (rooms/wasteland/_build/build_wasteland.py writes this file, the chunks and their play art).',
            'floor_y': FLOOR, 'top': 0, 'bottom': 360, 'exit_pad_px': 24, 'start_x': 96,
            'rooms': [['W1 the Ash Line', 0, 1280], ['W2 the Wire Field', 1280, 2560], ['W3 the Bleeding Pipe', 2560, 3840], ['W4 the Trench', 3840, 5120]],
            'enemy_scenes': [TROOPER, GREN, MULE], 'layers': layers(), 'chunks': rows, 'props': prop_rects()}
    json.dump(data, open(os.path.join(W, 'rooms/wasteland/wasteland.json'), 'w', newline='\n'), indent=1)
    open(os.path.join(W, 'rooms/wasteland/wasteland.tscn'), 'w', newline='\n').write(ROOM_TSCN % ('res://rooms/wasteland/wasteland.json', 96))
    # The Snow-side join stub (greybox): the Rib Gate's pillar as a grey block, then the Ash Line's first screen.
    join = {'walls': [(40, 120, 48, 200)], 'platforms': [], 'gaps': [], 'vents': [], 'enemies': [], 'props': []}
    write_chunk(os.path.join(W, 'rooms/wasteland/chunks/j0.tscn'), 'J0', join, None)
    jd = dict(data)
    jd['_about'] = 'Run 31 W: the Snow-side join stub (greybox): the Rib Gate pillar, then the Ash Line. Built when the Snow exists.'
    jd['start_x'] = 140
    jd['layers'] = [l for l in data['layers'] if l['id'].startswith('far')]
    jd['chunks'] = [{'id': 'j0', 'path': 'res://rooms/wasteland/chunks/j0.tscn', 'x0': 0, 'x1': 640},
                    {'id': 'c0', 'path': 'res://rooms/wasteland/chunks/c0.tscn', 'x0': 640, 'x1': 1280}]
    json.dump(jd, open(os.path.join(W, 'rooms/wasteland/join_snow.json'), 'w', newline='\n'), indent=1)
    open(os.path.join(W, 'rooms/wasteland/join_snow.tscn'), 'w', newline='\n').write(ROOM_TSCN % ('res://rooms/wasteland/join_snow.json', 140))
    print('chunks', len(rows), 'layers', len(data['layers']), 'kit', have_kit)


main()
