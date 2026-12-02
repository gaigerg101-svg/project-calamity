"""Run 36 K item 3: the skill tree v2 mock (640x360, native pixels, the game's palette, font and the new unique icons; rule K4-K7, UI rules).
    python tools/r36/k_mock_tree.py             -> docs/goal36/ui/tree_v2_mock_a.png (top of the tree, a fork node chosen), tree_v2_mock_b.png (scrolled: movement)
Words counted by u_ui_lib.words_of: the panel (name + one line + cost digit) and nothing else."""
from __future__ import annotations

import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "r35"))
from PIL import Image  # noqa: E402
from u_ui_lib import ROOT, Canvas, rgb, words_of  # noqa: E402

OUT = "docs/goal36/ui/"
ICONS = "assets/ui/r36/icons/"
ROW_H = 104
VIEW = (16, 16, 400, 328)  # x, y, w, h of the tree's window
PANEL = (428, 16, 196, 328)
# row -> (icon prefix, ids) ; every row: trunk 3 then a fork of 2 + 2
ROWS = [
    ("sword", ["ferrum_t1", "ferrum_t2", "ferrum_t3", "ferrum_a4", "ferrum_a8", "ferrum_b4", "ferrum_b8"]),
    ("magic", ["arcanum_t1", "arcanum_t2", "arcanum_t3", "arcanum_a4", "arcanum_a8", "arcanum_b4", "arcanum_b8"]),
    ("bow", ["sagitta_t1", "sagitta_t2", "sagitta_t3", "sagitta_a4", "sagitta_a8", "sagitta_b4", "sagitta_b8"]),
    ("move", ["jump", "double_jump", "grapple", "dash", "dash2", "float", "wings"]),
]
COLX = [64, 130, 196, 262, 328]
# node k of a row -> (column, dy)
SHAPE = [(0, 0), (1, 0), (2, 0), (3, -26), (4, -26), (3, 26), (4, 26)]


def icon(c: Canvas, name: str, cx: int, cy: int, mode: str) -> None:
    im = Image.open(os.path.join(ROOT, ICONS + name + ".png")).convert("RGBA")
    if mode == "locked":
        px = im.load()
        col = rgb("cloth")
        for y in range(im.height):
            for x in range(im.width):
                if px[x, y][3]:
                    px[x, y] = col + (255,)
    c.img.paste(im, (cx - 16, cy - 16), im)


def node(c: Canvas, name: str, cx: int, cy: int, state: str, end: bool = False, cost: int = 0, sel: bool = False) -> None:
    r = 22 if end else 19
    if state == "owned":
        c.disc(cx, cy, r + 3, line="lav", ring=1)
        c.disc(cx, cy, r, fill="steel", line="white", ring=2)
        icon(c, name, cx, cy, "owned")
    elif state == "buyable":
        c.disc(cx, cy, r + 3, line="white", ring=1)
        c.disc(cx, cy, r, fill="dusk", line="steel", ring=2)
        icon(c, name, cx, cy, "owned")
        if cost:
            ic = Image.open(os.path.join(ROOT, "assets/ui/kit/ichor_icon.png")).convert("RGBA")
            c.img.paste(ic, (cx - 9, cy + r + 4), ic)
            c.text(cx + 1, cy + r + 4, str(cost), "white")
    else:
        c.disc(cx, cy, r, fill="night", line="dusk", ring=1)
        icon(c, name, cx, cy, "locked")
    if sel:  # the pointer: an arrow resting on the node's lower right
        for k in range(9):
            c.rect(cx + r - 6, cy + r - 8 + k, 1 + min(k, 8 - k) + (1 if k < 5 else 0), 1, "white")
        c.rect(cx + r - 6, cy + r - 9, 1, 11, "ink")
        for k in range(5):
            c.rect(cx + r - 5, cy + r - 8 + k, 1 + k, 1, "white")
        c.rect(cx + r - 2, cy + r - 1, 2, 5, "white")


def link(c: Canvas, a: tuple, b: tuple, lit: bool) -> None:
    col = "steel" if lit else "cloth"
    (x0, y0), (x1, y1) = a, b
    if y0 == y1:
        c.rect(x0, y0 - 1, x1 - x0, 3 if lit else 2, col)
    else:  # an elbow: horizontal, vertical, horizontal
        mx = x0 + (x1 - x0) // 2
        c.rect(x0, y0 - 1, mx - x0, 3 if lit else 2, col)
        c.rect(mx - 1, min(y0, y1), 3 if lit else 2, abs(y1 - y0) + 1, col)
        c.rect(mx, y1 - 1, x1 - mx, 3 if lit else 2, col)


def frame(c: Canvas, x: int, y: int, w: int, h: int) -> None:
    c.rect(x, y, w, h, None, "ink")
    c.rect(x + 1, y + 1, w - 2, h - 2, None, "dusk")
    c.rect(x + 2, y + 2, w - 4, h - 4, None, "cloth")
    c.rect(x + 3, y + 3, w - 6, h - 6, None, "dusk")
    for (qx, qy) in ((x + 1, y + 1), (x + w - 6, y + 1), (x + 1, y + h - 6), (x + w - 6, y + h - 6)):
        c.rect(qx, qy, 5, 5, "lav", "ink")


def scroll(row_states: dict, y_off: int, selected: tuple, title: str, line: str, cost: int, clip_png: str, found: bool = False, owned: bool = False) -> Canvas:
    c = Canvas("night")
    vx, vy, vw, vh = VIEW
    # the tree is drawn on a canvas then clipped to the window
    layer = Canvas("night")
    for r, (rname, ids) in enumerate(ROWS):
        cy0 = 84 + r * ROW_H - y_off
        pts = []
        for k, (col, dy) in enumerate(SHAPE):
            pts.append((COLX[col], cy0 + dy))
        sts = row_states[rname]
        links = [(0, 1), (1, 2), (2, 3), (3, 4), (2, 5), (5, 6)]
        for a, b in links:
            link(layer, (pts[a][0] + 20, pts[a][1]), (pts[b][0] - 20, pts[b][1]), sts[a] == "owned" and sts[b] == "owned")
        for k, nm in enumerate(ids):
            sel = selected == (rname, k)
            node(layer, nm, pts[k][0], pts[k][1], sts[k], end=k in (4, 6), cost=2 if (sts[k] == "buyable" and rname != "move") else 0, sel=sel)
    crop = layer.img.crop((vx, vy, vx + vw, vy + vh))
    c.img.paste(crop, (vx, vy))
    c.d = c.d.__class__(c.img)
    c.d.fontmode = "1"
    frame(c, 8, 8, 412, 344)
    ic = Image.open(os.path.join(ROOT, "assets/ui/kit/ichor_icon.png")).convert("RGBA")  # the purse: the flame and what he holds
    c.img.paste(ic, (374, 22), ic)
    c.text(388, 22, "4", "white")
    c.counted_extra = ["4"]
    # scroll bar (left edge, inside the frame): track + thumb
    total = 4 * ROW_H + 64
    c.rect(11, 20, 2, 320, "dusk")
    th = int(320 * vh / total)
    ty = 20 + int((320 - th) * y_off / max(1, total - vh))
    c.rect(11, ty, 2, th, "lav")
    # the detail panel
    px, py, pw, ph = PANEL
    frame(c, px - 4, py - 8, pw + 8, ph + 16)
    c.text_c(px + pw // 2, py + 6, title, "white")
    cx = px + pw // 2
    c.rect(cx - 49, py + 28, 98, 98, "ink", "lav")
    clip = Image.open(os.path.join(ROOT, clip_png)).convert("RGB").resize((96, 96), Image.NEAREST)
    c.img.paste(clip, (cx - 48, py + 29))
    for k in range(8):  # the loop's progress: a 1 px line under the clip, lit part moving
        c.rect(cx - 48 + k * 12, py + 130, 11, 1, "white" if k < 5 else "cloth")
    # one line, wrapped by hand to the panel width
    words = line.split()
    rows_t, cur = [], ""
    for w in words:
        t = (cur + " " + w).strip()
        if c.width(t) > pw - 20:
            rows_t.append(cur)
            cur = w
        else:
            cur = t
    rows_t.append(cur)
    for i, t in enumerate(rows_t):
        c.text_c(cx, py + 144 + i * 11, t, "steel")
    # the cost
    if found:  # a power found in the world: a padlock until it is, a tick when it is
        if owned:
            for k in range(5):
                c.rect(cx - 8 + k, py + 276 + k, 3, 2, "white")
            for k in range(8):
                c.rect(cx - 3 + k, py + 280 - k, 3, 2, "white")
        else:
            c.rect(cx - 6, py + 276, 12, 10, "steel", "ink")
            c.rect(cx - 4, py + 270, 8, 7, None, "steel")
            c.rect(cx - 3, py + 271, 6, 5, None, "steel")
            c.rect(cx - 1, py + 279, 2, 4, "ink")
    else:
        ic = Image.open(os.path.join(ROOT, "assets/ui/kit/ichor_icon.png")).convert("RGBA")
        c.img.paste(ic, (cx - 14, py + 273), ic)
        c.text(cx + 2, py + 275, str(cost), "white")
    c.counted = [title, line, str(cost)]
    return c


def main() -> int:
    own, buy, lock = "owned", "buyable", "locked"
    states = {
        "sword": [own, own, own, buy, lock, buy, lock],
        "magic": [own, buy, lock, lock, lock, lock, lock],
        "bow": [own, lock, lock, lock, lock, lock, lock],
        "move": [own, own, lock, lock, lock, lock, lock],
    }
    hero = "proofs/r36/k/wings_a/frames/f060.png"
    a = scroll(states, 0, ("sword", 3), "BLOODSTEEL", "Hits make foes bleed. Bleeding foes heal you.", 2, hero)
    p = a.save(OUT + "tree_v2_mock_a.png")
    print(p, "words", words_of(a.counted))
    b = scroll(states, 222, ("move", 3), "DASH", "A burst forward. Back in one breath, even airborne.", 0, hero, found=True, owned=False)
    p = b.save(OUT + "tree_v2_mock_b.png")
    print(p, "words", words_of(b.counted))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
