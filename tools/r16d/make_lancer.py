"""Run 16 lane D: the Thrall Lancer's sheet = the Gilt Duelist's drawings (same cells and clips, the pack the Thrall's body came from), re-dyed:
the bone armour goes to dark iron (palette darks and steel), the cape stays wine (Desire's sway, like the Thrall), and the BLADE keeps its
pale steel (the pixels ahead of the hand), so the danger is the one light thing on a dark body. No gold anywhere on it.
Run from the repo root: python tools/r16d/make_lancer.py"""
import json
from PIL import Image

MAP = {"#f4eee0": "#766c98", "#f8f2e0": "#b5b4d0", "#d9cbb0": "#4a4e5c", "#b8a58a": "#2e2742", "#b5b4d0": "#766c98",
       "#766c98": "#4a4e5c", "#6b4c8a": "#2e2742", "#9c6a42": "#4e1030", "#b08d57": "#7a3f48", "#8f80f0": "#766c98"}
CELL = (56, 50)
ANCHOR = (25, 50)


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))


M = {rgb(k): rgb(v) for k, v in MAP.items()}
src = Image.open("assets/enemies/gilt_duelist/gilt_duelist.png").convert("RGBA")
im = src.copy()
px = im.load()
sp = src.load()


def blade(x, y):
    """A pale pixel of the blade: ahead of the hand, and on a thin run (the blade is 1-3 px thick; the armour is a blob)."""
    lx = x % CELL[0] - ANCHOR[0]
    ly = y % CELL[1] - ANCHOR[1]
    if lx < 9 or ly < -46 or ly > -12:
        return False
    pale = (rgb("#f4eee0"), rgb("#f8f2e0"), rgb("#b5b4d0"), rgb("#d9cbb0"))
    if sp[x, y][:3] not in pale:
        return False
    # thickness along the column and the row through this pixel
    def run(dx, dy):
        n = 1
        for s in (1, -1):
            qx, qy = x + dx * s, y + dy * s
            while 0 <= qx < src.width and 0 <= qy < src.height and sp[qx, qy][3] and sp[qx, qy][:3] in pale:
                n += 1
                qx += dx * s
                qy += dy * s
        return n
    return min(run(1, 0), run(0, 1)) <= 3


for y in range(im.height):
    for x in range(im.width):
        p = sp[x, y]
        if p[3] and p[:3] in M and not blade(x, y):
            px[x, y] = M[p[:3]] + (255,)
im.save("assets/enemies/thrall_lancer/thrall_lancer.png")
meta = json.load(open("assets/enemies/gilt_duelist/gilt_duelist.json"))
meta["id"] = "thrall_lancer"
meta["clips"]["lunge"] = meta["clips"].pop("thrust")
json.dump(meta, open("assets/enemies/thrall_lancer/thrall_lancer.json", "w"), indent=1)
print("ok", im.size)


# ---- the wind-up row (row 5, "coil"): no pack drawing draws the blade BACK, so the coil is built from the pack's own pixels: the crouched
# body of the hurt clip (head down, cape flaring behind) with the lunge clip's blade cocked back at the hip. 5 drawings.
def cell_of(img, row, col):
    return img.crop((col * CELL[0], row * CELL[1], (col + 1) * CELL[0], (row + 1) * CELL[1]))


def blade_of(row, col):
    out = Image.new("RGBA", CELL, (0, 0, 0, 0))
    o = out.load()
    for yy in range(CELL[1]):
        for xx in range(CELL[0]):
            X, Y = col * CELL[0] + xx, row * CELL[1] + yy
            if sp[X, Y][3] and blade(X, Y):
                o[xx, yy] = sp[X, Y]
    return out


def no_pale(c):
    """The hurt drawings keep a pale mask and hand: on the lancer they go to dark iron like the rest."""
    q = c.load()
    for yy in range(c.height):
        for xx in range(c.width):
            p = q[xx, yy]
            if p[3] and p[:3] in M:
                q[xx, yy] = M[p[:3]] + (255,)
    return c


BLADE = blade_of(2, 3)
bb = BLADE.getbbox()
print("blade bbox in the lunge's 4th drawing", bb)
sheet = Image.new("RGBA", (im.width, im.height + CELL[1]), (0, 0, 0, 0))
sheet.paste(im, (0, 0))
# [body (row, col) of the dyed sheet, body shift x, blade shift (x, y) or None]
COIL = [((2, 1), 0, None), ((3, 2), 0, (-7, 3)), ((3, 3), 0, (-10, 5)), ((3, 4), -1, (-12, 6)), ((3, 3), -1, (-11, 5))]
for k, (rc, bx, bl) in enumerate(COIL):
    body = no_pale(cell_of(im, rc[0], rc[1])) if rc[0] == 3 else cell_of(im, rc[0], rc[1])
    cell = Image.new("RGBA", CELL, (0, 0, 0, 0))
    cell.paste(body, (bx, 0), body)
    if bl is not None:
        cell.paste(BLADE, (bl[0] + bx, bl[1]), BLADE)
    sheet.paste(cell, (k * CELL[0], 5 * CELL[1]))
# the hurt row itself: no pale leftovers
for c in range(7):
    t = no_pale(cell_of(im, 3, c))
    sheet.paste(t, (c * CELL[0], 3 * CELL[1]))
sheet.save("assets/enemies/thrall_lancer/thrall_lancer.png")
meta["clips"]["coil"] = {"row": 5, "frames": 5, "fps": 8, "loop": False}
json.dump(meta, open("assets/enemies/thrall_lancer/thrall_lancer.json", "w"), indent=1)
print("coil row ok", sheet.size)
