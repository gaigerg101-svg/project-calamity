"""Run 35 lane U, item 1: the skill tree mock (640x360, native pixels, the game's palette, font and icons).

Python u_mock_tree.py [state]   state: a = just woke (root owned, node 2 buyable), b = tier 3 (both forks buyable), c = path A taken (4A owned, 8A buyable)
Writes docs/goal35/ui/skill_tree_mock_<state>.png  (the fresh-eyes test looks at `a`).
The words on this screen (counted with u_ui_lib.words_of): Q, E, the Ichor number, the cost digit(s) on what can be bought, the hover name (an item name).
"""
from __future__ import annotations

import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from u_ui_lib import Canvas, words_of  # noqa: E402

OUT = "docs/goal35/ui/"
ICON_SWORD = "assets/ui/icons/r10/ferrum.png"
ICON_MAGIC = "assets/ui/icons/r35/staff.png"
ICON_BOW = "assets/ui/icons/r10/sagitta.png"
ICON_ICHOR = "assets/ui/kit/ichor_icon.png"
MOVES = ["assets/ui/icons/tab/jump.png", "assets/ui/icons/tab/dash.png", "assets/ui/icons/tab/parry.png", "assets/ui/icons/tab/grapple.png"]

# flame (Ember path), 12x12, hand-drawn on the game's ramp: o = ichor_2, y = ichor_3, w = ichor_4, r = ferrum_3, . = clear
FLAME = [
    ".....r......",
    "....rr......",
    "....rro.....",
    "...rroo.r...",
    "...rooyr.r..",
    "..rooyyor...",
    "..rooyyyor..",
    ".rooyywyyor.",
    ".rooyywwyor.",
    ".rooyyywyor.",
    "..rooyyyor..",
    "...rrooorr..",
]
FLAME_COL = {"o": "#bf5700", "y": "#e8823a", "w": "#ffc890", "r": "#8a4410"}  # the umbra (orange) ramp: gold stays parry only


def draw_ascii(c: Canvas, x: int, y: int, rows: list[str], cols: dict[str, str], dim: int = 0) -> None:
    from u_ui_lib import rgb
    ink = rgb("ink")
    f = max(0.0, 1.0 - dim / 16.0)
    for j, row in enumerate(rows):
        for i, ch in enumerate(row):
            if ch in cols:
                r, g, b = rgb(cols[ch])
                c.img.putpixel((x + i, y + j), (int(ink[0] + (r - ink[0]) * f), int(ink[1] + (g - ink[1]) * f), int(ink[2] + (b - ink[2]) * f)))


def key_chip(c: Canvas, x: int, y: int, ch: str) -> None:
    c.rect(x, y, 15, 15, "dusk", "lav")
    c.text(x + 5, y + 3, ch, "white")


def tree_node(c: Canvas, cx: int, cy: int, r: int, state: str, icon: str | None, icon_size: int = 16, school: str = "f3", flame: bool = False, cost: int = 0) -> None:
    """state: owned = lit and filled; buyable = outlined (a ring, a gap, a ring); locked = a dark silhouette."""
    if state == "owned":
        c.disc(cx, cy, r + 3, fill=None, line="lav", ring=1)
        c.disc(cx, cy, r, fill="steel", line="white", ring=2)  # lit: a bright plate (buyable stays a dark plate with a ring)
        ic_dim = 0
    elif state == "buyable":
        c.disc(cx, cy, r + 3, fill=None, line="steel", ring=1)
        c.disc(cx, cy, r, fill="dusk", line="white", ring=2)
        ic_dim = 3
    else:
        c.disc(cx, cy, r, fill="ink", line="cloth", ring=1)
        ic_dim = 12
    if flame:
        draw_ascii(c, cx - 6, cy - 6, FLAME, FLAME_COL, ic_dim)
    elif icon:
        c.paste_icon(icon, cx - icon_size // 2, cy - icon_size // 2, dim=ic_dim)
    if cost and state == "buyable":
        shard_w = 7
        txt = str(cost)
        tw = c.width(txt)
        total = shard_w + 2 + tw
        x0 = cx - total // 2
        y0 = cy + r + 7
        c.paste_icon(ICON_ICHOR, x0, y0)
        c.text(x0 + shard_w + 2, y0 - 1, txt, "i4")


def elbow(c: Canvas, p0: tuple[int, int], p1: tuple[int, int], col: str, w: int = 2) -> None:
    """Horizontal, then vertical, then horizontal: a clean pixel elbow from p0 to p1."""
    mx = (p0[0] + p1[0]) // 2
    c.line(p0, (mx, p0[1]), col, w)
    c.line((mx, p0[1]), (mx, p1[1]), col, w)
    c.line((mx, p1[1]), p1, col, w)


def swing(c: Canvas, cx: int, cy: int, r: int, thick: int, col: str, hi: str) -> None:
    """A crescent: inside the big circle, outside the one pushed up-left by `thick`."""
    for y in range(cy - r - 1, cy + r + 2):
        for x in range(cx - r - 1, cx + r + 2):
            d1 = ((x + 0.5 - cx) ** 2 + (y + 0.5 - cy) ** 2) ** 0.5
            d2 = ((x + 0.5 - (cx - thick)) ** 2 + (y + 0.5 - (cy - thick)) ** 2) ** 0.5
            if d1 <= r and d2 > r and x >= cx - r // 2:
                c.px(x, y, hi if d1 > r - 2 else col)


def render(state: str) -> str:
    c = Canvas("night")
    # frame
    c.rect(3, 3, 634, 354, None, "cloth")
    c.rect(5, 5, 630, 350, None, "dusk")
    words: list[str] = []

    # top: Q  [sword] magic bow  E          Ichor
    key_chip(c, 232, 20, "Q")
    key_chip(c, 393, 20, "E")
    for j in range(7):  # a small arrow on each side of the weapon strip: "switch to the one beside it"
        c.rect(222 - j // 2 + 3, 24 + j if j < 4 else 24 + j, 1, 1, "steel") if False else None
    for j, row in enumerate(["...#", "..##", ".###", "####", ".###", "..##", "...#"]):
        for i, ch in enumerate(row):
            if ch == "#":
                c.px(221 + i, 23 + j, "steel")
    for j, row in enumerate(["#...", "##..", "###.", "####", "###.", "##..", "#..."]):
        for i, ch in enumerate(row):
            if ch == "#":
                c.px(414 + i, 23 + j, "steel")
    words += ["Q", "E"]
    slots = [(ICON_SWORD, True), (ICON_MAGIC, False), (ICON_BOW, False)]
    for i, (ic, on) in enumerate(slots):
        x = 258 + i * 40
        if on:
            c.rect(x - 2, 12, 32, 32, "lav")
            c.rect(x, 14, 28, 28, "cloth", "white")
            c.rect(x + 1, 15, 26, 26, None, "white")
            c.paste_icon(ic, x + 6, 20)
        else:
            c.rect(x, 17, 28, 28, "night", "cloth")
            c.paste_icon(ic, x + 6, 23, dim=9)
    c.paste_icon(ICON_ICHOR, 566, 22)
    ichor = {"a": 3, "b": 4, "c": 14}[state]
    c.text(578, 21, str(ichor), "i4")
    words.append(str(ichor))

    # the tree (horizontal: trunk left to right, then the fork)
    ty = 176
    root, n2, n3 = (86, ty), (166, ty), (246, ty)
    a1, b1 = (330, 112), (330, 240)
    a2, b2 = (432, 112), (432, 240)
    own = {"a": {"root"}, "b": {"root", "n2", "n3"}, "c": {"root", "n2", "n3", "a1"}}[state]
    buy = {"a": {"n2"}, "b": {"a1", "b1"}, "c": {"a2"}}[state]

    def st(n: str) -> str:
        return "owned" if n in own else ("buyable" if n in buy else "locked")

    def seg(p0: tuple[int, int], p1: tuple[int, int], na: str, nb: str, elbowed: bool = False) -> None:
        if na in own and nb in own:
            col = "white"
        elif na in own and nb in buy:
            col = "steel"
        else:
            col = "cloth"
        if elbowed:
            elbow(c, p0, p1, col)
        else:
            c.line(p0, p1, col, 2)

    seg((root[0] + 18, ty), (n2[0] - 15, ty), "root", "n2")
    seg((n2[0] + 15, ty), (n3[0] - 15, ty), "n2", "n3")
    seg((n3[0] + 15, ty), (a1[0] - 15, a1[1]), "n3", "a1", True)
    seg((n3[0] + 15, ty), (b1[0] - 15, b1[1]), "n3", "b1", True)
    seg((a1[0] + 15, a1[1]), (a2[0] - 19, a2[1]), "a1", "a2")
    seg((b1[0] + 15, b1[1]), (b2[0] - 19, b2[1]), "b1", "b2")

    cost = {"n2": 1, "a1": 2, "b1": 2, "a2": 13, "b2": 13}
    tree_node(c, root[0], root[1], 18, st("root"), ICON_SWORD, 16)
    tree_node(c, n2[0], n2[1], 15, st("n2"), ICON_SWORD, 16, cost=cost["n2"])
    tree_node(c, n3[0], n3[1], 15, st("n3"), ICON_SWORD, 16, cost=cost.get("n3", 0))
    tree_node(c, a1[0], a1[1], 15, st("a1"), "assets/skill_icons/r10c/sword_bleed.png", 12, cost=cost["a1"])
    tree_node(c, b1[0], b1[1], 15, st("b1"), None, 12, flame=True, cost=cost["b1"])
    tree_node(c, a2[0], a2[1], 19, st("a2"), "assets/skill_icons/r10c/sword_bleed.png", 12, cost=cost["a2"])
    tree_node(c, b2[0], b2[1], 19, st("b2"), None, 12, flame=True, cost=cost["b2"])
    for n in ("n2", "a1", "b1", "a2"):
        if n in buy:
            words.append(str(cost[n]))

    # hover card on the buyable node: a name and a before / after pair, no sentence
    hx, hy, hw, hh = 482, 118, 142, 134
    hover_name = {"a": "TEMPERED", "b": "BLOODSTEEL", "c": "ICHOR BLADE"}[state]
    c.rect(hx, hy, hw, hh, "night", "lav")
    c.rect(hx + 1, hy + 1, hw - 2, hh - 2, None, "dusk")
    c.text(hx + 8, hy + 7, hover_name, "white")
    words.append(hover_name)  # an item name: excluded from the budget by the rule; counted here for honesty
    for k, (lab, big) in enumerate([("", False), ("", True)]):
        px0 = hx + 8 + k * 64
        c.rect(px0, hy + 28, 56, 56, "ink", "cloth")
        if not big:
            swing(c, px0 + 36, hy + 62, 24, 5, "steel", "white")
        else:
            swing(c, px0 + 38, hy + 62, 26, 9, "f3", "f4")
            c.rect(px0 + 40, hy + 36, 2, 2, "white")
            c.rect(px0 + 46, hy + 40, 2, 2, "i4") if state == "c" else None
    # an arrow between the two pictures (a shape, not a word): 7 wide, 9 tall, white, in the 8 px gap
    ax, ay = hx + 8 + 56 + 1, hy + 28 + 28 - 4
    for j, row in enumerate(["...#...", "....#..", ".....#.", "#######", ".....#.", "....#..", "...#..."]):
        for i, ch in enumerate(row):
            if ch == "#":
                c.px(ax + i, ay + 1 + j, "white")
    # the cost of the thing under the cursor, as the same shard + digit used on the node
    c.paste_icon(ICON_ICHOR, hx + 8, hy + 96)
    hc = {"a": 1, "b": 2, "c": 13}[state]
    c.text(hx + 19, hy + 95, str(hc), "i4")
    words.append(str(hc))

    # the pointer rests on the node the card describes (a shape that says "click here")
    cur = {"a": n2, "b": a1, "c": a2}[state]
    CUR = ["#...........", "##..........", "#o#.........", "#oo#........", "#ooo#.......", "#oooo#......", "#ooooo#.....", "#oooooo#....", "#ooooooo#...", "#oooo#####..", "#oo#o#......", "#o#.#o#.....", "##..#o#.....", "#....##....."]
    for j, row in enumerate(CUR):
        for i, ch in enumerate(row):
            if ch in "#o":
                c.px(cur[0] + 6 + i, cur[1] + 8 + j, "ink" if ch == "#" else "white")

    # the earned movement powers, one row at the bottom (no labels)
    c.line((150, 312), (490, 312), "cloth", 1)
    x0 = 320 - (len(MOVES) * 16 + (len(MOVES) - 1) * 14) // 2
    for i, mv in enumerate(MOVES):
        c.paste_icon(mv, x0 + i * 30, 326)

    path = c.save(OUT + "skill_tree_mock_%s.png" % state)
    n = words_of(words)
    print(path, "words counted:", n, "(budget 12; the hover name is an item name)")
    return path


if __name__ == "__main__":
    for s in (sys.argv[1:] or ["a", "b", "c"]):
        render(s)
