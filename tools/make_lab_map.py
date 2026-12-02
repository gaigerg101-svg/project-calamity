#!/usr/bin/env python3
"""Writes rooms/test/movement_lab_map.txt, the greybox movement lab (kickoff P1).

Legend: '#' solid  '-' one-way  '^' spike  'L' lantern (pogo target)
        'P' hero start  'M' platform moving right 4 tiles  'V' lift moving up 18 tiles
        '_' 3 px ledge lip on the cell floor  '.' empty
        'S' relic shrine (Bottled Sigh)  'Q' ledge prize (the payoff)  'T' turret facing left
        'D' ram dummy  'X' cracked wall cell (a rectangle of X is one wall)
        'O' grapple ring (Leviathan Line anchor, free-floating)
        '1'..'5' doors (Night 02 lane B): 1 Bright room, 2 Rain room, 3 Pitch-black room, 4 Golem arena, 5 Desire's arena (movement_lab.gd _door)
One char = one 16x16 tile. The room script reads the file; edit the text directly too.
"""
from pathlib import Path

W, H = 450, 34
g = [["." for _ in range(W)] for _ in range(H)]


def fill(x0: int, y0: int, x1: int, y1: int, c: str) -> None:
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            g[y][x] = c


# frame + ground
fill(0, 0, W - 1, 1, "#")
fill(0, 0, 1, H - 1, "#")
fill(W - 2, 0, W - 1, H - 1, "#")
fill(0, 28, W - 1, H - 1, "#")

# A: start + run strip
g[27][4] = "P"
# Night 02 (lane B): four doors on the start strip. 1 Bright room, 2 Rain room, 3 Pitch-black room (those two rooms come in
# block B1b; a door whose scene does not exist yet stays shut), 4 the Ichor Golem's arena, 5 Desire's arena (Night 02 B3).
for _i, _col in enumerate((8, 11, 14, 17, 20)):
    g[27][_col] = str(_i + 1)
g[27][6] = "6"  # Run 03 B4: the Veinwyrm's door (6), left of the Bright room door
# B: jump heights 2, 4, 6 tiles (6 needs the mantle)
fill(22, 26, 24, 27, "#")
fill(27, 24, 29, 27, "#")
fill(32, 22, 34, 27, "#")
# C: gaps of 3, 5, 6 tiles over spikes
for x0, x1 in ((41, 43), (47, 51), (56, 61)):
    fill(x0, 28, x1, 30, ".")
    fill(x0, 30, x1, 30, "^")
# D: one-way tower (drop-through practice)
fill(66, 24, 71, 24, "-")
fill(72, 20, 77, 20, "-")
fill(66, 16, 71, 16, "-")
fill(72, 12, 77, 12, "-")
# E: low slab with 1-tile holes (head-bump corner correction)
fill(82, 24, 93, 24, "#")
g[24][85] = "."
g[24][89] = "."
# F: ledge lips to roll or run over
for x in (95, 99, 100):
    g[27][x] = "_"
# G: wide spike pit, cross it by pogo on two lanterns (80 px apart = one bounce)
fill(106, 28, 117, 30, ".")
fill(106, 30, 117, 30, "^")
g[24][109] = "L"
g[24][114] = "L"
# H: a platform carries you over a pit, a lift climbs a shaft to a tall tower,
# and a high one-way bridge leads back left for a long fall
fill(124, 28, 129, 30, ".")
fill(124, 30, 129, 30, "^")
g[27][124] = "M"
fill(132, 28, 133, 30, ".")
fill(132, 30, 133, 30, "^")
g[27][132] = "V"
fill(134, 10, 137, 27, "#")
fill(98, 10, 131, 10, "-")

# Run 33 P: 17 tiles (272 px, cols 145-161) since the 8-frame dash (GG 18 Nov): best plain jump 2575 (Momentum) < far edge 2592.
# I: the dash strip (night 01 block B). Walk off the tower, run right: an 18-tile gap (288 px, cols 145-162) that no
# plain run-jump crosses in ANY preset (Crisp jump = 168 px, D2 Port less, Momentum best plain jump measured: 257 px of the 288 with coyote)
# but a Crisp jump + air dash, or a dash-jump, can; then 3 px lips to step over. (It was 14 tiles; Momentum crossed that. 17 tiles left only 6 px of margin.)
fill(145, 28, 161, 30, ".")
fill(145, 30, 161, 30, "^")
for x in (166, 170, 171, 176):
    g[27][x] = "_"
# the flat measurement runway (cols 178-237, x 2848-3808) is plain floor: the movement proofs measure here

# J: Bottled Sigh (night 01 block E1). The shrine stands on the floor; a free-standing slab 10 tiles up (surface 160 px above the
# floor) holds a prize. Day 01: it was 9 tiles (144 px); the Classic jump (98.8 px) + a mantle (hands 40 px + 6 px reach) reached it
# without the double jump (measured: mantle at f32), so it went up one tile. Crisp: 80 + 46 = 126, Classic: 99 + 46 = 145, both < 160;
# with the double jump Crisp rises 144 px and Classic 178 px, and the hands pass the top edge. Nothing is next to the slab to climb.
g[27][246] = "S"
fill(262, 18, 270, 19, "#")
g[17][266] = "Q"

# K: Rampart Sigil. A 6-tile corridor (ceiling rows 20-21, cols 282-304) with a turret at its east end that fires west at you,
# then a cracked wall (cols 303-304, 2 x 6 tiles = 32 x 96 px), then an open room with a dummy to bump.
fill(282, 20, 304, 21, "#")
g[27][297] = "T"
fill(303, 22, 304, 27, "X")
g[27][318] = "D"

# L: Leviathan Line (night 01 block E2), cols 330-450.
# L0 a hanging block (cols 331-335, underside y 288): the plain tile anchor. From the floor hook up-forward and the pull ends with the head under it.
fill(331, 16, 335, 17, "#")
# L1 the ring gap (cols 341-366, 26 tiles = 416 px of spikes): nothing crosses it without the line. Stand on the east end of the stage (hero x 5438),
#    hook ring A (45 degrees up-right, 106 px each way), pull, slingshot or hold, re-hook ring B (45 degrees up-right from A), slingshot to the far floor.
for x in range(341, 367):
    g[28][x] = g[29][x] = "."
    g[30][x] = "^"
g[19][346] = "O"  # ring A  (5544, 312)
g[12][353] = "O"  # ring B  (5656, 200): exactly 112 px up-right of A
# L2 the high ledge (cols 376-383, top 160 px above the floor): a jump + mantle reaches 126 px, a double jump 190 (so use the line alone to test it).
#    Stand under ring D (col 372, 170 px above the chest), hook straight up, slingshot off the pull with right held.
fill(376, 18, 383, 19, "#")
g[15][372] = "O"  # ring D (5960, 248)
# L3 the combo (cols 392-446): dash-jump off the stage, hook ring C in mid-air, slingshot, double jump onto the far high ledge
#    (top 272 px above the floor: the slingshot alone peaks about 70 px short of it).
COMBO_GAP = (404, 428)
for x in range(COMBO_GAP[0], COMBO_GAP[1] + 1):
    g[28][x] = g[29][x] = "."
    g[30][x] = "^"
g[14][417] = "O"  # ring C (6680, 232), 400 px from the stage edge: only a hook gets there
fill(433, 11, 445, 12, "#")  # the far ledge, x 6928-7135, top y 176: the slingshot alone lands about 54 px short of it, the double jump 38 px past its edge

out = Path(__file__).resolve().parent.parent / "rooms/test/movement_lab_map.txt"
out.write_text("\n".join("".join(r) for r in g) + "\n", encoding="utf-8", newline="\n")
print(f"wrote {out} ({W}x{H} tiles)")
