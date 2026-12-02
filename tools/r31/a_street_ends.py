# Run 31 lane A (GG note 5: "the lighting needs to be better in some areas"; the lead: the town's dark street ends). The street's right end
# had no lit source: its lamp post's lantern was painted unlit and the houses behind it were dark. Here: the lantern lit (its glass warm,
# emissive: the source), its post's right face and the cobbles under it warmed (a lit face, a stepped patch like Run 30's window patches;
# no halo, no oval), and two of the far houses' ground-floor windows lit (mid layer + its emissive). Town and its nightfall twin (evening).
# Usage: python tools/r31/a_street_ends.py
import os
import numpy as np
from PIL import Image

W = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
LANTERN = (899, 275, 911, 289)  # play px box round the lantern's glass
POOL = (905, 313, 20)           # the patch under it: centre x, top y, half width
MID_WINDOWS = [(527, 267), (705, 267), (927, 271)]


def load(p):  # the file on disk (tools/r31/a_town_all.py restores Run 30's first, then runs the steps in order)
    return np.asarray(Image.open(p).convert('RGBA')).copy()


def warm(c, k):
    return np.clip(c.astype(float) * (1 - k) + np.array([236, 150, 84]) * k, 0, 255).astype(np.uint8)


def run(space: str, gain: float) -> None:
    d = os.path.join(W, 'art', 'arenas', space)
    play, pe = load(os.path.join(d, 'play.png')), load(os.path.join(d, 'play_emit.png'))
    x0, y0, x1, y1 = LANTERN
    box = play[y0:y1, x0:x1]
    L = box[..., :3].astype(float) @ np.array([0.3, 0.55, 0.15])
    glass = (box[..., 3] > 0) & (L > np.percentile(L[box[..., 3] > 0], 55))
    n = 0
    for y, x in zip(*np.where(glass)):
        c = (250, 200, 120) if L[y, x] > np.percentile(L[glass], 70) else (226, 140, 76)
        play[y0 + y, x0 + x, :3] = c
        pe[y0 + y, x0 + x] = (*c, 255)
        n += 1
    # the post's right face (x ~ 891-893) warmed for 30 px under the arm
    for y in range(270, 318):
        for x in range(889, 896):
            if play[y, x, 3] > 0 and play[y, x + 1, 3] == 0 or (play[y, x, 3] > 0 and x == 893):
                play[y, x, :3] = warm(play[y, x, :3], 0.35 * gain)
    # the patch on the cobbles: stepped, strongest under the lantern
    cx, ty, hw = POOL
    for y in range(ty - 2, ty + 9):
        w = hw + 6 - (ty + 8 - y) * 2  # wider toward the viewer
        for x in range(cx - w, cx + w):
            if play[y, x, 3] > 0:
                k = 0.22 * gain * (1 - abs(x - cx) / max(1, w)) ** 0.5
                k = round(k * 4) / 4  # stepped (whole bands, no smooth falloff)
                Lp = float(play[y, x, :3].astype(float) @ np.array([0.3, 0.55, 0.15]))
                if Lp > 46:  # only the stones' lit tops catch it; the mortar between stays dark (light on cobbles, not a patch)
                    play[y, x, :3] = warm(play[y, x, :3], k)
    Image.fromarray(play).save(os.path.join(d, 'play.png'))
    Image.fromarray(pe).save(os.path.join(d, 'play_emit.png'))
    mid, me = load(os.path.join(d, 'mid.png')), load(os.path.join(d, 'mid_emit.png'))
    for (wx, wy) in MID_WINDOWS:
        b = mid[wy - 7:wy + 7, wx - 7:wx + 7]
        Lb = b[..., :3].astype(float) @ np.array([0.3, 0.55, 0.15])
        op = b[..., 3] > 0
        pane = op & (Lb > np.percentile(Lb[op], 70))
        for y, x in zip(*np.where(pane)):
            c = (214, 132, 74) if (x + y) % 2 else (196, 118, 66)  # two tones in a checker: the glass, not a flat block
            mid[wy - 7 + y, wx - 7 + x, :3] = c
            me[wy - 7 + y, wx - 7 + x] = (*c, 255)
    Image.fromarray(mid).save(os.path.join(d, 'mid.png'))
    Image.fromarray(me).save(os.path.join(d, 'mid_emit.png'))
    print(space, 'lantern px', n)


run("town", 1.0)
run('evening', 1.0)
