"""Run 30 F item 1 (GG note 16): the Forest's sticker props out of the play art.

The props (gen:forest_props_*) were pasted into the play strip by tools/r28/w_forest.py; Run 29 only recoloured them, and GG still saw them
float (05_forest_props_float.png). The generator is deterministic, so it is replayed twice: once as shipped (PROPS) and once with PROPS = []
(KEEP only). Every pixel that differs between the two is a pixel the removed props touched (their footprint, their contact shadow, the
fungus/sap washes); exactly those pixels of the shipped Run 29 strips (s<N>_play_r29.png) take the prop-less value. The logs, the vein trees,
the Crows' snags, the climb and its root ledges stay as they are.
  python tools/r30/f_forest_clean.py [--verify]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r28"))
import w_forest as F  # noqa: E402
sys.path.insert(0, str(ROOT / "tools" / "r30"))
import f_grade as G  # noqa: E402

A = ROOT / "art" / "arenas" / "forest"
KEEP: set[str] = set()  ## props that stay (none: every sticker prop goes; less is more)


DROP_LOGS = {"forest_ground_2", "forest_ground_1"}  ## the logs at 2960 and 3500 lay across the walk line (the invisible check); 1180's arch stays
_gen = F.gen


def strip(props: list, logs: bool = True) -> np.ndarray:
    F.PROPS = props
    F.gen = _gen if logs else (lambda n: np.zeros((1, 1, 4), dtype=np.float32) if n in DROP_LOGS else _gen(n))
    pl, _pe, _items = F.play()
    for s_ in F.shafts([]):
        F.leaf_gap(pl, s_)
    return np.clip(np.round(pl), 0, 255).astype(np.uint8)


LIP = np.array((70.0, 104.0, 96.0))  ## a lit moss rim (the shafts' pale teal, one step down): the walk line drawn (GG note 15)
LIP_K = (0.5, 0.26)  ## the top row, the row under it


def tops() -> list[tuple[int, int, int]]:
    """Every surface he stands on, world (x0, x1, y): the floor, the climb's ledges, the fallen giant's top."""
    out = [(0, F.RW, F.FLOOR)]
    out += [(x, x + w, y) for (x, y, w) in F.LEDGES]
    out.append((F.CLIMB["wall_x"], F.CLIMB["wall_x"] + F.CLIMB["wall_w"], F.CLIMB["top"]))
    return out


def lip(img: np.ndarray, x0: int, x1: int) -> None:
    """The walk line lit: the top 2 rows of each surface's drawn pixels lean to LIP (only where the picture is drawn)."""
    for a, b, y in tops():
        a, b = max(a, x0), min(b, x1)
        if a >= b:
            continue
        for k, kk in enumerate(LIP_K):
            r = y - F.Y0 + k
            seg = img[r, a - x0:b - x0]
            on = seg[:, 3] > 0
            c = seg[:, :3].astype(np.float32)
            c[on] = c[on] * (1.0 - kk) + LIP * kk
            seg[:, :3] = np.clip(np.round(c), 0, 255).astype(np.uint8)


CLIMB = [(90, 266, 82), (120, 212, 82), (90, 158, 82), (120, 104, 82), (110, 40, 100), (222, 40, 94)]  ## s3's ledges (local x, top, w)
TRUNK = (120, 170)  ## the climbing trunk's local x span (w_forest CLIMB_TRUNKS)


def _px(img: np.ndarray, x: int, y: int, c: tuple[int, int, int]) -> None:
    if 0 <= x < img.shape[1] and 0 <= y < img.shape[0]:
        img[y, x, :3] = c
        img[y, x, 3] = 255


def brackets(img: np.ndarray) -> None:
    """The B1 critic: "the platform trees are still stacked mossy slabs bolted to a trunk". Each ledge gets 3-5 roots and moss strands
    hanging from its underside (a drawn bracket over the ledge read as a red scratch: rejected)."""
    r = F.rng(3033)
    for x0, y, w in CLIMB[:4]:
        top = y - F.Y0
        for _ in range(int(r.integers(4, 7))):  # hanging roots and moss from the underside
            x = int(r.integers(x0 + 4, x0 + w - 4))
            ln = int(r.integers(6, 22))
            for k in range(ln):
                _px(img, x + int(np.sin((k + x) / 4.0)), top + 21 + k, (25, 51, 64) if k % 7 < 5 else (44, 58, 52))


TREE = ROOT / "art" / "wip" / "r30f" / "climb_tree.png"  ## PixelLab pixflux img2img over our own climb crop (log F2, job 79711bd1)
TREE_AT = (50, 370 + 51)  ## its top-left in s3's picture (dropped 51 px: the lowest shelf 60 px over the floor)
TREE_KEEP_ROWS = 421  ## rows above this (the crossing at y 40 and its fallen branch) are not touched
## the shelves' walkable tops in world px (measured from the drawing's moss: tools/r30/f_forest_clean.py; s3.tscn r30_platforms)
TREE_SHELVES = [(2092, 89, 88), (2036, 116, 37), (2080, 154, 55), (2009, 207, 56), (2081, 263, 57)]  ## (median moss top per column, 4 px inside each end)


def climb_tree(img: np.ndarray) -> None:
    """Note 16 ("the tree with the platforms looks unfinished") and the B1 critic ("stacked slabs bolted to a trunk"): Run 29's trunk and
    its five slabs are cut out (x 50-282 of screen 3, below the crossing) and one drawn tree is put in their place, its shelves carried on
    its own branches. Background keyed from the drawing's edges (its flat colour), graded like the Forest, clipped at the walk line."""
    t = np.array(Image.open(TREE).convert("RGBA")).astype(np.int32)
    bgc = t[2, 2, :3]
    near = np.abs(t[..., :3] - bgc).max(axis=-1) <= 6
    from scipy.ndimage import label
    lb, _ = label(near)
    edge = set(np.unique(np.concatenate([lb[0], lb[-1], lb[:, 0], lb[:, -1]]))) - {0}
    t[np.isin(lb, list(edge)), 3] = 0
    lum = 0.299 * t[..., 0] + 0.587 * t[..., 1] + 0.114 * t[..., 2]
    pale = (lum > 110) & (t[..., 3] > 0)  # the pale mushrooms: brighter than he is; brought down to the bark's lit step
    t[pale, :3] = (t[pale, :3] * 0.55).astype(np.int32)
    t = t.astype(np.uint8)
    t[..., :3] = G.grade(t[..., :3], G.row_weight(t.shape[0], TREE_AT[1] - 360))
    x0, y0 = TREE_AT
    floor_row = F.FR + 2
    img[TREE_KEEP_ROWS:floor_row - 4, x0:x0 + t.shape[1], 3] = 0  # the old trunk and slabs (the ground band's grass line below stays)
    h = min(t.shape[0], floor_row - y0)
    sub = img[y0:y0 + h, x0:x0 + t.shape[1]]
    m = t[:h, :, 3] > 0
    sub[m] = t[:h][m]
    # its top was a flat cut below the crossing: the trunk carried up into the crossing (each column's colour 14 rows under the cut,
    # a touch darker every row: tools/r28/w_forest.py extend_up), only where nothing is drawn yet (the crossing stays in front)
    src_row = y0 + 14
    cols = [x for x in range(x0, x0 + t.shape[1]) if img[src_row, x, 3] > 0 and t[14, x - x0, 3] > 0]
    for x in cols:
        c = img[src_row, x, :3].astype(np.float32)
        for y in range(y0 + 13, 390, -1):
            c = c * 0.993
            if img[y, x, 3] == 0 or y >= y0:
                img[y, x, :3] = np.round(c).astype(np.uint8)
                img[y, x, 3] = 255


def main() -> None:
    full = list(F.PROPS)
    with_p = strip(full)
    if "--verify" in sys.argv:
        for i in range(7):
            x0, x1 = F.CHUNK_X[i], F.CHUNK_X[i + 1]
            ship = np.array(Image.open(A / f"s{i}_play.png").convert("RGBA"))
            d = np.abs(ship.astype(int) - with_p[:, x0:x1].astype(int)).max(axis=-1)
            print(f"s{i}: {int((d > 0).sum())} px differ from the shipped strip (max {int(d.max())})")
        return
    no_p = strip([p for p in full if p[2] in KEEP], logs=False)
    F.gen = _gen
    mask = np.abs(with_p.astype(int) - no_p.astype(int)).max(axis=-1) > 0
    tot = 0
    for i in range(7):
        x0, x1 = F.CHUNK_X[i], F.CHUNK_X[i + 1]
        src = A / f"s{i}_play_r29.png"
        img = np.array(Image.open(src).convert("RGBA"))
        m = mask[:, x0:x1]
        img[m] = no_p[:, x0:x1][m]
        img[..., :3] = G.grade(img[..., :3], G.row_weight(img.shape[0]))  # the blacks lifted (tools/r30/f_grade.py), from the R29 strip every time: never graded twice
        if i == 3:
            climb_tree(img)  # before the lip: the walk line is lit across the tree's foot too
        lip(img, x0, x1)
        tot += int(m.sum())
        Image.fromarray(img, "RGBA").save(A / f"s{i}_play_r30.png")
    pj = A / "props.json"
    d = json.loads(pj.read_text(encoding="utf-8"))
    gone = {p[2] for p in full if p[2] not in KEEP} | {"log_2960", "log_3500"}
    d["removed_r30"] = sorted(set(d.get("removed_r30", [])) | gone)  ## the play art without them (F2 WORLD > R30 FOREST CLEAN)
    d["items"] = [it for it in d.get("items", []) if it.get("id") not in gone]
    pj.write_text(json.dumps(d, indent=1), encoding="utf-8")
    print(f"F CLEAN: {len(gone)} props out (2 of them logs), {tot} px restored -> s<N>_play_r30.png")


if __name__ == "__main__":
    main()
