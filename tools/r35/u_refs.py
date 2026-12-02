"""Run 35 lane U: the 6 reference sketches in docs/goal35/ui/refs/ (640x360, the game's palette and font).

These are NOT screenshots: game screenshots are the publishers' art, so none was downloaded. Each file is a schematic redrawn from the
facts in the cited source (counts, structure, what lights when) and from how the screen is commonly known; the caption on every sheet says
so and carries the source URL. Their job: sit beside our mock so the structure can be compared (what is lit, how many nodes, how many words).
Run: python tools/r35/u_refs.py
"""
from __future__ import annotations

import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from u_ui_lib import Canvas  # noqa: E402

OUT = "docs/goal35/ui/refs/"


def caption(c: Canvas, title: str, facts: str, src: str) -> None:
    c.rect(0, 0, 640, 22, "ink")
    c.text(6, 4, title, "white")
    c.text(6, 337, "SKETCH redrawn from the cited facts, not a screenshot", "lav")
    c.text(6, 347, src, "steel")
    c.text(634 - c.width(facts), 4, facts, "i3" if False else "steel")


def node(c: Canvas, x: int, y: int, state: str, accent: str, r: int = 9, pips: int = 0) -> None:
    """state: owned (lit, filled), next (outlined), locked (dark)."""
    if state == "owned":
        c.disc(x, y, r, fill=accent, line="white", ring=1.0)
        c.disc(x, y, r - 4, fill="white")
    elif state == "next":
        c.disc(x, y, r, fill="dusk", line=accent, ring=2.0)
        c.disc(x, y, r - 5, fill="cloth")
    else:
        c.disc(x, y, r, fill="ink", line="cloth", ring=1.0)
    for i in range(pips):
        px = x - (pips - 1) * 3 + i * 6
        c.rect(px - 1, y + r + 3, 3, 3, accent if state != "locked" else "cloth")


def ref_ori() -> None:
    c = Canvas("night")
    caption(c, "ORI AND THE BLIND FOREST  ability tree", "3 trees, 8 / 10 / 10 abilities, cost 1-3 points", "kb.speeddemosarchive.com/Ori/Skills_and_Abilities")
    cols = [("s3", 150), ("a3", 320), ("f3", 490)]
    for accent, cx in cols:
        c.disc(cx, 60, 11, fill="dusk", line="steel", ring=1.0)  # the branch's root
        states = ["owned", "owned", "next", "locked", "locked"]
        prev = (cx, 60)
        for i, st in enumerate(states):
            y = 100 + i * 46
            col = accent if st != "locked" else "cloth"
            c.line((prev[0], prev[1] + (11 if i == 0 else 9)), (cx, y - 9), col, 2)
            node(c, cx, y, st, accent, 9, pips=1 + (i % 3))
            prev = (cx, y)
    c.text_c(150, 28, "SURVIVAL", "s4")
    c.text_c(320, 28, "EXPLORATION", "a4")
    c.text_c(490, 28, "OFFENSE", "f4")
    c.text(540, 312, "POINTS  3", "i3")
    c.save(OUT + "ref1_ori_tree.png")


def ref_diablo() -> None:
    c = Canvas("night")
    caption(c, "DIABLO II  skill tab", "3 tabs x 10 skills, shaded arrows = prerequisites", "classic.battle.net/diablo2exp/skills/basics.shtml")
    # three tabs on the right edge, as in the game's skill page (here: along the top, same idea)
    for i, nm in enumerate(["TAB 1", "TAB 2", "TAB 3"]):
        c.rect(40 + i * 70, 30, 66, 16, "dusk" if i else "cloth", "lav")
        c.text_c(40 + i * 70 + 33, 33, nm, "white")
    c.text(560, 33, "POINTS 5", "i3")
    # 6 tier rows x 3 columns, the tiers open at level 1, 6, 12, 18, 24, 30
    xs = [120, 260, 400]
    tiers = [(1, 1), (6, 2), (12, 3), (18, 4), (24, 5), (30, 6)]
    owned = {(0, 0), (1, 0), (1, 1), (2, 1)}
    for r, (lv, _) in enumerate(tiers):
        y = 72 + r * 44
        c.text(40, y + 9, "LV %d" % lv, "lav")
        for k, x in enumerate(xs):
            if (r + k) % 3 == 2 and r not in (0,):  # a gap, so the grid is not full (as in the game)
                continue
            st = "owned" if (r, k) in owned else ("next" if r in (1, 2) else "locked")
            if r > 0 and k < 3:
                prev_y = y - 44 + 28
                c.line((x + 13, prev_y), (x + 13, y), "cloth", 2)
            col = "white" if st == "owned" else ("steel" if st == "next" else "cloth")
            c.rect(x, y, 26, 26, "dusk" if st != "owned" else "cloth", col)
            c.rect(x + 6, y + 6, 14, 14, col if st == "owned" else ("lav" if st == "next" else "night"))
            if st != "locked":
                c.text(x + 29, y + 9, str(1 + (r + k) % 3), "i3")
    c.text(430, 120, "hover = mana cost and details", "lav")
    c.text(430, 134, "red icon = cannot use now", "f4")
    c.save(OUT + "ref2_diablo2_skills.png")


def ref_poe() -> None:
    c = Canvas("ink")
    caption(c, "PATH OF EXILE  passive tree (a cluster)", "small, notable, keystone nodes; spend along a path", "poe2wiki.net/wiki/Passive_Tree_Nodes")
    pts = {
        "start": (320, 300), "a1": (320, 250), "a2": (290, 205), "a3": (350, 205), "n1": (270, 155), "n2": (370, 155),
        "b1": (320, 150), "k": (320, 90), "s1": (220, 215), "s2": (190, 170), "s3": (420, 215), "s4": (450, 170), "n3": (150, 125), "n4": (490, 125),
    }
    edges = [("start", "a1"), ("a1", "a2"), ("a1", "a3"), ("a2", "n1"), ("a3", "n2"), ("n1", "b1"), ("n2", "b1"), ("b1", "k"), ("a2", "s1"), ("s1", "s2"), ("s2", "n3"),
             ("a3", "s3"), ("s3", "s4"), ("s4", "n4")]
    lit = {"start", "a1", "a2", "a3", "n1", "b1"}
    reach = {"n2", "s1", "s3"}
    for a, b in edges:
        col = "steel" if (a in lit and b in lit) else ("lav" if (a in lit or b in lit) else "dusk")
        c.line(pts[a], pts[b], col, 2 if col != "dusk" else 1)
    size = {"start": 7, "n1": 9, "n2": 9, "n3": 9, "n4": 9, "k": 13}
    for nm, (x, y) in pts.items():
        r = size.get(nm, 5)
        if nm in lit:
            c.disc(x, y, r, fill="white", line="steel", ring=1)
        elif nm in reach:
            c.disc(x, y, r, fill="night", line="steel", ring=1)
        else:
            c.disc(x, y, r, fill="ink", line="cloth", ring=1)
    c.text(40, 60, "lit = taken", "white")
    c.text(40, 74, "outlined = next", "steel")
    c.text(40, 88, "dark = far", "lav")
    c.text(40, 108, "big = notable, biggest = keystone", "lav")
    c.save(OUT + "ref3_poe_cluster.png")


def ref_hollow() -> None:
    c = Canvas("dusk")
    caption(c, "HOLLOW KNIGHT  HUD (top left)", "0 words: masks = health, vessel = soul", "hollowknight.wiki/w/SOUL  and  /w/Knight")
    # soul vessel: a circle filling with white liquid, eye holes
    c.disc(52, 62, 17, fill="night", line="white", ring=2)
    c.disc(52, 62, 13, fill="steel")
    c.rect(36, 44, 33, 14, "night")  # the unfilled top of the vessel
    c.rect(44, 60, 4, 5, "ink")
    c.rect(56, 60, 4, 5, "ink")
    # five masks, the last one empty
    for i in range(5):
        x = 82 + i * 20
        if i < 4:
            c.rect(x, 52, 14, 16, "white", "steel")
            c.rect(x + 3, 58, 3, 4, "ink")
            c.rect(x + 8, 58, 3, 4, "ink")
        else:
            c.rect(x, 52, 14, 16, "night", "cloth")
    c.text(40, 120, "no numbers, no labels", "lav")
    c.text(40, 134, "shape + fill + brightness say it all", "lav")
    # vessels (extra soul) to the left, small circles
    c.disc(20, 100, 5, fill="night", line="steel", ring=1)
    c.save(OUT + "ref4_hollow_knight_hud.png")


def ref_terraria() -> None:
    c = Canvas("night")
    caption(c, "TERRARIA  hotbar", "10 slots, one highlighted, keys 1-0", "terraria.wiki.gg/wiki/Hotbar")
    for i in range(10):
        x = 20 + i * 38
        sel = i == 0
        c.rect(x, 40, 34, 34, "cloth" if sel else "dusk", "white" if sel else "lav")
        if sel:
            c.rect(x - 1, 39, 36, 36, None, "i3" if False else "white")
        c.rect(x + 9, 49, 16, 16, "steel" if sel else "lav")
        c.text(x + 3, 42, str((i + 1) % 10), "white" if sel else "lav")
    c.text(20, 80, "COPPER SWORD", "white")
    c.text(20, 120, "the selected slot is the brightest and framed;", "lav")
    c.text(20, 134, "the name of the selected item shows under it", "lav")
    c.save(OUT + "ref5_terraria_hotbar.png")


def ref_deadcells() -> None:
    c = Canvas("night")
    caption(c, "DEAD CELLS  weapon and skill slots", "2 weapons (mouse L / R) + 2 skills, skills show cooldown", "webpages.charlotte.edu/aatkin26/DeadCells/index.html (fan page)")
    # health flask + 4 slots in a row, bottom-left style, drawn top-left here
    c.rect(20, 40, 22, 30, "f2", "steel")  # flask
    c.rect(22, 54, 18, 14, "f3")
    names = ["L", "R", "1", "2"]
    for i in range(4):
        x = 60 + i * 38
        c.rect(x, 40, 32, 32, "dusk", "steel" if i < 2 else "lav")
        c.rect(x + 8, 48, 16, 16, ["steel", "s3", "a3", "i2"][i])
        c.text(x + 2, 62, names[i], "white")
        if i == 3:
            c.dither(x + 1, 41, 30, 20, "ink", 11)  # cooldown veil, draining from the top
            c.rect(x + 1, 61, 30, 1, "i2")
    c.text(20, 100, "weapons = primary on the left, secondary beside it", "lav")
    c.text(20, 114, "a slot dims while it recharges (a veil that drains)", "lav")
    c.save(OUT + "ref6_dead_cells_hud.png")


if __name__ == "__main__":
    ref_ori()
    ref_diablo()
    ref_poe()
    ref_hollow()
    ref_terraria()
    ref_deadcells()
    print("6 refs written to", OUT)
