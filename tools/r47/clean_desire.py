"""Run 47 lane A: Desire's cleanup chain (the Run 46 chain of tools/r46a/clean.py + make_clip.py, ported and generalised).

What it is: PixelLab pixminimax takes (both ends pinned to r15 atlas drawings) -> segment folders in the format of tools/r47f/extend_atlas.py:
    assets/bosses/desire_r47/src/<hall|cloister|fall|true>/<seg_id>/{frames.png, glow.png, seg.json}   and   <clip>.clip.json

Facts this was written from (the r15 atlas, assets/bosses/desire_r15/desire.json): cells 160x128, anchor [79,122], every drawing faces +x; the
outline is the ramp's darkest colour (11,9,18); the GLOW layer is only the HALO ARC (about 11 px of ivory f4eee0 + bone b8a58a inside a 14x6
box round the `halo` socket, always a subset of the body's own pixels); sockets are feet, hand_r, palm, wrist_r, hand_l, head (= halo + 7),
halo, chest, pelvis. The game reads chest, halo, hand_r, palm.

The chain, per frame (deterministic, the same for every clip):
  1. place the model's frame in the 160x128 cell (--src-offset when the take was made on a padded canvas); alpha 0/255 (>= 128 kept);
  2. snap every colour to the RAMP: the colours of the pinned drawings (+ the drawings of --ramp-clip, + --ramp-idx), never gold (#ffc934,
     #fff08a, #e08a14 ...) and never the danger crimsons, minus colours under --ramp-min px (Run 46 LEARNED 4);
  3. HALO: the model's own halo (an isolated arc-coloured component near the tracked halo socket) is erased; the pinned drawing's arc (the r15
     glow pixels in the halo box) is stamped at the tracked position (3-tap smoothed), so the arc is the same small broken arc on every
     drawing and the glow mask is exact. It passes behind the hair (stamped only on clear pixels);
  4. isolated specks dropped, pinholes filled; detached debris < --debris px dropped (the model paints sparks, arcs, orbs for itself);
  5. a 1 px outline in the darkest ramp colour on every silhouette edge pixel (never on the arc);
  6. sockets: from the silhouette with r15's own formulas, corrected by the pinned ends' real sockets (the delta, lerped by time), the halo
     from the tracked arc; each snapped onto an opaque pixel (the builder demands it);
  7. near-identical neighbours (< --merge of the pixels differ) merged; --ticks spread over the sequence (each entry >= 1 tick).

  python tools/r47/clean_desire.py ramp <idx,idx|clip,...>                        print the ramp the chain would use
  python tools/r47/clean_desire.py fetch <job_id> <frames> <take>                 download a job's images (no key needed) to assets/wip/r47a/takes/<take>/f<i>.png
  python tools/r47/clean_desire.py seg <take|dir> --id <seg_id> --clip <clip> --form tall --pin-first N --pin-last N [options] [--out <dir>]
        options: --loop (the last pin = the first drawing: not played again) --first=1 --drop-last=1 (model frame 0 is the input; the last frame ~ the pinned end: both dropped by default)
                 --ticks=T | --holds=a,b,c,..  (per sequence entry; --end-holds=a,b for the two refs)  --hold-range=a,b  --kind=motion|idle
                 --ramp-clip=<clip> --ramp-idx=1,2 --ramp-min=6 --debris=16 --merge=0.0 --src-offset=x,y --ground-row=N --planted=0,2
                 --no-halo  --no-stamp  --seed=N --job=ID --take-name=N
  python tools/r47/clean_desire.py clip <clip> --form tall --segments a,b,c [--ticks N] [--loop 0|1] [--kind motion|idle] [--out <dir>]
  python tools/r47/clean_desire.py sheet <seg folder> [--scale=3]                 contact sheet: refs from r15 + new drawings, hold ticks, glow marked
  python tools/r47/clean_desire.py strip <seg folder> [--scale=3]                 the played sequence as a strip + a boil number
"""
from __future__ import annotations

import json
import os
import sys
import urllib.request
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
R15 = ROOT / "assets/bosses/desire_r15"
CELL = (160, 128)
ANCHOR = (79, 122)
DEFAULT_OUT = ROOT / "assets/bosses/desire_r47/src"
TAKES = ROOT / "assets/wip/r47a/takes"

OUTLINE = (11, 9, 18)
ARC_COLS = {(244, 238, 224), (248, 242, 224), (184, 165, 138), (217, 203, 176), (176, 141, 87)}
GLOW_COLS = {(244, 238, 224), (184, 165, 138)}  # r15's desire_glow.png has exactly these two
# the parry's gold and its relatives (tools/r16b/desire_r16.py NO_GOLD), and the danger crimsons: never in the body
RESERVED = {(255, 201, 52), (255, 240, 138), (224, 138, 20), (242, 169, 59), (232, 130, 58), (138, 68, 16), (255, 200, 144),
            (224, 49, 74), (154, 29, 60), (255, 122, 102)}
HALO_BOX = (14, 8)  # |dx| <= 14, |dy| <= 8 round the halo socket: r15's own glow rule
SOCKET_KEYS = ("feet", "hand_r", "palm", "wrist_r", "hand_l", "head", "halo", "chest", "pelvis")
# Run 47 Block B: the TRUE form's atlas (assets/bosses/desire_true: cell 176x168, anchor [73,156], sockets + "cradle"): the same tool, `R47_ATLAS=true` in the
# environment BEFORE import (build_true.py sets it); every default above becomes the true atlas's, nothing else in the method changes
TRUE_MODE = os.environ.get("R47_ATLAS", "") == "true"
if TRUE_MODE:
    R15 = ROOT / "assets/bosses/desire_true"
    CELL = (176, 168)
    ANCHOR = (73, 156)
    SOCKET_KEYS = SOCKET_KEYS + ("cradle",)


# ---------------------------------------------------------------- the r15 atlas
class Atlas:
    def __init__(self) -> None:
        self.meta = json.loads((R15 / "desire.json").read_text(encoding="utf-8-sig"))
        self.body = np.array(Image.open(R15 / "desire.png").convert("RGBA"))
        self.glow = np.array(Image.open(R15 / "desire_glow.png").convert("RGBA"))

    def _box(self, idx: int) -> tuple[int, int]:
        f = self.meta["frames"][idx]["frame"]
        return f["y"], f["x"]

    def cell(self, idx: int) -> np.ndarray:
        y, x = self._box(idx)
        return self.body[y:y + CELL[1], x:x + CELL[0]].copy()

    def glow_cell(self, idx: int) -> np.ndarray:
        y, x = self._box(idx)
        return self.glow[y:y + CELL[1], x:x + CELL[0]].copy()

    def sockets(self, idx: int) -> dict[str, list[int]]:
        """The drawing's sockets from desire.json; a drawing with no entry (the Cloister's r20b rear/strike frames 861-905) gets them read off its
        silhouette with r15's own formulas (the halo from the arc detector, else r15's fallback above the head)."""
        name = self.meta["frame_names"][idx]
        sk = self.meta["sockets"].get(name)
        if sk is not None:
            return sk
        c = self.cell(idx)
        ys, xs = np.where(c[..., 3] > 0)
        if not len(xs):
            return {k: [ANCHOR[0], ANCHOR[1]] for k in SOCKET_KEYS}
        mask = find_arc(c, (float(xs.mean()), float(ys.min() + 4)), 70.0)
        if mask is not None:
            ay, ax = np.where(mask)
            halo = (int(round(ax.mean())), int(round(ay.mean())))
        else:
            halo = (int(round(xs.mean())) - 10, int(ys.min()) + 3)
        sk = silhouette_sockets(c, halo)
        self.meta["sockets"][name] = sk  # remembered for this run only (the file is never written)
        return sk

    def clip_drawings(self, clip: str) -> list[int]:
        t = self.meta["animations"][clip]["tick_to_frame"]
        return sorted(set(int(v) for v in t))

    def clip_ticks(self, clip: str) -> int:
        return len(self.meta["animations"][clip]["tick_to_frame"])


_ATLAS: Atlas | None = None


def atlas() -> Atlas:
    global _ATLAS
    if _ATLAS is None:
        _ATLAS = Atlas()
    return _ATLAS


# ---------------------------------------------------------------- colour
def _nearest(rgb: np.ndarray, pal: np.ndarray) -> np.ndarray:
    r = (rgb[:, None, 0] + pal[None, :, 0]) / 2.0
    d = (2 + r / 256) * (rgb[:, None, 0] - pal[None, :, 0]) ** 2 + 4 * (rgb[:, None, 1] - pal[None, :, 1]) ** 2 + (2 + (255 - r) / 256) * (rgb[:, None, 2] - pal[None, :, 2]) ** 2
    return d.argmin(1)


def ramp_from(cells: list[np.ndarray], min_px: int = 6) -> np.ndarray:
    """The colours of the given drawings (>= min_px pixels each), minus the reserved gold and danger colours."""
    cnt: dict[tuple[int, int, int], int] = {}
    for c in cells:
        m = c[..., 3] > 0
        cols, n = np.unique(c[m][:, :3].astype(np.int32), axis=0, return_counts=True)
        for col, k in zip(cols.tolist(), n.tolist()):
            cnt[tuple(col)] = cnt.get(tuple(col), 0) + k
    cols = sorted(c for c, k in cnt.items() if k >= min_px and c not in RESERVED)
    return np.array(cols, dtype=np.int32)


def outline_colour(pal: np.ndarray) -> tuple[int, int, int]:
    lum = pal[:, 0] * 0.299 + pal[:, 1] * 0.587 + pal[:, 2] * 0.114
    c = pal[int(lum.argmin())]
    return (int(c[0]), int(c[1]), int(c[2]))


# ---------------------------------------------------------------- masks
def _dil8(m: np.ndarray) -> np.ndarray:
    p = np.pad(m, 1)
    h, w = m.shape
    out = np.zeros_like(m)
    for dy in (0, 1, 2):
        for dx in (0, 1, 2):
            out |= p[dy:dy + h, dx:dx + w]
    return out


def _neigh8(m: np.ndarray) -> np.ndarray:
    p = np.pad(m.astype(np.int32), 1)
    h, w = m.shape
    return sum(p[1 + dy:1 + dy + h, 1 + dx:1 + dx + w] for dy in (-1, 0, 1) for dx in (-1, 0, 1) if dy or dx)


def components(m: np.ndarray) -> tuple[np.ndarray, int]:
    """8-connected labels of a bool mask (no scipy: a flood fill)."""
    h, w = m.shape
    lab = np.zeros((h, w), np.int32)
    cur = 0
    for y0, x0 in zip(*np.where(m)):
        if lab[y0, x0]:
            continue
        cur += 1
        stack = [(y0, x0)]
        lab[y0, x0] = cur
        while stack:
            y, x = stack.pop()
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    yy, xx = y + dy, x + dx
                    if 0 <= yy < h and 0 <= xx < w and m[yy, xx] and not lab[yy, xx]:
                        lab[yy, xx] = cur
                        stack.append((yy, xx))
    return lab, cur


def drop_debris(a: np.ndarray, min_px: int) -> tuple[np.ndarray, int]:
    """Keep the biggest component and every other one >= min_px; returns the cleaned array and the pixels dropped."""
    m = a[..., 3] > 0
    lab, n = components(m)
    if n <= 1:
        return a, 0
    sizes = np.bincount(lab.ravel(), minlength=n + 1)
    sizes[0] = 0
    keep = sizes >= min_px
    keep[int(sizes.argmax())] = True
    keep[0] = False
    out = a.copy()
    kill = m & ~keep[lab]
    out[kill] = 0
    return out, int(kill.sum())


def outline_pass(a: np.ndarray, col: tuple[int, int, int], protect: np.ndarray | None = None) -> np.ndarray:
    keep = a[..., 3] > 0
    p = np.pad(keep, 1)
    h, w = keep.shape
    clear4 = ~p[0:h, 1:w + 1] | ~p[2:h + 2, 1:w + 1] | ~p[1:h + 1, 0:w] | ~p[1:h + 1, 2:w + 2]
    edge = keep & clear4
    if protect is not None:
        edge &= ~protect
    out = a.copy()
    out[edge, :3] = col
    return out


def to_ground(a: np.ndarray, ground: int) -> np.ndarray:
    ys = np.where(a[..., 3] > 0)[0]
    if not len(ys):
        return a
    s = ground - int(ys.max())
    b = np.roll(a, s, axis=0)
    if s > 0:
        b[:s] = 0
    elif s < 0:
        b[s:] = 0
    return b


# ---------------------------------------------------------------- the halo arc
def _arc_components(a: np.ndarray) -> tuple[np.ndarray, int, np.ndarray]:
    rgb = a[..., :3].astype(np.int32)
    m = a[..., 3] > 0
    isarc = np.zeros(m.shape, bool)
    for c in ARC_COLS:
        isarc |= np.all(rgb == np.array(c), -1)
    isarc &= m
    lab, n = components(isarc)
    return lab, n, _dil8(m & ~isarc)


def find_arc(a: np.ndarray, pred: tuple[float, float], radius: float = 22.0) -> np.ndarray | None:
    """The halo arc of a drawing: the arc-coloured (ivory / bone) 8-connected component that is small (10-45 px), wide and flat (>= 8 x <= 8),
    mostly clear of other colours (<= 55 % of its pixels touch the head or hair: the skin and hair are far bigger components) and nearest the
    predicted socket. The r15 drawings' own arc is one such component 0.2-1.8 px from its halo socket (23-26 px, 14 x 6)."""
    lab, n, near_other = _arc_components(a)
    best: np.ndarray | None = None
    best_d = 1e9
    for k in range(1, n + 1):
        comp = lab == k
        ys, xs = np.where(comp)
        if len(xs) < 10 or len(xs) > 45:
            continue
        if (xs.max() - xs.min() + 1) < 8 or (ys.max() - ys.min() + 1) > 8:
            continue
        if float((comp & near_other).sum()) / len(xs) > 0.55:
            continue
        d = float(np.hypot(xs.mean() - pred[0], ys.mean() - pred[1]))
        if d <= radius and d < best_d:
            best, best_d = comp, d
    return best


def floating_pixels(a: np.ndarray) -> np.ndarray:
    """Opaque pixels that are not part of the drawing's biggest 8-connected component (the body): crescent halos, sparks, crumbs."""
    m = a[..., 3] > 0
    lab, n = components(m)
    if n <= 1:
        return np.zeros_like(m)
    sizes = np.bincount(lab.ravel(), minlength=n + 1)
    sizes[0] = 0
    return m & ~(lab == int(sizes.argmax()))


def r15_arc(idx: int) -> tuple[list[tuple[int, int, tuple[int, int, int], bool]], list[int]] | None:
    """The pinned drawing's arc as (dx, dy, colour, glows) from its halo socket (the whole arc on the body; `glows` = the pixel is on the glow
    sheet); None when the drawing has no arc (a few poses have none: the hurt, the summon). A pin whose glow has < 6 px (the Fall's cast-open
    key: a bent tan crescent and three sparks) takes its FLOATING pixels in the halo box (everything near the halo the body does not touch)."""
    at = atlas()
    c = at.cell(idx)
    g = at.glow_cell(idx)[..., 3] > 0
    s = at.sockets(idx)["halo"]
    mask = find_arc(c, (float(s[0]), float(s[1])), 6.0) if int(g.sum()) >= 6 else None
    if mask is None:
        # floating components whose centroid is within 34 px (x) / 14 px (y) of the socket: some pins' sockets sit off their crescent
        # (the Fall's cast-open key 119: socket (100,34), crescent at x 70-82), so the box is wide and the stamp is relative to the pixels
        fl = floating_pixels(c)
        lab, n = components(fl)
        mask = np.zeros(g.shape, bool)
        for k in range(1, n + 1):
            ys0, xs0 = np.where(lab == k)
            if len(xs0) >= 4 and abs(float(xs0.mean()) - s[0]) <= 34 and abs(float(ys0.mean()) - s[1]) <= 14:
                mask |= lab == k
        if int(mask.sum()) < 3:
            # the glow sheet holds only every other pixel of the arc (a checker): the arc's other pixels are the body's ivory / bone pixels next to a glow pixel
            mask = g.copy()
            arcish = np.zeros(g.shape, bool)
            for col in ARC_COLS:
                arcish |= np.all(c[..., :3] == np.array(col), -1)
            arcish &= c[..., 3] > 0
            near = np.zeros(g.shape, bool)
            near[1:, :] |= g[:-1, :]
            near[:-1, :] |= g[1:, :]
            near[:, 1:] |= g[:, :-1]
            near[:, :-1] |= g[:, 1:]
            box = np.zeros(g.shape, bool)
            box[max(0, s[1] - 8):s[1] + 9, max(0, s[0] - 14):s[0] + 15] = True
            mask |= arcish & near & box
    ys, xs = np.where(mask)
    pts = [(int(x) - s[0], int(y) - s[1], tuple(int(v) for v in c[y, x, :3]), bool(g[y, x])) for y, x in zip(ys, xs)]
    return (pts, [int(s[0]), int(s[1])]) if len(pts) >= 3 else None


def arc_centre(mask: np.ndarray) -> tuple[float, float]:
    ys, xs = np.where(mask)
    return (float(xs.min() + xs.max()) / 2.0, float(ys.min() + ys.max()) / 2.0)


# ---------------------------------------------------------------- sockets
def silhouette_sockets(a: np.ndarray, halo: tuple[int, int]) -> dict[str, list[int]]:
    """r15's own formulas (tools/r15/desire_build.py sockets()), with the halo given (tracked) instead of read off gold pixels."""
    m = a[..., 3] > 0
    ys, xs = np.where(m)
    if not len(xs):
        return {k: [ANCHOR[0], ANCHOR[1]] for k in SOCKET_KEYS}
    cx, cy = float(xs.mean()), float(ys.mean())
    top = np.where(xs == xs.max())[0]
    fy = int(ys[top].min())
    front = (int(xs.max()), fy)
    head = (halo[0], halo[1] + 7)
    out = {"feet": [ANCHOR[0], ANCHOR[1]], "hand_r": list(front), "palm": list(front), "wrist_r": [front[0] - 6, front[1]], "hand_l": [front[0] - 10, front[1] + 4],
           "head": list(head), "halo": [int(halo[0]), int(halo[1])], "chest": [int(round(cx + 6)), int(round(cy - 4))], "pelvis": [int(round(cx - 14)), int(round(cy))]}
    if TRUE_MODE:
        out["cradle"] = [front[0] - 3, front[1] + 8]  # only a starting guess: build_segment lerps the pins' real cradles
    return out


def snap_on(m: np.ndarray, x: int, y: int) -> tuple[list[int], float]:
    h, w = m.shape
    x, y = int(np.clip(x, 0, w - 1)), int(np.clip(y, 0, h - 1))
    if m[y, x]:
        return [x, y], 0.0
    ys, xs = np.where(m)
    if not len(xs):
        return [x, y], 0.0
    d = (xs - x) ** 2 + (ys - y) ** 2
    i = int(d.argmin())
    return [int(xs[i]), int(ys[i])], float(np.sqrt(d[i]))


# ---------------------------------------------------------------- one frame
def place(im: Image.Image, offset: tuple[int, int]) -> np.ndarray:
    """The model's frame into the 160x128 cell; `offset` = where the cell's (0,0) sits in the model's canvas."""
    a = np.array(im.convert("RGBA"))
    ox, oy = offset
    out = np.zeros((CELL[1], CELL[0], 4), np.uint8)
    h, w = a.shape[:2]
    y0, x0 = max(0, oy), max(0, ox)
    y1, x1 = min(h, oy + CELL[1]), min(w, ox + CELL[0])
    if y1 > y0 and x1 > x0:
        out[y0 - oy:y1 - oy, x0 - ox:x1 - ox] = a[y0:y1, x0:x1]
    return out


def snap_frame(a: np.ndarray, ramp: np.ndarray) -> np.ndarray:
    keep = a[..., 3] >= 128
    out = np.zeros_like(a)
    sel = a[keep][:, :3].astype(np.int32)
    if len(sel):
        out[keep, :3] = ramp[_nearest(sel, ramp)]
    out[keep, 3] = 255
    return out


def specks_and_holes(a: np.ndarray) -> np.ndarray:
    keep = a[..., 3] > 0
    n = _neigh8(keep)
    nk = (keep & (n >= 2)) | (~keep & (n >= 7))
    out = a.copy()
    add = nk & ~keep
    if add.any():
        for y, x in zip(*np.where(add)):
            y0, y1, x0, x1 = max(0, y - 1), y + 2, max(0, x - 1), x + 2
            mm = a[y0:y1, x0:x1, 3] > 0
            cols = a[y0:y1, x0:x1, :3][mm].astype(np.int32)
            vals, cnt = np.unique(cols, axis=0, return_counts=True)
            out[y, x, :3] = vals[int(cnt.argmax())]  # the commonest neighbour colour: a hole never invents a colour
            out[y, x, 3] = 255
    out[~nk] = 0
    return out


class Cleaner:
    def __init__(self, pin_first: int, pin_last: int, ramp: np.ndarray, debris: int = 16, halo: bool = True, stamp: bool = True) -> None:
        at = atlas()
        self.pin_first, self.pin_last = pin_first, pin_last
        self.ramp = ramp
        self.outline = outline_colour(ramp)
        self.debris = debris
        self.sock = [at.sockets(pin_first), at.sockets(pin_last)]
        self.cells = [at.cell(pin_first), at.cell(pin_last)]
        self.arc = [r15_arc(pin_first), r15_arc(pin_last)] if halo else [None, None]
        full = [a for a in self.arc if a is not None and len(a[0]) >= 18]  # a complete arc beats a partial one (the checker's glow pixels alone read as dots)
        self.tpl = full[0] if full else (self.arc[0] or self.arc[1])
        self.use_halo = halo and self.tpl is not None
        self.tpl_centre: tuple[float, float] | None = None
        if self.tpl is not None:
            _xs = [self.tpl[1][0] + p[0] for p in self.tpl[0]]
            _ys = [self.tpl[1][1] + p[1] for p in self.tpl[0]]
            self.tpl_centre = ((min(_xs) + max(_xs)) / 2.0, (min(_ys) + max(_ys)) / 2.0)
        self.stamp = stamp
        self.log: dict[str, int | float] = {"debris_px": 0, "halo_detected": 0, "halo_interp": 0, "snap_max": 0.0}
        # the arc's own centre at each end (the translation reference): the template's, shifted to that end's socket
        self.end_centre: list[tuple[float, float] | None] = []
        for k in (0, 1):
            ar = self.arc[k]
            if ar is None:
                self.end_centre.append(None)
            else:
                pts, s = ar
                xs = [s[0] + p[0] for p in pts]
                ys = [s[1] + p[1] for p in pts]  # the arc's bbox centre, as arc_centre() reads it off a mask
                self.end_centre.append(((min(xs) + max(xs)) / 2.0, (min(ys) + max(ys)) / 2.0))

    def _pred_halo(self, t: float) -> tuple[float, float]:
        s0, s1 = self.sock[0]["halo"], self.sock[1]["halo"]
        return (s0[0] + (s1[0] - s0[0]) * t, s0[1] + (s1[1] - s0[1]) * t)

    def prepare(self, a: np.ndarray, t: float) -> tuple[np.ndarray, tuple[float, float] | None, bool]:
        """Steps 2-5 up to the outline, the model's halo erased. Returns (body without the arc, the arc centre found or the interpolated one, detected)."""
        a = snap_frame(a, self.ramp)
        pred = self._pred_halo(t)
        centre: tuple[float, float] | None = None
        detected = False
        if self.use_halo:
            mask = find_arc(a, pred)
            if mask is not None:
                centre = arc_centre(mask)
                a[mask] = 0
                detected = True
        a = specks_and_holes(a)
        a, dropped = drop_debris(a, self.debris)
        self.log["debris_px"] = int(self.log["debris_px"]) + dropped
        return a, centre, detected

    def finish(self, a: np.ndarray, shift: tuple[int, int] | None) -> tuple[np.ndarray, np.ndarray, tuple[int, int] | None]:
        """Outline, then stamp the arc (translated by `shift` from the template's own socket); returns (body, glow mask)."""
        if self.use_halo and self.stamp and shift is not None:
            # the model's own halo leftovers (a dark outline ring without its fill, crumbs): whatever floats free of the body near the stamp
            pts0, s0 = self.tpl  # type: ignore[misc]
            cx, cy = s0[0] + shift[0], s0[1] + shift[1]
            fl = floating_pixels(a)
            win = np.zeros(fl.shape, bool)
            win[max(0, cy - 14):cy + 15, max(0, cx - 20):cx + 21] = True
            a = a.copy()
            a[fl & win] = 0
        a = outline_pass(a, self.outline)
        glow = np.zeros(a.shape[:2], bool)
        used = shift
        if self.use_halo and self.stamp and shift is not None:
            pts, s = self.tpl  # type: ignore[misc]

            def clear_frac(sh: tuple[int, int]) -> float:
                n = 0
                for dx, dy, _c, _g in pts:
                    x, y = s[0] + dx + sh[0], s[1] + dy + sh[1]
                    if 0 <= x < CELL[0] and 0 <= y < CELL[1] and a[y, x, 3] == 0:
                        n += 1
                return n / len(pts)

            # the arc floats ABOVE the head: where the hair has swept over it (a stamp mostly on opaque pixels would be mostly hidden), lift it
            # (up to 8 px) to the nearest place where >= 75 % of it is on clear pixels
            if clear_frac(shift) < 0.75:
                best, bf = shift, clear_frac(shift)
                for up in range(1, 9):
                    for dx2 in (0, -1, 1, -2, 2):
                        cand = (shift[0] + dx2, shift[1] - up)
                        f = clear_frac(cand)
                        if f > bf + 1e-9:
                            best, bf = cand, f
                    if bf >= 0.75:
                        break
                used = best
                shift = best
            for dx, dy, col, glows in pts:
                x, y = s[0] + dx + shift[0], s[1] + dy + shift[1]
                if 0 <= x < CELL[0] and 0 <= y < CELL[1] and a[y, x, 3] == 0:  # behind the hair: only on clear pixels
                    a[y, x, :3] = col
                    a[y, x, 3] = 255
                    glow[y, x] = glows
        return a, glow, used


def _dt_img(a: np.ndarray) -> np.ndarray:
    import cv2
    m = (a[..., 3] > 0).astype(np.uint8)
    dt = np.minimum(cv2.distanceTransform(m, cv2.DIST_L2, 3), 10.0) * 25.0
    return np.clip(cv2.GaussianBlur(dt.astype(np.float32), (0, 0), 1.0), 0, 255).astype(np.uint8)


def track_halo(alphas: list[np.ndarray], p0: tuple[float, float], p1: tuple[float, float]) -> list[tuple[float, float]]:
    """Where the halo is in every drawing of the segment (the pinned first, the new ones, the pinned last), by following the HEAD: DIS flow
    between neighbouring silhouettes, averaged over a window just under the halo, carried forward from the first pin and backward from the
    last pin and blended by time. Needs no detection; the pins anchor both ends."""
    import cv2
    imgs = [_dt_img(a) for a in alphas]
    dis = cv2.DISOpticalFlow_create(cv2.DISOPTICAL_FLOW_PRESET_MEDIUM)
    h, w = imgs[0].shape

    def step(f: np.ndarray, p: tuple[float, float]) -> tuple[float, float]:
        cx, cy = int(round(p[0])), int(round(p[1])) + 8
        y0, y1, x0, x1 = max(0, cy - 7), min(h, cy + 8), max(0, cx - 7), min(w, cx + 8)
        if y1 <= y0 or x1 <= x0:
            return p
        d = f[y0:y1, x0:x1].reshape(-1, 2).mean(0)
        d = np.clip(d, -12, 12)
        return (p[0] + float(d[0]), p[1] + float(d[1]))

    n2 = len(alphas)
    fwd = [p0]
    for k in range(n2 - 1):
        fwd.append(step(dis.calc(imgs[k], imgs[k + 1], None), fwd[-1]))
    bwd: list[tuple[float, float]] = [p1] * n2
    for k in range(n2 - 1, 0, -1):
        bwd[k - 1] = step(dis.calc(imgs[k], imgs[k - 1], None), bwd[k])
    out = []
    for k in range(n2):
        t = k / max(1, n2 - 1)
        out.append(((1 - t) * fwd[k][0] + t * bwd[k][0], (1 - t) * fwd[k][1] + t * bwd[k][1]))
    return out


def arc_positions(cl: Cleaner, centres: list[tuple[float, float] | None], n: int, alphas: list[np.ndarray] | None = None) -> list[tuple[int, int]]:
    """Per frame: the stamp's translation from the template. The model's own arc where it was found and plausible (within 14 px of where the
    head's flow track says), else the head's flow track; 3-tap smoothed against the pins."""
    t0 = cl.end_centre[0] or cl.end_centre[1]
    t1 = cl.end_centre[1] or cl.end_centre[0]
    assert t0 is not None and t1 is not None
    ref = cl.tpl_centre  # the stamp's own centre: a shift is how far the stamped template moves from where its own drawing had it
    assert ref is not None
    if alphas is not None and len(alphas) == n + 2:
        track = track_halo(alphas, t0, t1)[1:-1]
    else:
        track = [(t0[0] + (t1[0] - t0[0]) * (i + 1) / (n + 1), t0[1] + (t1[1] - t0[1]) * (i + 1) / (n + 1)) for i in range(n)]
    pos: list[tuple[float, float]] = [t0]
    for i in range(n):
        c = centres[i]
        tr = track[i]
        if c is not None and abs(c[0] - tr[0]) <= 14 and abs(c[1] - tr[1]) <= 14:
            cl.log["halo_detected"] = int(cl.log["halo_detected"]) + 1
        else:
            c = tr
            cl.log["halo_interp"] = int(cl.log["halo_interp"]) + 1
        pos.append(c)
    pos.append(t1)
    sm = [pos[0]]
    for i in range(1, len(pos) - 1):
        sm.append(((pos[i - 1][0] + 2 * pos[i][0] + pos[i + 1][0]) / 4.0, (pos[i - 1][1] + 2 * pos[i][1] + pos[i + 1][1]) / 4.0))
    sm.append(pos[-1])
    return [(int(round(p[0] - ref[0])), int(round(p[1] - ref[1]))) for p in sm[1:-1]]


# ---------------------------------------------------------------- the segment
def load_take(src: Path, first: int, drop_last: int) -> list[Image.Image]:
    files = sorted(src.glob("f*.png"), key=lambda p: int(p.stem[1:])) if src.is_dir() else [Path(x) for x in str(src).split(",")]
    files = files[first:len(files) - drop_last if drop_last else None]
    return [Image.open(f) for f in files]


def frame_diff(a: np.ndarray, b: np.ndarray) -> float:
    m = (a[..., 3] > 0) | (b[..., 3] > 0)
    return float(((np.abs(a.astype(int) - b.astype(int)).sum(-1) > 0) & m).sum()) / max(1, int(m.sum()))


def spread(total: int, n: int) -> list[int]:
    base, rem = divmod(total, n)
    return [base + (1 if i < rem else 0) for i in range(n)]


def build_segment(take: Path, seg_id: str, clip: str, form: str, pin_first: int, pin_last: int, opts: dict[str, str], out_root: Path) -> dict:
    at = atlas()
    ramp_cells = [at.cell(pin_first), at.cell(pin_last)]
    for i in (opts.get("ramp-idx", "") or "").split(","):
        if i:
            ramp_cells.append(at.cell(int(i)))
    if opts.get("ramp-clip"):
        ramp_cells += [at.cell(i) for i in at.clip_drawings(opts["ramp-clip"])]
    ramp = ramp_from(ramp_cells, int(opts.get("ramp-min", "6")))
    cl = Cleaner(pin_first, pin_last, ramp, int(opts.get("debris", "16")), "no-halo" not in opts, "no-stamp" not in opts)
    off = tuple(int(v) for v in opts.get("src-offset", "0,0").split(","))
    raw = [place(im, (off[0], off[1])) for im in load_take(take, int(opts.get("first", "1")), int(opts.get("drop-last", "1")))]
    if "keep" in opts:  # model frames by index into the take after frame 0 is dropped (0 = f1)
        sel = [int(v) for v in opts["keep"].split(",")]
    elif "stride" in opts:  # every k-th model frame, the last one before the pinned end included
        st = int(opts["stride"])
        sel = list(range(len(raw) - 1, -1, -st))[::-1]
    else:
        sel = list(range(len(raw)))
    raw = [raw[i] for i in sel]
    n_raw = len(raw)
    prep, centres = [], []
    for i, a in enumerate(raw):
        b, c, _ = cl.prepare(a, (i + 1) / (n_raw + 1))
        prep.append(b)
        centres.append(c)
    shifts = arc_positions(cl, centres, n_raw, [ramp_cells[0]] + prep + [ramp_cells[1]]) if cl.use_halo else [None] * n_raw
    body, glow = [], []
    applied: list[tuple[int, int] | None] = []
    for a, sh in zip(prep, shifts):
        b, g, used = cl.finish(a, sh)
        body.append(b)
        glow.append(g)
        applied.append(used)
    shifts = applied
    planted = {int(x) for x in opts.get("planted", "").split(",") if x}
    if "ground-row" in opts:
        gr = int(opts["ground-row"])
        for i in range(len(body)):
            if i in planted:
                body[i] = to_ground(body[i], gr)
                glow[i] = np.zeros_like(glow[i])  # a shifted drawing: the arc is re-found below
    # merge near-identical neighbours (against the previous KEPT drawing; the first compares with the pinned first)
    thr = float(opts.get("merge", "0.0"))
    keep_idx: list[int] = []
    prev = ramp_cells[0]
    for i, b in enumerate(body):
        if frame_diff(prev, b) <= thr:
            continue
        keep_idx.append(i)
        prev = b
    if keep_idx and frame_diff(prev, ramp_cells[1]) <= thr and len(keep_idx) > 1:
        keep_idx.pop()  # the last new drawing is the pinned last one again
    body = [body[i] for i in keep_idx]
    glow = [glow[i] for i in keep_idx]
    shifts_k = [shifts[i] for i in keep_idx]
    n = len(body)
    # sockets: silhouette formulas corrected by the pinned ends' real values (delta lerped by time)
    sil0 = silhouette_sockets(ramp_cells[0], tuple(at.sockets(pin_first)["halo"]))
    sil1 = silhouette_sockets(ramp_cells[1], tuple(at.sockets(pin_last)["halo"]))
    d0 = {k: np.array(at.sockets(pin_first)[k]) - np.array(sil0[k]) for k in SOCKET_KEYS}
    d1 = {k: np.array(at.sockets(pin_last)[k]) - np.array(sil1[k]) for k in SOCKET_KEYS}
    socks: list[dict] = []
    snap_max = 0.0
    for j in range(n):
        t = (keep_idx[j] + 1) / (n_raw + 1)
        sh = shifts_k[j] or (0, 0)
        hs = at.sockets(pin_first)["halo"] if cl.arc[0] is not None else at.sockets(pin_last)["halo"]
        halo = (hs[0] + sh[0], hs[1] + sh[1]) if cl.use_halo else (int(round(at.sockets(pin_first)["halo"][0] * (1 - t) + at.sockets(pin_last)["halo"][0] * t)),
                                                                   int(round(at.sockets(pin_first)["halo"][1] * (1 - t) + at.sockets(pin_last)["halo"][1] * t)))
        s = silhouette_sockets(body[j], halo)
        mask = body[j][..., 3] > 0
        row: dict[str, list[int]] = {}
        for k in SOCKET_KEYS:
            if k in ("halo", "feet"):
                v = np.array(s[k])
            elif k == "cradle" or max(float(np.abs(d0[k]).max()), float(np.abs(d1[k]).max())) > 8.0:
                # the silhouette formula does not find this socket on a pin (a slumped pose: the front-most pixel is the hair, not the hand):
                # the pins' real sockets, lerped by time
                v = np.rint(np.array(at.sockets(pin_first)[k]) * (1 - t) + np.array(at.sockets(pin_last)[k]) * t).astype(int)
            else:
                v = np.array(s[k]) + np.rint(d0[k] * (1 - t) + d1[k] * t).astype(int)
            if k == "head":
                v = np.array(row["halo"]) + np.rint(np.array([0, 7]) * (1 - t) + (np.array(at.sockets(pin_last)["head"]) - np.array(at.sockets(pin_last)["halo"])) * t).astype(int) if "halo" in row else v
            pt, dist = snap_on(mask, int(v[0]), int(v[1])) if k != "feet" else (list(map(int, v)), 0.0)
            snap_max = max(snap_max, dist)
            row[k] = pt
        socks.append(row)
    cl.log["snap_max"] = snap_max
    # ticks per sequence entry: refs first/last + the new drawings
    ext = "ext" in opts  # an extension loop (F's "ext"): [ref X, new..., ref X], both ends short, kind idle
    loop = "loop" in opts  # a looping clip: the last pin is the first drawing again, so it is not played twice
    pingpong = "pingpong" in opts  # the new drawings forward then back (the same drawings reversed, no new texture): a smaller swing of the same take
    skip_first = "skip-first" in opts  # the previous segment's last drawing already is this one's start: no first ref (a join between two takes of one clip)
    order = list(range(n)) + (list(range(n - 2, -1, -1)) if pingpong else [])
    entries = len(order) + (0 if loop else 1) + (0 if skip_first else 1)
    if "holds" in opts:
        holds = [int(h) for h in opts["holds"].split(",")]
        if len(holds) != entries:
            raise SystemExit(f"{seg_id}: --holds has {len(holds)} entries, the sequence has {entries} ({n} new + the refs it keeps)")
    else:
        eh = [int(h) for h in opts["end-holds"].split(",")] if "end-holds" in opts else None
        total = int(opts.get("ticks", str(entries * 2)))
        if eh and skip_first:
            rest = total - eh[1]
            holds = (spread(rest, len(order)) if n else []) + ([] if loop else [eh[1]])
        elif eh:
            rest = total - eh[0] - eh[1]
            holds = [eh[0]] + (spread(rest, len(order)) if n else []) + ([] if loop else [eh[1]])
        else:
            holds = spread(total, entries)
        holds = [max(1, h) for h in holds]
    hold_range = [int(v) for v in opts["hold-range"].split(",")] if "hold-range" in opts else None
    if ext:
        opts = dict(opts, kind="idle")
    seq = ([] if skip_first else [{"ref": pin_first}]) + [{"new": i} for i in order] + ([] if loop else [{"ref": pin_last}])
    d = out_root / form_dir(form) / seg_id
    d.mkdir(parents=True, exist_ok=True)
    Image.fromarray(np.concatenate(body, 1) if body else np.zeros((CELL[1], CELL[0], 4), np.uint8)).save(d / "frames.png")
    gl = []
    for b, g in zip(body, glow):
        z = np.zeros_like(b)
        z[g] = b[g]
        gl.append(z)
    Image.fromarray(np.concatenate(gl, 1) if gl else np.zeros((CELL[1], CELL[0], 4), np.uint8)).save(d / "glow.png")
    meta = {"id": seg_id, "clip": clip, "form": form, "cell": list(CELL), "anchor": list(ANCHOR), "n": n, "pin_first": pin_first, "pin_last": pin_last,
            "sequence": seq, "holds": holds, "hold_range": hold_range, "sockets": socks, "kind": opts.get("kind", "motion"),
            "source": {"tool": "animate_image_pixminimax", "take": opts.get("take-name", take.name), "seed": opts.get("seed"), "job": opts.get("job"),
                       "cleanup": "tools/r47/clean_desire.py", "ramp": [list(map(int, c)) for c in ramp.tolist()], "halo": cl.log, "merged": n_raw - n}}
    (d / "seg.json").write_text(json.dumps(meta, separators=(",", ":")), encoding="utf-8")
    return meta


def form_dir(form: str) -> str:
    return {"tall": "hall", "monster": "cloister", "winged": "fall", "transition": "hall", "true": "true"}.get(form, form)


def write_clip(clip: str, form: str, segments: list[str], ticks: int | None, loop: bool, kind: str, out_root: Path, r16: dict | None = None, ext: str = "") -> Path:
    at = atlas()
    t = ticks if ticks is not None else at.clip_ticks(clip)
    d = out_root / form_dir(form)
    d.mkdir(parents=True, exist_ok=True)
    meta = {"clip": clip, "form": form, "ticks": t, "loop": loop, "kind": kind, "segments": segments}
    if r16:
        meta["r16"] = r16
    if ext:
        meta["ext"] = ext  # F's extension loop: an idle-kind segment that starts and ends on the clip's last drawing, cycled when a move outlasts the clip
    p = d / f"{clip}.clip.json"
    p.write_text(json.dumps(meta, separators=(",", ":")), encoding="utf-8")
    # the sum of every holds of every segment must equal the clip's ticks: F's builder fails otherwise; say so here
    tot = 0
    for s in segments:
        sj = json.loads((d / s / "seg.json").read_text(encoding="utf-8"))
        tot += sum(sj["holds"])
        # a join merges the shared key drawing: nothing to subtract (ticks are summed)
    print(f"{clip}: segments {segments} ext {ext or '-'} holds sum {tot} vs clip ticks {t}" + ("" if tot == t or not segments else "   <-- MISMATCH"))
    return p


# ---------------------------------------------------------------- proofs
def sequence_cells(seg_dir: Path) -> tuple[list[np.ndarray], list[np.ndarray], dict]:
    meta = json.loads((seg_dir / "seg.json").read_text(encoding="utf-8"))
    at = atlas()
    fr = np.array(Image.open(seg_dir / "frames.png").convert("RGBA"))
    gl = np.array(Image.open(seg_dir / "glow.png").convert("RGBA"))
    cells, glows = [], []
    for e in meta["sequence"]:
        if "ref" in e:
            cells.append(at.cell(e["ref"]))
            glows.append(at.glow_cell(e["ref"]))
        else:
            k = e["new"]
            cells.append(fr[:, k * CELL[0]:(k + 1) * CELL[0]])
            glows.append(gl[:, k * CELL[0]:(k + 1) * CELL[0]])
    return cells, glows, meta


def sheet(seg_dir: Path, scale: int = 3, cols: int = 6) -> Path:
    cells, glows, meta = sequence_cells(seg_dir)
    w, h = CELL[0] * scale, CELL[1] * scale
    rows = (len(cells) + cols - 1) // cols
    sh = Image.new("RGBA", (cols * w, rows * (h + 14)), (38, 46, 74, 255))
    dr = ImageDraw.Draw(sh)
    for i, (c, g) in enumerate(zip(cells, glows)):
        x, y = (i % cols) * w, (i // cols) * (h + 14)
        im = Image.fromarray(c).resize((w, h), Image.NEAREST)
        sh.alpha_composite(im, (x, y + 14))
        gm = (g[..., 3] > 0)
        gi = np.zeros((*gm.shape, 4), np.uint8)
        gi[gm] = (0, 255, 255, 255)
        ov = Image.fromarray(gi).resize((w, h), Image.NEAREST)
        ovp = np.array(ov)
        ovp[..., 3] = np.where(ovp[..., 3] > 0, 90, 0)
        sh.alpha_composite(Image.fromarray(ovp), (x, y + 14))
        e = meta["sequence"][i]
        lab = f"{i} ref {e['ref']}" if "ref" in e else f"{i} new {e['new']}"
        dr.text((x + 4, y + 1), f"{lab}  hold {meta['holds'][i]}", fill=(255, 255, 255, 255))
        if "new" in e:
            s = meta["sockets"][e["new"]]
            for k, col in (("halo", (0, 255, 255, 255)), ("hand_r", (0, 255, 0, 255)), ("chest", (255, 0, 255, 255))):
                px, py = s[k]
                dr.rectangle([x + px * scale - 2, y + 14 + py * scale - 2, x + px * scale + 2, y + 14 + py * scale + 2], outline=col)
    out = seg_dir / "sheet3x.png"
    sh.convert("RGB").save(out)
    return out


def strip_png(seg_dir: Path, scale: int = 1) -> Path:
    cells, _, meta = sequence_cells(seg_dir)
    sys.path.insert(0, str(ROOT / "tools/r47"))
    import boil_local as B  # noqa: E402
    num = B.clip_number(cells)
    st = np.concatenate(cells, 1)
    im = Image.fromarray(st)
    if scale != 1:
        im = im.resize((im.width * scale, im.height * scale), Image.NEAREST)
    out = seg_dir / "sequence_strip.png"
    im.save(out)
    print(f"{meta['id']}: {len(cells)} drawings, local boil {num:.2f} -> {out}")
    return out


def fetch(job: str, frames: int, take: str) -> str:
    d = TAKES / take
    d.mkdir(parents=True, exist_ok=True)
    ok = 0
    for i in range(frames):
        try:
            with urllib.request.urlopen(f"https://api.pixellab.ai/mcp/images/{job}/download?index={i}", timeout=40) as r:
                (d / f"f{i}.png").write_bytes(r.read())
                ok += 1
        except Exception as e:  # 423 = not ready
            print(f"f{i}: {getattr(e, 'code', e)}")
    return f"{take}: {ok}/{frames} frames in {d}"


def fetch_jobs(names: list[str]) -> None:
    """Download every take named in tools/r47/jobs_a.json (all of them when none are named); frames + 1 images each."""
    jobs = json.loads((ROOT / "tools/r47/jobs_a.json").read_text(encoding="utf-8"))
    for n in names or sorted(jobs):
        j = jobs[n]
        if (TAKES / n / f"f{j['frames']}.png").exists():
            continue
        print(fetch(j["job"], j["frames"] + 1, n))


# ---------------------------------------------------------------- cli
def _opts(argv: list[str]) -> tuple[list[str], dict[str, str]]:
    pos, o = [], {}
    for a in argv:
        if a.startswith("--"):
            k, _, v = a[2:].partition("=")
            o[k] = v
        else:
            pos.append(a)
    return pos, o


def main(argv: list[str]) -> int:
    if len(argv) < 2:
        print(__doc__)
        return 1
    cmd, (pos, o) = argv[1], _opts(argv[2:])
    out_root = Path(o["out"]) if "out" in o else DEFAULT_OUT
    if not out_root.is_absolute():
        out_root = ROOT / out_root
    if cmd == "ramp":
        at = atlas()
        idx: list[int] = []
        for tok in pos[0].split(","):
            idx += [int(tok)] if tok.isdigit() else at.clip_drawings(tok)
        r = ramp_from([at.cell(i) for i in idx], int(o.get("ramp-min", "6")))
        print(len(r), "colours; outline", outline_colour(r))
        print(" ".join("#%02x%02x%02x" % tuple(c) for c in r.tolist()))
        return 0
    if cmd == "fetchjobs":
        fetch_jobs(pos)
        return 0
    if cmd == "fetch":
        print(fetch(pos[0], int(pos[1]), pos[2]))
        return 0
    if cmd == "seg":
        take = Path(pos[0])
        if not take.exists():
            take = TAKES / pos[0]
        meta = build_segment(take, o["id"], o["clip"], o.get("form", "tall"), int(o["pin-first"]), int(o["pin-last"]), o, out_root)
        d = out_root / form_dir(o.get("form", "tall")) / o["id"]
        print(f"{o['id']}: {meta['n']} new drawings (merged {meta['source']['merged']}), holds {meta['holds']}, halo {meta['source']['halo']}")
        print(sheet(d))
        strip_png(d)
        return 0
    if cmd == "clip":
        write_clip(pos[0], o.get("form", "tall"), [x for x in o.get("segments", "").split(",") if x], int(o["ticks"]) if "ticks" in o else None, o.get("loop", "0") == "1",
                   o.get("kind", "motion"), out_root, None, o.get("ext", ""))
        return 0
    if cmd == "sheet":
        print(sheet(Path(pos[0]), int(o.get("scale", "3"))))
        return 0
    if cmd == "strip":
        strip_png(Path(pos[0]), int(o.get("scale", "1")))
        return 0
    print(__doc__)
    return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))
