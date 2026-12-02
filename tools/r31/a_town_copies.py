# Run 31 lane A (the B1 critic: "the street is two pairs of the same houses"; GG note 5's critical eye). The right pair's slate-roofed
# house (x 452-580) was the left brown-roofed house mirrored: same facade, same lit ground window, same flower boxes. Made a different
# home, by hand on Run 30's pictures (town + its nightfall twin, the evening): its upper plaster a cool grey-blue lime-wash instead of the
# pink, its ground window dark (the family's asleep downstairs) and an upper window lit instead (the floor light under the old window
# goes with it: the space's WindowShafts list loses that entry), its flower boxes emptied to bare wood. The banded skies get an
# ordered 2x2 dither across each band edge (whole pixels; the bands stay, the ruler lines go).
# Usage: python tools/r31/a_town_copies.py   (reads Run 30's pictures from git, after which tools/r31/a_street_ends.py re-applies
# the street end's light: run that next)
import io
import os
import subprocess
import numpy as np
from PIL import Image

W = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
BASE = '2f8615d10~1'
Y = np.array([0.3, 0.55, 0.15])


def git_img(rel):  # the file on disk (tools/r31/a_town_all.py restores Run 30's first, then runs the steps in order)
    return np.asarray(Image.open(os.path.join(W, rel)).convert('RGBA')).copy()


def house(space):
    rel = 'art/arenas/%s/' % space
    play, emit = git_img(rel + 'play.png'), git_img(rel + 'play_emit.png')
    # (4, first: before the plaster turns blue-grey) the flower boxes' flowers -> bare soil (the blue-green leaves above the boxes, y 186-196)
    fb = play[184:198, 470:560]
    cf = fb[..., :3].astype(float)
    leaf = (fb[..., 3] > 0) & (cf[..., 2] > cf[..., 0] + 8) & (cf[..., 1] > cf[..., 0])
    fb[leaf, :3] = (54, 38, 40)
    # (1) the upper storey's pink plaster -> an old ochre lime-wash (same values, another hue)
    box = play[150:216, 452:578]
    c = box[..., :3].astype(float)
    L = c @ Y
    cand = (box[..., 3] > 0) & (c[..., 0] > c[..., 1] + 18)
    pink = cand & (L > np.percentile(L[cand], 45))  # the plaster: the lighter half of the reddish pixels (the timbers are the darker)
    box[pink, :3] = np.clip(L[pink][:, None] * np.array([0.9, 0.96, 1.16]), 0, 255).astype(np.uint8)
    # (2) the ground window dark, its emissive gone
    wb = play[229:266, 476:502]
    Lw = wb[..., :3].astype(float) @ Y
    lit = (wb[..., 3] > 0) & (wb[..., 0] > 150)
    wb[lit, :3] = np.where((Lw[lit] > 190)[:, None], np.array([70, 58, 86]), np.array([46, 36, 62])).astype(np.uint8)
    emit[229:266, 476:502] = 0
    # its painted light patch on the cobbles under it goes too (no light without a lit window)
    for yy in range(295, 300):
        for xx in range(452, 512):
            if play[yy, xx, 0] > 70:
                play[yy, xx, :3] = play[301 + (yy - 295) % 3, xx, :3]
    # (3) the upper right window lit (its darkest pane pixels), emissive
    ub = play[164:188, 529:546]
    Lu = ub[..., :3].astype(float) @ Y
    pane = (ub[..., 3] > 0) & (Lu <= np.percentile(Lu[ub[..., 3] > 0], 35))
    for (yy, xx) in zip(*np.where(pane)):
        col = (222, 140, 76) if yy > 11 else (200, 122, 70)
        ub[yy, xx, :3] = col
        emit[164 + yy, 529 + xx] = (*col, 255)
    Image.fromarray(play, 'RGBA').save(os.path.join(W, rel + 'play.png'))
    Image.fromarray(emit, 'RGBA').save(os.path.join(W, rel + 'play_emit.png'))
    print(space, 'plaster', int(pink.sum()), 'window', int(lit.sum()), 'upper', int(pane.sum()), 'leaves', int(leaf.sum()))


def sky(space):
    rel = 'art/arenas/%s/sky.png' % space
    s = git_img(rel)
    src = s.copy()
    h, w = s.shape[:2]
    for y in range(1, h - 2):
        a, b = src[y, :, :3].astype(int), src[y + 1, :, :3].astype(int)
        edge = (np.abs(a - b).sum(1) > 6) & (src[y, :, 3] > 0) & (src[y + 1, :, 3] > 0)
        xs = np.where(edge)[0]
        for x in xs:  # a 2-row ordered dither across the edge: above takes the lower colour on even pixels, below the upper on odd
            if (x + y) % 2 == 0:
                s[y, x, :3] = src[y + 1, x, :3]
            if (x + y) % 2 == 1 and y + 2 < h:
                s[y + 1, x, :3] = src[y, x, :3]
            if x % 4 == 0 and y - 1 >= 0:
                s[y - 1, x, :3] = src[y + 1, x, :3]
            if x % 4 == 2 and y + 2 < h:
                s[y + 2, x, :3] = src[y, x, :3]
    Image.fromarray(s, 'RGBA').save(os.path.join(W, rel))
    print(space, 'sky dithered')


def curb(space):
    """The B1 critic: the bottom ~25 px under the street was one flat near-black band. Now a kerb: a row of dressed kerbstones (lit tops,
    dark joints every 9-14 px, the row at y 333-337), then the gutter's cobbles going down into shadow (the street's own cobble rows
    carried down, darker with depth), never flat."""
    rel = 'art/arenas/%s/play.png' % space
    play = git_img(rel)
    src = play.copy()
    h, w = play.shape[:2]
    rng = np.random.default_rng(5)
    joints = []
    x = 0
    while x < w:
        joints.append(x)
        x += int(rng.integers(9, 15))
    jset = set(joints)
    base = src[322:332].copy()  # ten rows of the street's cobbles just above
    for y in range(333, h):
        for x in range(w):
            if src[y, x, 3] == 0:
                continue
            if y <= 337:  # the kerbstones
                c = src[324 + (y - 333), x, :3].astype(float) * 0.6 + np.array([40, 34, 52])
                if y == 333:
                    c = c + 14
                if x in jset or y == 337:
                    c = np.array([22, 18, 32])
            else:
                d = y - 338
                c = base[(d + x // 7) % 10, x, :3].astype(float) * max(0.35, 0.8 - d * 0.02)
            play[y, x, :3] = np.clip(c, 0, 255).astype(np.uint8)
    Image.fromarray(play, 'RGBA').save(os.path.join(W, rel))
    print(space, 'kerb')


for sp in ('town', 'evening'):
    house(sp)
    sky(sp)
    curb(sp)
