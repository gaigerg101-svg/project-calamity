"""Run 62 lane H: the Headmaster's rig, second pass (GG live 16:22 "is the headmaster fully animated??"). Builds on tools/r60d/rig60.py (same
drawn rigid parts, same RotSprite bake, same sheet format); what changes:
  * the robe is TWO rigid layers cut at the hip row (the drawing's own pixels, no new body drawing): the torso (head, shoulders, stole, arms) on the
    body's transform, the skirt (hip to feet) planted on the floor, turning only 35 % of the torso's lean, its rows shifted by whole pixels by a
    damped spring that lags the torso (per tick, at B's spans: the cloth trails a fast move and settles after it); a still drawing stays still to
    the pixel (every row shift is an integer, every colour the drawing's own);
  * the wind-ups weigh back and sink (the torso over the planted skirt) and the strikes commit forward (the lead 17:05, A);
  * stand: a breath on the torso, the stole's tails a drawing later, the hem planted; walk: 12 drawings on the same 36 ticks, a wave down the hem;
  * kneel: a fold in 12 drawings at span 60 (lean, sink, sink, the drawn kneel settling, back up), the crook set down on the floor and picked up
    again (it no longer vanishes); death: the fold, the kneel tipping, the drawn fall lowered onto the floor;
  * the lead's contrast pick (17:20, "step + rim"): the gown one value step lighter, a 1 px cool rim on the top and back edges (never on the lantern);
  * per tick the hurtbox (info.body) and the lantern point (info.lantern) are the Run 60 sheet's, so B's fight reads exactly what it read
    (tests/r62_h_rig_test.gd compares them tick by tick).
python tools/r62h/rig62h.py [--out=proofs/r62/h/rig] [--export] [--norim]"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r60d"))
import rig60 as R  # noqa: E402

CW, CH, OX, OY = R.CW, R.CH, R.OX, R.OY
HIP = R.HIP
SEAM = int(R.BODY_AT[1] + 52)  # the hip row in the cell: the torso above, the skirt from here down
FEET = OY
EXT = 4  # the skirt's top row repeated this many rows up, under the torso (fills the seam when the torso rises or leans)
SKIRT_TURN = 0.35  # the skirt turns this share of the torso's lean
LAG_MAX = 5.0

STEP = {(62, 62, 83): (85, 87, 113), (74, 78, 92): (99, 105, 125), (47, 43, 56): (62, 62, 83), (35, 32, 43): (47, 43, 56)}
RIM = (126, 138, 178)
SMEARS = [R.SMEAR_CORE, R.SMEAR_EDGE, R.RED_SMEAR_CORE, R.RED_SMEAR_EDGE]


# ---------------------------------------------------------------- 1x layers
def gown_step(a: np.ndarray) -> np.ndarray:
    """The lead's contrast pick: the gown's dark-mid colours one value step lighter (exact map; other gown mids of the drawn bodies x1.36)."""
    out = a.copy()
    rgb = a[..., :3].astype(int)
    op = a[..., 3] > 0
    done = np.zeros(op.shape, bool)
    for src, dst in STEP.items():
        m = op & np.all(rgb == np.array(src), axis=-1)
        out[m, :3] = dst
        done |= m
    v = rgb.mean(axis=2)
    sat = rgb.max(axis=2) - rgb.min(axis=2)
    m = op & ~done & (v >= 50) & (v <= 80) & (sat < 30) & (rgb[..., 2] >= rgb[..., 0])
    out[m, :3] = np.clip(rgb[m] * 1.36, 0, 255).astype(np.uint8)
    return out


def hem_cell(s: int) -> np.ndarray:
    im = np.array(Image.open(R.BATCH / "P4_hem" / f"cand_{s}.png").convert("RGBA"))[13:13 + 80, 26:26 + 44]
    im[..., 3] = np.where(im[..., 3] > 0, 255, 0)
    im = R.drop_specks(im)
    a = np.array(Image.fromarray(im).transpose(Image.FLIP_LEFT_RIGHT))
    return R.place(gown_step(R.stole_step(R.stole_down(a))), R.BODY_AT)


def cells_1x() -> dict:
    body = R.place(gown_step(R.stole_step(R.load(R.P / "body.png"))), R.BODY_AT)
    C = {"body": body}
    for s in R.HEMS:
        C[f"hem_{s}"] = hem_cell(s)
    return C


def torso_of(cell: np.ndarray) -> np.ndarray:
    t = cell.copy()
    t[SEAM:] = 0
    return t


def skirt_of(cell: np.ndarray) -> np.ndarray:
    s = cell.copy()
    s[:SEAM] = 0
    for i in range(1, EXT + 1):
        s[SEAM - i] = cell[SEAM]
    return s


def stole_mask(cell: np.ndarray) -> np.ndarray:
    rgb = cell[..., :3].astype(int)
    v = rgb.mean(axis=2)
    sat = rgb.max(axis=2) - rgb.min(axis=2)
    m = (cell[..., 3] > 0) & (v >= 105) & (sat < 40)
    m[:SEAM] = False
    return m


def shift_rows(s: np.ndarray, shifts: dict) -> np.ndarray:
    """Every skirt row y moved sideways by shifts[y] whole pixels (empty fill): the drawing's own pixels, no resampling."""
    out = s.copy()
    for y, d in shifts.items():
        if d == 0:
            continue
        row = s[y]
        new = np.zeros_like(row)
        if d > 0:
            new[d:] = row[:-d]
        else:
            new[:d] = row[-d:]
        out[y] = new
    return out


def lift_stole(s: np.ndarray, m: np.ndarray, dy: int) -> np.ndarray:
    """The stole's tails (pixels in m) moved up |dy| rows; what they uncover takes the robe pixel just below the tail's old end."""
    if dy == 0:
        return s
    out = s.copy()
    ys, xs = np.nonzero(m)
    out[ys, xs] = 0
    for y, x in zip(ys, xs):
        yy = y + dy
        if 0 <= yy < CH:
            out[yy, x] = s[y, x]
    for x in np.unique(xs):
        col = ys[xs == x]
        bot = col.max()
        fill = s[bot + 1, x] if bot + 1 < CH and s[bot + 1, x, 3] > 0 and not m[bot + 1, x] else s[bot, x]
        for y in range(bot + dy + 1, bot + 1):
            if not m[y, x] or y > bot + dy:
                out[y, x] = fill
    return out


_BIG: dict = {}


def big_cached(key: tuple, a: np.ndarray) -> np.ndarray:
    if key not in _BIG:
        _BIG[key] = R.big(a)
    return _BIG[key]


# ---------------------------------------------------------------- keys
NEW = {"lag": 0.0, "wave": None, "stl": 0, "sink": 0.0, "free": None, "kby": 0.0}


def K(**kw: object) -> dict:
    d = R.K()
    d.update(NEW)
    for k, v in kw.items():
        d[k] = float(v) if isinstance(v, int) and not isinstance(v, bool) and k not in ("smear", "stl", "hem") else v
    return d


def up(k: dict) -> dict:
    o = dict(NEW)
    o.update(k)
    return o


def res(k: dict, hint: float) -> dict:
    """rig60's resolve (the crook's head where the key names it) with the sink counted in the fist's height."""
    if not k.get("head"):
        return k
    kk = dict(k)
    kk["by"] = k["by"] + k.get("sink", 0.0)
    r = R.resolve(kk, hint)
    r["by"] = k["by"]
    return r


def drive(k: dict) -> float:
    return k["bx"] + 0.5 * k["br"]


def ticks_of(n: int, span: int | None, holds: list[int] | None) -> list[list[int]]:
    """For each drawing, the ticks it is shown at B's span (or by its holds)."""
    out: list[list[int]] = [[] for _ in range(n)]
    if span:
        for t in range(span):
            out[min(n - 1, t * n // span)].append(t)
    else:
        t = 0
        for i, h in enumerate(holds or [6] * n):
            out[i] = list(range(t, t + h))
            t += h
    return out


def spring_chain(chain: list[tuple[list[dict], int | None, list[int] | None]], k: float = 0.06, d: float = 0.30,
                 settle: bool = True) -> None:
    """The skirt's lag (px at the hem, + = toward his front) per drawing: a damped spring per tick following the torso's drive, sampled at the
    middle of each drawing's ticks; the chain's last quarter fades to 0 so the clip hands a still hem to the stand."""
    x_prev = None
    c = v = 0.0
    seqs = []
    for keys, span, holds in chain:
        tk = ticks_of(len(keys), span, holds)
        for i, kk in enumerate(keys):
            for _ in tk[i]:
                seqs.append((kk, i))
    total = len(seqs)
    samples: dict[int, list[float]] = {}
    for n, (kk, _) in enumerate(seqs):
        x = drive(kk)
        if x_prev is None:
            c = x
        x_prev = x
        a = k * (x - c) - d * v
        v += a
        c += v
        lag = c - x
        if settle and n > total * 0.75:
            lag *= max(0.0, (total - n) / (total * 0.25))
        samples.setdefault(id(kk), []).append(lag)
    for keys, _, _ in chain:
        for kk in keys:
            s = samples.get(id(kk), [0.0])
            kk["lag"] = max(-LAG_MAX, min(LAG_MAX, s[len(s) // 2]))


def poses() -> dict:
    C0 = R.poses()
    C: dict[str, dict] = {nm: dict(c, frames=[up(f) for f in c["frames"]]) for nm, c in C0.items()}

    # ---- stand: 8 drawings x 5 ticks (the same 40): the torso breathes 1 px, the stole's tails one drawing later, the hem planted; the lantern's
    # sway as before (sampled at the old drawings' values)
    sw = [-3.0, -3.0, 0.0, 0.0, 3.0, 3.0, 0.0, 0.0]
    by = [0.0, 0.0, -1.0, -1.0, -1.0, -1.0, 0.0, 0.0]
    stl = [0, 0, 0, -1, -1, -1, -1, 0]
    C["stand"] = {"frames": [K(sw=sw[i], by=by[i], stl=stl[i]) for i in range(8)], "holds": [5] * 8, "loop": True}

    # ---- walk: 12 drawings x 3 ticks (the same 36): the drawn hems two drawings each, a wave travelling down the hem, the bob on the torso only
    walk = []
    order = [0, 0, 2, 2, 1, 1, 0, 0, 2, 2, 1, 1]
    for i in range(12):
        ph = i / 12.0
        walk.append(K(by=-1.0 if (i // 2) % 3 == 1 else 0.0, ca=8.0 * math.sin(ph * 2 * math.pi), sw=-8.0 * math.sin(ph * 2 * math.pi + 0.8),
                      fr=4.0 * math.sin(ph * 2 * math.pi), hem=R.HEMS[order[i]], wave=ph * 2.0))
    C["walk"] = {"frames": walk, "holds": [3] * 12, "loop": True}

    # ---- the crook sweep (the lead's A): reap = the weight goes back and down (the torso leans back, sinks over the planted skirt), the crook
    # pulled low behind; reap_strike = commits forward and down; sweep_rec = rises, the skirt arriving late. Crook heads as Run 60 (B's mark).
    reap_body = [(-1, 0, -3, 0), (-2, 1, -5, 1), (-3, 1, -7, 2), (-4, 2, -8, 3), (-5, 2, -9, 4), (-5, 3, -10, 4), (-6, 3, -10, 5)]
    rp = [dict(f) for f in C["reap"]["frames"]]
    for f, (bx, byy, br, sk) in zip(rp, reap_body):
        f.update(bx=float(bx), br=float(br), sink=float(sk), by=0.0)
    rp = [res(f, f["ca"]) for f in rp]
    C["reap"]["frames"] = rp
    rs = [dict(f) for f in C["reap_strike"]["frames"]]
    for f, (bx, br, sk) in zip(rs, [(3, 12, 5), (8, 16, 4), (9, 15, 3)]):
        f.update(bx=float(bx), br=float(br), sink=float(sk))
    C["reap_strike"]["frames"] = [res(f, f["ca"]) for f in rs]
    sr = [dict(f) for f in C["sweep_rec"]["frames"]]
    for f, (bx, br, sk) in zip(sr, [(7, 11, 3), (5, 7, 2), (3, 3, 1), (1, 1, 0), (0, 0, 0)]):
        f.update(bx=float(bx), br=float(br), sink=float(sk))
    C["sweep_rec"]["frames"] = [res(f, f["ca"]) for f in sr]

    # ---- hall_sweep: the raise weighs back further and sinks at its top; the slam drives down; the recovery settles
    ra = C["raise"]["frames"]
    for f, (bx, br, sk) in zip(ra, [(-1, -2, 0), (-2, -5, 1), (-4, -8, 1), (-5, -11, 2), (-6, -13, 3), (-6, -14, 4)]):
        f.update(bx=float(bx), br=float(br), sink=float(sk))
    for nm in ("slam", "strike"):
        for f, (bx, br, sk) in zip(C[nm]["frames"], [(1, 4, 4), (6, 14, 6), (6, 13, 5)]):
            f.update(bx=float(bx), br=float(br), sink=float(sk), by=0.0)
    for f, (bx, br, sk) in zip(C["slam_rec"]["frames"], [(5, 11, 4), (4, 8, 3), (2, 4, 2), (1, 1, 1), (0, 0, 0)]):
        f.update(bx=float(bx), br=float(br), sink=float(sk), by=0.0)

    # ---- the kneel (the 50 % beat, span 60): 12 drawings x 5 ticks; the drawn kneel at t20-39 as in Run 60 (the hurtbox there unchanged)
    lean = dict(C0["kneel"]["frames"][1])
    hold_down = K(bx=4, br=18, fr=24, ca=62, sink=13, sw=0)
    floor_crook = {"x": held_foot_x(hold_down) + 6.0, "a": 90.0, "lift": 0.0}
    kn = []
    kn.append(K(**_mixk(R.K(), lean, 0.4, ca=4.0)))
    kn.append(K(**_mixk(R.K(), lean, 0.85, ca=16.0, sw=-6.0)))
    kn.append(K(bx=3, br=13, fr=20, ca=38, sink=6, sw=-14))
    kn.append(hold_down)
    kn.append(K(drawn="kneel", crook=False, kby=1.0, free=dict(floor_crook, lift=2.0)))
    kn.append(K(drawn="kneel", crook=False, free=dict(floor_crook)))
    kn.append(K(drawn="kneel", crook=False, kby=-1.0, free=dict(floor_crook)))
    kn.append(K(drawn="kneel", crook=False, free=dict(floor_crook)))
    kn.append(K(bx=5, br=24, fr=30, sink=13, crook=False, free=dict(floor_crook)))  # the hand reaches down for it
    kn.append(K(bx=4, br=16, fr=24, ca=66, sink=9, sw=-10))  # picked up
    kn.append(K(**_mixk(R.K(), lean, 0.65, ca=24.0, sw=10.0)))
    kn.append(K(**_mixk(R.K(), lean, 0.25, ca=4.0, sw=-2.0)))
    C["kneel"] = {"frames": kn, "loop": False}

    # ---- death (B's kill: no span, its holds): the fold down (the crook tipping, then set down), the kneel tipping forward, the drawn fall lowered
    de = []
    de.append(K(bx=2, br=9, fr=14, ca=28, sink=4, sw=-10))
    de.append(K(bx=4, br=18, fr=24, ca=62, sink=12, sw=0))
    de.append(K(drawn="kneel", crook=False, kby=1.0, free=dict(floor_crook, lift=2.0)))
    de.append(K(drawn="kneel", crook=False, free=dict(floor_crook)))
    de.append(K(drawn="kneel", crook=False, br=12, by=1, free=dict(floor_crook)))
    de.append(K(drawn="kneel", crook=False, br=26, by=4, bx=4, free=dict(floor_crook)))
    de.append(K(drawn="fall1", crook=False, free=dict(floor_crook)))  # lane D's drawn in-betweens (r62d 27bdc9c00, in context): the knee buckle
    de.append(K(drawn="fall2", crook=False, free=dict(floor_crook)))  # the half-fall
    de.append(K(drawn="fallen", crook=False, kby=-1.0, free=dict(floor_crook)))
    de.append(K(drawn="fallen", crook=False, free=dict(floor_crook)))
    C["death"] = {"frames": de, "holds": [5, 5, 4, 5, 5, 5, 4, 4, 4, 6], "loop": False}

    # ---- the skirt's lag: one spring per chain, at B's spans
    S = SPANS
    spring_chain([(C["reap"]["frames"], S["reap"], None), (C["reap_strike"]["frames"], S["reap_strike"], None),
                  (C["sweep_rec"]["frames"], S["sweep_rec"], None)])
    spring_chain([(C["raise"]["frames"], S["raise"], None), (C["slam"]["frames"], S["slam"], None), (C["slam_rec"]["frames"], S["slam_rec"], None)])
    spring_chain([(C["strike"]["frames"], S["slam"], None)], settle=False)
    spring_chain([(C["cast"]["frames"], S["cast"], None), (C["release"]["frames"], S["release"], None)], settle=False)
    spring_chain([(C["cast_red"]["frames"], S["cast_red"], None), (C["release_red"]["frames"], S["release_red"], None),
                  (C["cast_rec"]["frames"], S["cast_rec"], None)])
    spring_chain([(C["parried"]["frames"], S["parried"], None)])
    spring_chain([(C["hurt"]["frames"], None, C["hurt"].get("holds"))])
    spring_chain([(C["kneel"]["frames"], S["kneel"], None)])
    spring_chain([(C["death"]["frames"], None, C["death"]["holds"])])
    return C


def held_foot_x(k: dict) -> float:
    """Where the held crook's foot is (px ahead of his feet) at key k: the crook set down starts from there."""
    tb = R.Xf(HIP, k["br"], (k["bx"], k["by"] + k.get("sink", 0.0)))
    tf = R.Xf(R.ELBOW, k["fr"])
    tc = R.Xf(R.FIST, k["ca"] - k["br"] - k["fr"])
    slide = R.Xf((0.0, 0.0), 0.0, (R.POLE_DIR[0] * k["gs"], R.POLE_DIR[1] * k["gs"]))
    return R.chain_fwd([slide, tc, tf, tb], R._pb)[0] - OX


def _mixk(a: dict, b: dict, t: float, **over: float) -> dict:
    m = R.mix(a, b, t)
    o = {k: m[k] for k in ("bx", "by", "br", "fr", "ca", "gs", "sw")}
    o.update(over)
    return o


SPANS = {"reap": 46, "reap_strike": 8, "sweep_rec": 34, "raise": 44, "slam": 8, "slam_rec": 34, "cast": 42, "cast_red": 42, "release": 8,
         "release_red": 10, "cast_rec": 30, "blink": 12, "kneel": 60, "parried": 60}


# ---------------------------------------------------------------- one drawing
def skirt_shifts(k: dict) -> dict:
    sh = {}
    span = FEET - SEAM
    for y in range(SEAM, FEET + 1):
        w = ((y - SEAM) / span) ** 1.3
        d = k.get("lag", 0.0) * w
        if k.get("wave") is not None:
            d += 1.4 * w * math.sin(2 * math.pi * (k["wave"] - (y - SEAM) / 40.0))
        sh[y] = int(round(d))
    return sh


def body_layers(C1: dict, k: dict) -> tuple[np.ndarray, np.ndarray]:
    src = C1[f"hem_{k['hem']}"] if k.get("hem") else C1["body"]
    tor = big_cached(("torso",), torso_of(C1["body"]))
    sk1 = skirt_of(src)
    sh = skirt_shifts(k)
    stl = int(k.get("stl", 0))
    sm = stole_mask(sk1)
    sk1 = lift_stole(sk1, sm, stl)
    sk1 = shift_rows(sk1, sh)
    key = ("skirt", k.get("hem"), stl, tuple(sh[y] for y in range(SEAM, FEET + 1)))
    return tor, big_cached(key, sk1)


def free_crook(L: dict, fc: dict) -> tuple[np.ndarray, np.ndarray]:
    """The crook set down: its foot on the floor `x` px ahead of his feet, tipped forward `a` degrees (90 = lying), `lift` px off the floor; the
    lantern lies beside the curl."""
    pb = R._pb
    piv = pb
    foot = (OX + fc["x"], OY - fc.get("lift", 0.0))
    t = R.Xf(piv, fc["a"] - R.A0, (foot[0] - piv[0], foot[1] - piv[1]))
    crook = R.render(L["crook"], [t])
    hook = t.fwd(R.HOOK)
    tl = R.Xf(R.HOOK, 90.0 if fc["a"] > 60 else fc["a"] * 0.5, (hook[0] - R.HOOK[0], hook[1] - R.HOOK[1]))
    lan = R.render(L["lantern_off"], [tl])
    # never under the floor: lift both by the lowest pixel below the feet row
    for img in (crook, lan):
        ys = np.nonzero(img[..., 3].any(axis=1))[0]
        if len(ys) and ys.max() > OY:
            dy = ys.max() - OY
            img[:] = np.roll(img, -dy, axis=0)
    return crook, lan


FALL_CELLS = {"fall1": "art/bosses/r62/headmaster_fall_1.png", "fall2": "art/bosses/r62/headmaster_fall_2.png"}
_FALL: dict = {}


def fall_cell(nm: str) -> np.ndarray:
    """Lane D's drawn in-between (a whole 208 x 168 cell at the sheet's anchor, facing right, the stepped gown, no rim)."""
    if nm not in _FALL:
        a = np.array(Image.open(ROOT / FALL_CELLS[nm]).convert("RGBA"))
        a[..., 3] = np.where(a[..., 3] > 0, 255, 0)
        _FALL[nm] = a
    return _FALL[nm].copy()


def edges(sil: np.ndarray) -> np.ndarray:
    """The top and back (facing right: left) edge pixels of a silhouette (alpha > 0)."""
    above = np.zeros_like(sil)
    above[1:] = ~sil[:-1]
    above[0] = True
    behind = np.zeros_like(sil)
    behind[:, 1:] = ~sil[:, :-1]
    behind[:, 0] = True
    return sil & (above | behind)


def frame(L: dict, C1: dict, k: dict, prev: dict | None, rim_on: bool) -> np.ndarray:
    """One drawing. The rim (the lead's pick) is the top and back edge of the FIGURE's own silhouette (the robe, the head, the arms, the drawn
    bodies), never on the crook, the lantern or the smear; drawn under whatever covers it."""
    empty = np.zeros((CH, CW, 4), np.uint8)
    under = empty
    lan_img = None
    above_parts: list[np.ndarray] = []  # drawn over the figure (the smear, the crook): they hide the rim where they cover it
    fig_top: list[np.ndarray] = []  # drawn over those, but part of the figure (the forearm)
    if k.get("free"):
        ci, li = free_crook(L, k["free"])
        under = ci
        lan_img = li
    if k.get("drawn") in FALL_CELLS:
        fig = fall_cell(k["drawn"])
    elif k.get("drawn"):
        nm = k["drawn"]
        if k.get("fall") is not None:
            # the drawn fall lowered onto the floor: rotated about its back end (the hem on the floor), the head end up `fall` degrees
            ys, xs = np.nonzero(R.render(L["drawn_" + nm], [R.Xf(HIP, 0.0)])[..., 3])
            piv = (float(xs.min()), float(OY))
            fig = R.render(L["drawn_" + nm], [R.Xf(piv, k["fall"])])
        else:
            tb = R.Xf(HIP, k["br"], (k["bx"], k["by"] + k.get("kby", 0.0)))
            fig = R.render(L["drawn_" + nm], [tb])
    else:
        tb = R.Xf(HIP, k["br"], (k["bx"], k["by"] + k.get("sink", 0.0)))
        ts = R.Xf(HIP, k["br"] * SKIRT_TURN, (k["bx"], 0.0))
        tor, sk = body_layers(C1, k)
        fig = R.over(R.render(sk, [ts]), R.render(tor, [tb]))
        g = k["gs"]
        tc = R.Xf(R.FIST, k["ca"] - k["br"] - k["fr"], (0.0, 0.0))
        tf = R.Xf(R.ELBOW, k["fr"])
        slide = R.Xf((0.0, 0.0), 0.0, (R.POLE_DIR[0] * g, R.POLE_DIR[1] * g))
        crook_chain = [slide, tc, tf, tb]
        if k.get("smear") and prev is not None and not prev.get("drawn"):
            above_parts.append(smear(L, k, prev))
        if k.get("crook", True):
            above_parts.append(R.render(L["crook"], crook_chain))
        fig_top.append(R.render(L["forearm"], [tf, tb]))
        if k.get("crook", True):
            hook = R.chain_fwd(crook_chain, R.HOOK)
            tl = R.Xf(R.HOOK, k["sw"], (hook[0] - R.HOOK[0], hook[1] - R.HOOK[1]))
            lan_img = R.render(L["lantern_" + k["lamp"]], [tl])
    sil = fig[..., 3] > 0
    for f in fig_top:
        sil |= f[..., 3] > 0
    e = edges(sil) if rim_on else np.zeros_like(sil)
    img = R.over(under, fig)
    for f in above_parts:
        img = R.over(img, f)
    for f in fig_top:
        img = R.over(img, f)
    covered = np.zeros_like(sil)
    for f in above_parts:
        covered |= f[..., 3] > 0
    for f in fig_top:
        covered &= ~(f[..., 3] > 0)
    if lan_img is not None:
        img = R.over(img, lan_img)
        covered |= lan_img[..., 3] > 0
    img[e & ~covered, :3] = RIM
    if k.get("dith", 0.0) > 0:
        th = np.tile(R.BAYER4, (CH // 4 + 1, CW // 4 + 1))[:CH, :CW]
        img[th < k["dith"]] = 0
    return img


def smear(L: dict, k: dict, prev: dict) -> np.ndarray:
    """Run 60's smear (the crook's path between the drawing before and this one), recomputed on this pass's keys."""
    low = k.get("smear") == 2
    core_c, edge_c = (R.RED_SMEAR_CORE, R.RED_SMEAR_EDGE) if low else (R.SMEAR_CORE, R.SMEAR_EDGE)
    sm_img = np.zeros((CH, CW, 4), np.uint8)
    for u in [i / 16.0 for i in range(1, 16)]:
        pk = R.mix(prev, k, u)
        if low and prev.get("head") and k.get("head"):
            pk["head"] = (prev["head"][0] + (k["head"][0] - prev["head"][0]) * u, prev["head"][1] + (k["head"][1] - prev["head"][1]) * u)
            pk = R.resolve(pk, prev["ca"] + (k["ca"] - prev["ca"]) * u)
        byy = pk["by"] + pk.get("sink", 0.0)
        ch = [R.Xf((0.0, 0.0), 0.0, (R.POLE_DIR[0] * pk["gs"], R.POLE_DIR[1] * pk["gs"])), R.Xf(R.FIST, pk["ca"] - pk["br"] - pk["fr"]),
              R.Xf(R.ELBOW, pk["fr"]), R.Xf(HIP, pk["br"], (pk["bx"], byy))]
        sm_img = R.over(sm_img, R.render(L["smear_red" if low else "smear"], ch))
    XX, YY = R.XX, R.YY
    if low:
        keepm = (XX >= OX) & (XX < OX + R.MARK_W) & (YY >= OY + 1 - R.MARK_H) & (YY <= OY)
        sm_img[~keepm] = 0
    m = sm_img[..., 3] > 0
    ring = np.zeros_like(m)
    ring[1:] |= m[:-1]
    ring[:-1] |= m[1:]
    ring[:, 1:] |= m[:, :-1]
    ring[:, :-1] |= m[:, 1:]
    ring &= ~m
    if low:
        ring &= (XX >= OX) & (XX < OX + R.MARK_W) & (YY >= OY + 1 - R.MARK_H) & (YY <= OY)
    sm_img[ring] = (*edge_c, 255)
    sm_img[m, :3] = core_c
    return sm_img


# ---------------------------------------------------------------- the pinned info (Run 60's per tick)
def tick_cells(clip: dict, span: int | None, n_ticks: int) -> list[int]:
    fr = clip["frames"]
    holds = clip.get("holds") or [6] * len(fr)
    out = []
    for t in range(n_ticks):
        if span:
            out.append(fr[min(len(fr) - 1, t * len(fr) // span)])
        else:
            tot = sum(holds)
            tt = t % tot if clip.get("loop") else min(t, tot - 1)
            acc = 0
            for i, h in enumerate(holds):
                acc += h
                if tt < acc:
                    out.append(fr[i])
                    break
    return out


PIN_SPAN = dict(SPANS)


def bake_all(rim_on: bool = True) -> tuple[list[np.ndarray], dict, dict]:
    old_frames, old_meta = R.bake_all()
    L = R.layers()
    # the lead's step on the drawn bodies too (they are whole drawings: the same exact map)
    for nm in ("drawn_kneel", "drawn_plea", "drawn_fallen"):
        L[nm] = R.big(gown_step(_small(L[nm])))
    C1 = cells_1x()
    C = poses()
    for nm in R.P2_CLIPS:
        c = C[nm]
        C[nm + "_p2"] = dict(c, frames=[dict(k, lamp="red" if k.get("lamp", "off") == "off" else k["lamp"]) for k in c["frames"]])
    frames: list[np.ndarray] = []
    clips: dict = {}
    infos: list[dict] = []
    for nm, c in C.items():
        idx = []
        base = nm[:-3] if nm.endswith("_p2") else nm
        prev = C[R.LEAD_IN[base]]["frames"][-1] if base in R.LEAD_IN else None
        for k in c["frames"]:
            img = frame(L, C1, k, prev, rim_on)
            prev = k
            idx.append(len(frames))
            frames.append(img)
            infos.append({})
        clips[nm] = {"frames": idx, "holds": c.get("holds", []), "loop": bool(c.get("loop", False))}
    # info: per drawing, Run 60's info at the drawing's first tick (the hurtbox and the lantern point B reads); a clip Run 60 lacked keeps its own
    for nm, c in clips.items():
        base = nm[:-3] if nm.endswith("_p2") else nm
        oc = old_meta["clips"].get(nm)
        span = PIN_SPAN.get(base)
        tk = ticks_of(len(c["frames"]), span, c["holds"] or None)
        n_t = span or sum(c["holds"] or [6] * len(c["frames"]))
        if oc is None:
            continue
        old_cells = tick_cells(oc, span, max(n_t, 1))
        for i, cell in enumerate(c["frames"]):
            t0 = tk[i][0] if tk[i] else 0
            infos[cell] = dict(old_meta["info"][old_cells[min(t0, len(old_cells) - 1)]])
    for i, inf in enumerate(infos):
        if not inf:
            img = frames[i]
            ys, xs = np.nonzero(img[..., 3])
            infos[i] = {"body": [int(xs.min()) - OX, int(ys.min()) - OY, int(xs.max() - xs.min() + 1), int(ys.max() - ys.min() + 1)], "lantern": None}
    meta = {"cell": [CW, CH], "anchor": [OX, OY], "cols": R.COLS, "clips": clips, "info": infos}
    return frames, meta, old_meta


def _small(big_layer: np.ndarray) -> np.ndarray:
    """A big (8x) layer back to its 1x cell (every 8th sample: the layer is an exact Scale2x^3 of a 1x cell)."""
    return R.bake52.unpack(big_layer[4::8, 4::8].copy())


def main() -> None:
    opt = {a[2:].split("=")[0]: (a.split("=", 1)[1] if "=" in a else "1") for a in sys.argv[1:] if a.startswith("--")}
    out = ROOT / opt.get("out", "proofs/r62/h/rig")
    frames, meta, _ = bake_all(rim_on="norim" not in opt)
    R.contact(frames, meta, out)
    print("drawings", len(frames), "clips", {k: len(v["frames"]) for k, v in meta["clips"].items()})
    if "export" in opt:
        R.ASSETS.mkdir(parents=True, exist_ok=True)
        R.sheet(frames).save(R.ASSETS / "headmaster.png")
        (R.ASSETS / "headmaster.json").write_text(json.dumps(meta, indent=1))
        print("exported", R.ASSETS / "headmaster.png")


if __name__ == "__main__":
    main()
