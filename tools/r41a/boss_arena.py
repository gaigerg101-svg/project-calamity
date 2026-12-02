"""Run 41 lane A: Rimefang's Shaft as the inside of the dead god's mountain, not a castle dungeon (the walk's frames: stone-block arches with iron bars, brick towers with orange cracks, a cobble floor: the
cobble / masonry GG sent back for S6 in Run 38; S6 has been strata and slabs since Run 39/40, the arena was left). Repaints two layers of art/arenas/snow/boss/ (960 x 900) from their own pictures:
  arena_back  the whole wall is S6's strata (tools/r38w/mountain_r39.wall: strata 9-35 px, slabs, ice seeps), a darker recess in the shaft with a pale shaft of light, the Ichor's amber cracks kept
              (their own pixels), and THE RIB again: mountain_r39.bone() (the same asymmetric bone as the Rib Gate and S6), not the segmented tube;
  arena_play  the two cliff masses and the floor (the connected solid masses over 3000 px) take the S6 strata pass (tools/r40b/s6_rock.py's method: world-aligned strata, slabs, lit tops, dark lips,
              darkening with depth in Bayer steps); their 3 px lip, the ice, the braziers, the amber cracks and every ledge are untouched.
  python tools/r41a/boss_arena.py        (from the committed pictures: git checkout art/arenas/snow/boss/arena_back.png arena_play.png first)
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r37a"))
sys.path.insert(0, str(ROOT / "tools" / "r38w"))
sys.path.insert(0, str(ROOT / "tools" / "r40b"))
import mountain_r39 as M  # noqa: E402
import s6_rock as S  # noqa: E402
from snowkit import Pal, _names, palette  # noqa: E402

D = ROOT / "art" / "arenas" / "snow" / "boss"
W, H = 960, 900


def orange(a: np.ndarray) -> np.ndarray:
    r, g, b = a[..., 0].astype(int), a[..., 1].astype(int), a[..., 2].astype(int)
    return (r > g + 40) & (r > b + 60) & (a[..., 3] > 0)


def back() -> None:
    old = np.array(Image.open(D / "arena_back.png").convert("RGBA"))
    new = M.wall(W, H)
    new[..., :3] = (new[..., :3].astype(np.float32) * 0.82).astype(np.uint8)  # the farthest layer: one step down
    pal = Pal(_names("belltower", 1, 8) + _names("gate", 3, 9) + _names("hollow", 4, 8))
    new[..., :3] = pal.snap(new[..., :3].astype(np.float32))
    # the shaft: a darker recess with a pale shaft of light (a Bayer-feathered column)
    ys, xs = np.mgrid[0:H, 0:W]
    bay = S.BAY[ys % 4, xs % 4]
    inx = (xs >= 335) & (xs < 625) & (ys >= 40) & (ys < 560)
    edge = np.minimum(np.minimum(xs - 335, 625 - xs), np.minimum(ys - 40, 560 - ys)).astype(np.float32)
    dark = inx & (np.clip(edge / 22.0, 0.0, 1.0) > bay)
    new[dark, :3] = (new[dark, :3].astype(np.float32) * 0.55).astype(np.uint8)
    new[dark, :3] = pal.snap(new[dark, :3].astype(np.float32))
    cx = 530 + (6 * np.sin(ys / 70.0)).astype(int)
    prof = np.clip(1.0 - np.abs(xs - cx) / 22.0, 0.0, 1.0) ** 1.6 * 0.5 * np.clip((ys - 50) / 120.0, 0.0, 1.0) * np.clip((545 - ys) / 160.0, 0.0, 1.0)
    shaft = inx & (prof > bay)  # a soft shaft of light: a Bayer-feathered column 44 px wide at 50 percent at most, fading in from the top and out at the foot
    light = palette(["belltower_06", "belltower_07"]).astype(np.uint8)
    new[shaft, :3] = light[(xs[shaft] + ys[shaft] // 3) % 2]
    # the Ichor's amber cracks keep their own pixels
    om = orange(old)
    new[om, :3] = old[om, :3]
    # the rib
    rib = M.bone(W, H, seed=77, wmul=1.25, ctrl=((338.0, 470.0), (318.0, 250.0), (470.0, 190.0), (548.0, 330.0)), brk=0.9)
    rm = rib[..., 3] > 0
    new[rm, :3] = rib[rm, :3]
    new[..., 3] = 255
    # keep the picture's own alpha (the layer is inside the arena's frame): where the old picture was empty, it stays empty
    new[old[..., 3] == 0, 3] = 0
    new[new[..., 3] == 0, :3] = 0
    Image.fromarray(new).save(D / "arena_back.png", optimize=True)
    print("arena_back: wall + shaft + rib,", int(om.sum()), "amber px kept")


def play() -> None:
    a = np.array(Image.open(D / "arena_play.png").convert("RGBA"))
    solid = a[..., 3] > 0
    lab, n = ndi.label(solid)
    sizes = ndi.sum(solid, lab, index=np.arange(1, n + 1))
    big = np.isin(lab, [i + 1 for i, s in enumerate(sizes) if s > 3000])
    dist = ndi.distance_transform_edt(np.pad(big, 1, constant_values=False))[1:-1, 1:-1]
    ramp = np.array(palette(_names("belltower", 1, 8)), dtype=np.uint8)
    t = S.tones(W, H, 0).astype(np.float32)
    yy, xx = np.mgrid[0:H, 0:W]
    q = np.clip((dist - 8.0) / 34.0, 0.0, 3.0)
    lo = np.floor(q)
    steps = lo + ((q - lo) > S.BAY[yy % 4, xx % 4])
    ti = np.clip(t - steps, 0, 7).astype(np.int32)
    rock = ramp[ti]
    om = orange(a)
    body = big & (dist > 3.0) & ~om
    a[..., :3][body] = rock[body]
    Image.fromarray(a).save(D / "arena_play.png", optimize=True)
    print("arena_play: %d px strata over %d masses (%d components)" % (int(body.sum()), int((np.array(sizes) > 3000).sum()), n))


if __name__ == "__main__":
    back()
    play()
