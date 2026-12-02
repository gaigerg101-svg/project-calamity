"""Run 60 lane D: the Headmaster on the rig (X2; the pinned method, docs/goal55/ANIM_BAKEOFF.md (ii): drawn RIGID parts cut once, posed by eased
curves, baked offline by RotSprite (Scale2x x3 = 8x, nearest sampling at each output pixel's centre), alpha 0/255, the drawings' own colours).

Parts (tools/r60d/parts60.py, all mirrored here to face RIGHT, the game's convention: flip_h only):
  body    look A seed 6015 without crook / lantern / fist (the stole two value steps down); pivot = his hip; the walk swaps its hem (batch P4)
  forearm 6015's near sleeve end + fist, pivot = the elbow, parent = body
  crook   look B seed 6025's curled wooden crook, held at the fist's grip; `gs` slides it through the fist (px along the pole), parent = forearm
  lantern 6015's caged lantern, hung from the crook's curl, swings about its hook (an absolute angle: a pendulum that lags)
  drawn bodies (batch P1-P3, in context): kneel 6101, plea 6111, fallen 6121: whole drawings, used by the kneel / plea / death poses
Poses and spans: B's contract (docs/goal60/ITER_D.md; B's fight code calls set_pose(pose, t, span)): stand 4 loop, walk 6 loop, raise 6,
strike 3 (smear), slam 3 (smear), sweep_rec 5, cast 5 / cast_red 5 (the same drawings, the lantern gold / crimson), release 3 / release_red 3,
cast_rec 5, blink 4, kneel 6, parried 6, hurt 2, plea 2 loop, death 5.
python tools/r60d/rig60.py [--out=proofs/r60/d/rig] [--export]
  --export writes assets/bosses/r59/headmaster.png (the sheet) + headmaster.json (cells, anchor, clips, per drawing: the body box and the lantern)"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r52e"))
import bake52  # noqa: E402

P = ROOT / "tools/r60d/src/parts"
BATCH = ROOT / "tools/r60d/src/batches"
ASSETS = ROOT / "assets/bosses/r59"
CW, CH = 208, 168
OX, OY = 72, 164  # the origin (his feet, bottom-centre) inside every cell
COLS = 12

# geometry measured on the parts (facing LEFT as drawn); mirrored below
BODY_W = 44
FEET_X_L = 24  # the hem's feet centre (row 79: x 16..32)
ELBOW_L = (17.0, 32.0)
GRIP_FIST_L = (11.5, 31.0)
CROOK_W = 55
GRIP_CROOK_L = (15.0, 37.0)
HOOK_CROOK_L = (4.5, 12.0)
POLE_TOP_L = (13.5, 2.0)
POLE_BOT_L = (17.5, 81.0)
LANT_HOOK = (4.5, 0.0)
HIP_L = (24.0, 52.0)

UNLIT = {(0xE9, 0xE7, 0xDA): (0x6A, 0x64, 0x78), (0xB5, 0xB4, 0xD0): (0x4A, 0x4E, 0x5C), (0xBF, 0xA9, 0xA2): (0x5A, 0x54, 0x66)}
GOLD = {(0xE9, 0xE7, 0xDA): (0xFF, 0xF0, 0x8A), (0xB5, 0xB4, 0xD0): (0xFF, 0xC9, 0x34), (0xBF, 0xA9, 0xA2): (0xFF, 0xC9, 0x34)}
RED = {(0xE9, 0xE7, 0xDA): (0xFF, 0x4F, 0x88), (0xB5, 0xB4, 0xD0): (0xC0, 0x2A, 0x5A), (0xBF, 0xA9, 0xA2): (0xC0, 0x2A, 0x5A)}
SMEAR_CORE = (0x6E, 0x66, 0x88)  # the slam's smear: muted violet, darker than any crimson (the lead 01:37: nothing pale and large out-shines the danger)
SMEAR_EDGE = (0x40, 0x3A, 0x52)
RED_SMEAR_CORE = (0xC0, 0x2A, 0x5A)  # the reap's smear IS the danger: crimson-magenta (WarnedShot RED_MID), its rim RED_HOT, only inside the mark
RED_SMEAR_EDGE = (0xFF, 0x4F, 0x88)
MARK_W, MARK_H = 110, 32  # B's crook_sweep mark: 110 x 32 on the floor ahead of his feet


def mir(p: tuple[float, float], w: int) -> tuple[float, float]:
    return (w - 1 - p[0], p[1])


def load(p: Path, flip: bool = True) -> np.ndarray:
    im = Image.open(p).convert("RGBA")
    if flip:
        im = im.transpose(Image.FLIP_LEFT_RIGHT)
    a = np.array(im)
    a[..., 3] = np.where(a[..., 3] > 0, 255, 0)
    return a


def place(a: np.ndarray, at: tuple[int, int]) -> np.ndarray:
    """A part image placed on an empty cell with its top-left at `at`."""
    c = np.zeros((CH, CW, 4), np.uint8)
    h, w = a.shape[:2]
    x0, y0 = at
    xs0, ys0 = max(0, -x0), max(0, -y0)
    xs1, ys1 = min(w, CW - x0), min(h, CH - y0)
    c[y0 + ys0:y0 + ys1, x0 + xs0:x0 + xs1] = a[ys0:ys1, xs0:xs1]
    return c


def big(cell: np.ndarray) -> np.ndarray:
    u = bake52.pack(cell)
    for _ in range(3):
        u = bake52.scale2x(u)
    return u


def recolour(a: np.ndarray, table: dict, from_row: int = 6) -> np.ndarray:
    out = a.copy()
    for src, dst in table.items():
        m = np.all(a[..., :3] == np.array(src, np.uint8), axis=-1) & (a[..., 3] > 0)
        m[:from_row] = False
        out[m, :3] = dst
    return out


# ---------------------------------------------------------------- the rest frame (every part on its own full cell, facing right)
BODY_AT = (OX - int(mir((FEET_X_L, 0), BODY_W)[0]), OY - 79)


def cell_pt(p_l: tuple[float, float], w: int, at: tuple[int, int]) -> tuple[float, float]:
    m = mir(p_l, w)
    return (m[0] + at[0], m[1] + at[1])


ELBOW = cell_pt(ELBOW_L, BODY_W, BODY_AT)
FIST = cell_pt(GRIP_FIST_L, BODY_W, BODY_AT)
HIP = cell_pt(HIP_L, BODY_W, BODY_AT)
_gc = mir(GRIP_CROOK_L, CROOK_W)
CROOK_AT = (int(round(FIST[0] - _gc[0])), int(round(FIST[1] - _gc[1])))
HOOK = cell_pt(HOOK_CROOK_L, CROOK_W, CROOK_AT)
_pt = cell_pt(POLE_TOP_L, CROOK_W, CROOK_AT)
_pb = cell_pt(POLE_BOT_L, CROOK_W, CROOK_AT)
POLE_DIR = ((_pt[0] - _pb[0]) / math.dist(_pt, _pb), (_pt[1] - _pb[1]) / math.dist(_pt, _pb))  # unit, bottom -> top
LANT_AT = (int(round(HOOK[0] - (8 - LANT_HOOK[0]))), int(round(HOOK[1])))  # the lantern mirrored: its hook column 8 - 4.5


def rot(p: tuple[float, float], piv: tuple[float, float], deg: float) -> tuple[float, float]:
    r = math.radians(deg)
    c, s = math.cos(r), math.sin(r)
    dx, dy = p[0] - piv[0], p[1] - piv[1]
    return (piv[0] + dx * c - dy * s, piv[1] + dx * s + dy * c)


class Xf:
    """rotate about `piv` by `deg`, then translate by `d` (cell px, y down; + deg = clockwise = a top tips forward when facing right)."""

    def __init__(self, piv: tuple[float, float], deg: float, d: tuple[float, float] = (0.0, 0.0)) -> None:
        self.piv, self.deg, self.d = piv, deg, d

    def fwd(self, p: tuple[float, float]) -> tuple[float, float]:
        q = rot(p, self.piv, self.deg)
        return (q[0] + self.d[0], q[1] + self.d[1])

    def inv_arrays(self, x: np.ndarray, y: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
        x = x - self.d[0] - self.piv[0]
        y = y - self.d[1] - self.piv[1]
        r = math.radians(-self.deg)
        c, s = math.cos(r), math.sin(r)
        return self.piv[0] + x * c - y * s, self.piv[1] + x * s + y * c


def chain_fwd(chain: list[Xf], p: tuple[float, float]) -> tuple[float, float]:
    for t in chain:  # innermost first
        p = t.fwd(p)
    return p


YY, XX = np.mgrid[0:CH, 0:CW]


def render(layer_big: np.ndarray, chain: list[Xf]) -> np.ndarray:
    """RotSprite: every output pixel's centre mapped back through the chain (outermost first) into the 8x layer, nearest sample."""
    x = XX + 0.5
    y = YY + 0.5
    for t in reversed(chain):
        x, y = t.inv_arrays(x, y)
    bx = np.floor(x * 8).astype(int)
    by = np.floor(y * 8).astype(int)
    ok = (bx >= 0) & (by >= 0) & (bx < CW * 8) & (by < CH * 8)
    out = np.zeros((CH, CW), np.uint32)
    out[ok] = layer_big[by[ok], bx[ok]]
    return bake52.unpack(out)


def over(dst: np.ndarray, src: np.ndarray) -> np.ndarray:
    m = src[..., 3] > 0
    dst = dst.copy()
    dst[m] = src[m]
    return dst


# ---------------------------------------------------------------- layers
def stole_step(a: np.ndarray) -> np.ndarray:
    """The lead 02:22: the stole one more value step down on its lit side (the pale, unsaturated pixels x 0.86), on every body drawing."""
    out = a.copy()
    rgb = a[..., :3].astype(float)
    v = rgb.mean(axis=2)
    sat = rgb.max(axis=2) - rgb.min(axis=2)
    m = (a[..., 3] > 0) & (v > 140) & (sat < 50)
    out[m, :3] = np.clip(rgb[m] * 0.86, 0, 255).astype(np.uint8)
    return out


def layers() -> dict:
    body = place(stole_step(load(P / "body.png")), BODY_AT)
    fore = place(load(P / "forearm.png"), BODY_AT)
    crook = place(load(P / "crook.png"), CROOK_AT)
    lan = load(P / "lantern.png")
    L = {"body": big(body), "forearm": big(fore), "crook": big(crook)}
    for nm, tb in (("off", UNLIT), ("gold", GOLD), ("red", RED)):
        L["lantern_" + nm] = big(place(recolour(lan, tb), LANT_AT))
    # the crook's smear: its upper part (the curl and the pole above the fist) as one flat silhouette, core + edge
    sm = place(load(P / "crook.png"), CROOK_AT)
    yy = np.arange(CH)[:, None].repeat(CW, 1)
    sm[yy > FIST[1] - 30] = 0  # the curl and the pole's top: the smear is an arc band, never a fan
    core = sm.copy()
    core[core[..., 3] > 0, :3] = SMEAR_CORE
    L["smear"] = big(core)
    red = sm.copy()
    red[red[..., 3] > 0, :3] = RED_SMEAR_CORE
    L["smear_red"] = big(red)
    # drawn whole bodies (in context, batch P1-P3): each cut from its canvas's masked box, mirrored, its feet on the origin
    for nm, (b, s, box) in DRAWN.items():
        src = Path(BATCH) / b / f"cand_{s}.png"
        im = Image.open(src).convert("RGBA").crop(box)
        a = np.array(im)
        a[..., 3] = np.where(a[..., 3] > 0, 255, 0)
        a = drop_specks(a)
        im = Image.fromarray(a)
        bb = im.getbbox()
        im = im.crop(bb).transpose(Image.FLIP_LEFT_RIGHT)
        a = stole_step(np.array(im))
        # the feet line: the drawing's lowest row on the origin row; its x: the centre of its lowest 6 rows (the knees / the hem)
        cols = np.nonzero(a[-6:, :, 3].any(axis=0))[0]
        fx = (cols.min() + cols.max()) / 2.0
        at = (int(round(OX - fx + DRAWN_DX.get(nm, 0))), OY - a.shape[0] + 1)
        L["drawn_" + nm] = big(place(a, at))
    # the walk's hems (batch P4, in place on the body's 96x96 canvas: the body's origin at (26, 13) there)
    for s in HEMS:
        im = np.array(Image.open(Path(BATCH) / "P4_hem" / f"cand_{s}.png").convert("RGBA"))[13:13 + 80, 26:26 + 44]
        im[..., 3] = np.where(im[..., 3] > 0, 255, 0)
        im = drop_specks(im)
        hb = Image.fromarray(im).transpose(Image.FLIP_LEFT_RIGHT)
        a = np.array(hb)
        a = stole_step(stole_down(a))
        L[f"hem_{s}"] = big(place(a, BODY_AT))
    return L


def stole_down(a: np.ndarray) -> np.ndarray:
    out = a.copy()
    rgb = a[..., :3].astype(int)
    v = rgb.mean(axis=2)
    sat = rgb.max(axis=2) - rgb.min(axis=2)
    m = (a[..., 3] > 0) & (v > 150) & (sat < 60)
    hi = m & (v > 205)
    out[hi, :3] = (176, 170, 184)
    out[m & ~hi, :3] = (138, 128, 156)
    return out


def drop_specks(a: np.ndarray, n: int = 6) -> np.ndarray:
    from scipy import ndimage
    m = a[..., 3] > 0
    lab, k = ndimage.label(m, structure=np.ones((3, 3)))
    a = a.copy()
    for i in range(1, k + 1):
        if (lab == i).sum() < n:
            a[lab == i] = 0
    return a


DRAWN = {"kneel": ("P1_kneel", 6101, (84, 30, 190, 143)), "plea": ("P2_plea", 6111, (84, 30, 190, 143)),
         "fallen": ("P3_fallen", 6121, (76, 96, 190, 143))}
DRAWN_DX = {"kneel": 6, "plea": 5, "fallen": -6}  # the drawn bodies' backs on the standing robe's back edge (x -19): no sideways pop into the kneel
HEMS = [6131, 6132, 6133]


# ---------------------------------------------------------------- poses
REST = {"bx": 0.0, "by": 0.0, "br": 0.0, "fr": 0.0, "ca": 0.0, "gs": 0.0, "sw": 0.0, "lamp": "off", "smear": 0, "hem": None,
        "drawn": None, "crook": True, "dith": 0.0}


def ease(t: float) -> float:
    return t * t * (3 - 2 * t)


def mix(a: dict, b: dict, t: float) -> dict:
    o = dict(a)
    for k, v in b.items():
        if isinstance(v, float) and isinstance(a.get(k), float):
            o[k] = a[k] + (v - a[k]) * t
        else:
            o[k] = v
    return o


def K(**kw: object) -> dict:
    d = dict(REST)
    for k, v in kw.items():
        d[k] = float(v) if isinstance(v, int) and not isinstance(v, bool) and k not in ("smear",) else v
    return d


# `ca` = the crook's ABSOLUTE angle (0 = upright as drawn, + = its top forward / down); `gs` = px the crook has slid up through the fist
RAISE = K(bx=-3, br=-7, fr=-40, ca=-42, gs=20, sw=10)
RAISE_HOLD = K(bx=-5, br=-10, fr=-46, ca=-58, gs=26, sw=14)
STRIKE_END = K(bx=7, by=1, br=11, fr=30, ca=112, gs=34, sw=-24)
SLAM_END = K(bx=5, by=3, br=12, fr=40, ca=14, gs=-8, sw=-14)
CAST = K(bx=-1, br=-3, fr=-60, ca=4, gs=22, sw=6)
RELEASE = K(bx=3, br=6, fr=-40, ca=34, gs=20, sw=-22)


def seq(keys: list[tuple[float, dict]], ts: list[float]) -> list[dict]:
    out = []
    for t in ts:
        for i in range(len(keys) - 1):
            t0, k0 = keys[i]
            t1, k1 = keys[i + 1]
            if t0 <= t <= t1:
                u = 0.0 if t1 == t0 else (t - t0) / (t1 - t0)
                out.append(mix(k0, k1, ease(u)))
                break
    return out


A0 = math.degrees(math.atan2(POLE_DIR[0], -POLE_DIR[1]))  # the drawn pole's own lean
L_TOP = (_pt[0] - FIST[0]) * POLE_DIR[0] + (_pt[1] - FIST[1]) * POLE_DIR[1]  # fist -> the pole's top along the pole, at rest
L_BOT = -((_pb[0] - FIST[0]) * POLE_DIR[0] + (_pb[1] - FIST[1]) * POLE_DIR[1])


def resolve(k: dict, hint: float) -> dict:
    """A key that names where the crook's HEAD goes (`head` = px from his feet, facing right) gets the crook's angle and slide that put it there."""
    if not k.get("head"):
        return k
    tb = Xf(HIP, k["br"], (k["bx"], k["by"]))
    tf = Xf(ELBOW, k["fr"])
    f = chain_fwd([tf, tb], FIST)
    hx, hy = OX + k["head"][0], OY + k["head"][1]
    vx, vy = hx - f[0], hy - f[1]
    raw = math.degrees(math.atan2(vx, -vy)) - A0
    ca = raw + 360.0 * round((hint - raw) / 360.0)
    gs = min(max(math.hypot(vx, vy) - L_TOP, -10.0), L_BOT - 3.0)
    o = dict(k)
    o["ca"], o["gs"] = ca, gs
    return o


def resolve_all(keys: list[dict], hint: float = 0.0) -> list[dict]:
    out = []
    for k in keys:
        r = resolve(k, hint)
        hint = r["ca"]
        out.append(r)
    return out


def poses() -> dict:
    C: dict[str, dict] = {}
    # stand: breathing (the body 1 px), the lantern a slow sway
    C["stand"] = {"frames": [K(sw=-3), K(sw=0, by=0), K(sw=3, by=-1), K(sw=0, by=-1)], "holds": [10, 10, 10, 10], "loop": True}
    # walk: 6 drawings, the hem's three drawings in order, the crook swung like a walking staff, a 1 px bob
    walk = []
    for i in range(6):
        ph = i / 6.0
        walk.append(K(by=-1.0 if i % 3 == 1 else 0.0, ca=8.0 * math.sin(ph * 2 * math.pi), sw=-8.0 * math.sin(ph * 2 * math.pi + 0.8),
                      fr=4.0 * math.sin(ph * 2 * math.pi), hem=HEMS[[0, 2, 1, 0, 2, 1][i]]))
    C["walk"] = {"frames": walk, "holds": [6] * 6, "loop": True}
    # raise: the crook slides up through the fist and goes back over his shoulder, he leans back (slow in, the last drawing an anticipation)
    C["raise"] = {"frames": seq([(0, K()), (0.7, RAISE), (1.0, RAISE_HOLD)],
                                [0.12, 0.3, 0.5, 0.7, 0.85, 1.0]), "loop": False}
    for i, sw in enumerate([4.0, 10.0, 16.0, 6.0, 20.0, 12.0]):
        C["raise"]["frames"][i]["sw"] = sw
    # strike: the low sweep forward, smears on the first two drawings
    sk = seq([(0, C["raise"]["frames"][-1]), (1.0, STRIKE_END)], [0.45, 0.85, 1.0])
    sk[0]["smear"], sk[1]["smear"] = 1, 1
    C["strike"] = {"frames": sk, "loop": False}
    sl = seq([(0, C["raise"]["frames"][-1]), (1.0, SLAM_END)], [0.5, 0.88, 1.0])
    sl[0]["smear"], sl[1]["smear"] = 1, 1
    C["slam"] = {"frames": sl, "loop": False}
    C["slam_rec"] = {"frames": seq([(0, SLAM_END), (1.0, K())], [0.15, 0.35, 0.55, 0.75, 0.92]), "loop": False}
    # crook_sweep (the lead 01:37: the drawing must say the answer: a LOW sweep, jump it): REAP = the crook pulled back low behind his hip, the body
    # coiled, the head and the lantern moving in every drawing to the strike; REAP_STRIKE = the head travels along the floor through B's 110 x 32
    # mark, its smear crimson and inside the mark; sweep_rec lifts it forward to rest (never back under the floor).
    reap = [K(ca=-25, gs=6, br=-2, fr=-6, sw=6), K(ca=-55, gs=16, br=-1, fr=4, bx=-1, sw=14), K(ca=-85, gs=26, br=1, fr=10, bx=-2, sw=22),
            K(ca=-104, gs=33, br=3, fr=14, bx=-2, sw=30), K(head=(-68, -22), br=4, fr=16, bx=-3, sw=36), K(head=(-73, -21), br=5, fr=17, bx=-3, sw=24),
            K(head=(-78, -20), br=6, fr=18, bx=-4, sw=34)]
    C["reap"] = {"frames": resolve_all(reap), "loop": False}
    rs = [K(head=(15, -12), br=8, fr=22, bx=2, sw=60, smear=2), K(head=(62, -12), br=11, fr=28, bx=6, sw=70, smear=2),
          K(head=(94, -14), br=12, fr=30, bx=7, sw=40, smear=2)]
    C["reap_strike"] = {"frames": resolve_all(rs, C["reap"]["frames"][-1]["ca"]), "loop": False}
    end = dict(C["reap_strike"]["frames"][-1])
    end.pop("head", None)
    # the recovery (the lead + B, 03:53: the old one swung the head forward-up THROUGH the hero with no live mark: a second hit to the eye): the
    # crook's head comes UP and BACK toward him along a short path (never past the mark's far end), the body settling, then rest
    # (04:30, filmed in the merged build: the head still crossed the hero's body on its way back at hero height) the head lifts UP first, over
    # a hero standing in the mark (his top is ~50 px above the floor), then back to him
    rec = [K(head=(84, -58), bx=6, br=9, fr=22, sw=34), K(head=(60, -80), bx=4, br=6, fr=14, sw=20),
           K(head=(38, -90), bx=2, br=3, fr=8, sw=6), K(head=(22, -88), bx=1, br=1, fr=3, sw=-4)]
    rec = resolve_all(rec, end["ca"])
    rest = K(ca=-360.0)
    C["sweep_rec"] = {"frames": rec + [rest], "loop": False}
    # cast: the lantern lifted high (lit from the second drawing), it swings as it rises
    for nm, lamp in (("cast", "gold"), ("cast_red", "red")):
        fr = seq([(0, K()), (1.0, CAST)], [0.15, 0.35, 0.6, 0.85, 1.0])
        for i, f in enumerate(fr):
            f["lamp"] = "off" if i == 0 else lamp
            f["sw"] = [6.0, 14.0, 8.0, -4.0, 2.0][i]
        C[nm] = {"frames": fr, "loop": False}
    for nm, lamp in (("release", "gold"), ("release_red", "red")):
        fr = seq([(0, CAST), (1.0, RELEASE)], [0.4, 0.8, 1.0])
        for i, f in enumerate(fr):
            f["lamp"] = lamp
            f["sw"] = [-14.0, -24.0, -10.0][i]
        C[nm] = {"frames": fr, "loop": False}
    rec = seq([(0, RELEASE), (1.0, K())], [0.15, 0.35, 0.55, 0.75, 0.92])
    for i, f in enumerate(rec):
        f["sw"] = [12.0, 16.0, 6.0, -4.0, 0.0][i]
    C["cast_rec"] = {"frames": rec, "loop": False}
    # hurt / parried: a recoil back, the crook tipping back; parried holds longer and recovers
    C["hurt"] = {"frames": [K(bx=-3, br=-7, fr=-8, ca=-14, sw=16), K(bx=-1, br=-3, ca=-6, sw=8)], "holds": [6, 6], "loop": False}
    C["parried"] = {"frames": seq([(0, K()), (0.25, K(bx=-6, by=1, br=-14, fr=-20, ca=-40, sw=22)), (0.6, K(bx=-5, by=2, br=-10, fr=10, ca=-18, sw=-10)),
                                   (1.0, K())], [0.12, 0.25, 0.42, 0.6, 0.8, 0.95]), "loop": False}
    # blink: an ordered dither takes him out of sight (B plays it reversed to bring him back)
    C["blink"] = {"frames": [K(dith=0.25), K(dith=0.5), K(dith=0.75), K(dith=0.97)], "loop": False}
    # kneel (the 50 % beat): down to the drawn kneel and up again; the crook leans on his shoulder while he kneels
    lean = K(bx=2, by=2, br=9, fr=14, ca=10)
    kn = K(drawn="kneel", crook=False)
    C["kneel"] = {"frames": [mix(K(), lean, 0.5), lean, kn, kn, lean, mix(K(), lean, 0.4)], "loop": False}
    C["plea"] = {"frames": [K(drawn="plea", crook=False), K(drawn="plea", crook=False, by=1)], "holds": [12, 12], "loop": True}
    C["death"] = {"frames": [K(drawn="kneel", crook=False), K(drawn="kneel", crook=False, br=12, by=1), K(drawn="kneel", crook=False, br=28, by=4, bx=4),
                             K(drawn="fallen", crook=False), K(drawn="fallen", crook=False)], "loop": False}
    return C


BAYER4 = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0


def frame(L: dict, k: dict, prev: dict | None) -> tuple[np.ndarray, dict]:
    info: dict = {}
    if k.get("drawn"):
        tb = Xf(HIP, k["br"], (k["bx"], k["by"]))
        img = render(L["drawn_" + k["drawn"]], [tb])
        ys, xs = np.nonzero(img[..., 3])
        info["body"] = [int(xs.min()) - OX, int(ys.min()) - OY, int(xs.max() - xs.min() + 1), int(ys.max() - ys.min() + 1)]
        info["lantern"] = None
        return img, info
    tb = Xf(HIP, k["br"], (k["bx"], k["by"]))
    tf = Xf(ELBOW, k["fr"])
    g = k["gs"]
    tc = Xf(FIST, k["ca"] - k["br"] - k["fr"], (0.0, 0.0))
    slide = Xf((0.0, 0.0), 0.0, (POLE_DIR[0] * g, POLE_DIR[1] * g))
    body_layer = L["hem_%d" % k["hem"]] if k.get("hem") else L["body"]
    img = render(body_layer, [tb])
    ys, xs = np.nonzero(img[..., 3])
    info["body"] = [int(xs.min()) - OX, int(ys.min()) - OY, int(xs.max() - xs.min() + 1), int(ys.max() - ys.min() + 1)]
    crook_chain = [slide, tc, tf, tb]
    if k.get("smear") and prev is not None and not prev.get("drawn"):
        low = k.get("smear") == 2
        core_c, edge_c = (RED_SMEAR_CORE, RED_SMEAR_EDGE) if low else (SMEAR_CORE, SMEAR_EDGE)
        sm_img = np.zeros_like(img)
        for u in [i / 16.0 for i in range(1, 16)]:
            pk = mix(prev, k, u)
            if low and prev.get("head") and k.get("head"):  # the head's path along the floor, not the angle's (never under the floor)
                pk["head"] = (prev["head"][0] + (k["head"][0] - prev["head"][0]) * u, prev["head"][1] + (k["head"][1] - prev["head"][1]) * u)
                pk = resolve(pk, prev["ca"] + (k["ca"] - prev["ca"]) * u)
            ch = [Xf((0.0, 0.0), 0.0, (POLE_DIR[0] * pk["gs"], POLE_DIR[1] * pk["gs"])), Xf(FIST, pk["ca"] - pk["br"] - pk["fr"]), Xf(ELBOW, pk["fr"]),
                  Xf(HIP, pk["br"], (pk["bx"], pk["by"]))]
            sm_img = over(sm_img, render(L["smear_red" if low else "smear"], ch))
        if low:  # only inside B's mark: x 0..110 ahead of his feet, 0..32 over the floor
            keep = (XX >= OX) & (XX < OX + MARK_W) & (YY >= OY + 1 - MARK_H) & (YY <= OY)
            sm_img[~keep] = 0
        img = over(img, sm_img)
        # the smear's edge: one ring outside it
        m = img[..., 3] > 0
        sm = np.all(img[..., :3] == np.array(core_c, np.uint8), axis=-1) & m
        ring = np.zeros_like(sm)
        ring[1:] |= sm[:-1]
        ring[:-1] |= sm[1:]
        ring[:, 1:] |= sm[:, :-1]
        ring[:, :-1] |= sm[:, 1:]
        ring &= ~m
        if low:
            ring &= (XX >= OX) & (XX < OX + MARK_W) & (YY >= OY + 1 - MARK_H) & (YY <= OY)
        img[ring] = (*edge_c, 255)
    if k.get("crook", True):
        img = over(img, render(L["crook"], crook_chain))
    img = over(img, render(L["forearm"], [tf, tb]))
    hook = chain_fwd(crook_chain, HOOK)
    if k.get("crook", True):
        tl = Xf(HOOK, k["sw"], (hook[0] - HOOK[0], hook[1] - HOOK[1]))
        img = over(img, render(L["lantern_" + k["lamp"]], [tl]))
        lc = tl.fwd((HOOK[0], HOOK[1] + 11.0))
        info["lantern"] = [round(lc[0] - OX, 1), round(lc[1] - OY, 1)]
    if k.get("dith", 0.0) > 0:
        th = np.tile(BAYER4, (CH // 4 + 1, CW // 4 + 1))[:CH, :CW]
        img[th < k["dith"]] = 0
    return img, info


P2_CLIPS = ["stand", "walk", "raise", "strike", "slam", "slam_rec", "reap", "reap_strike", "sweep_rec", "cast_rec", "hurt", "parried", "blink", "kneel"]
LEAD_IN = {"strike": "raise", "slam": "raise", "slam_rec": "slam", "reap_strike": "reap", "sweep_rec": "reap_strike", "release": "cast",
           "release_red": "cast_red", "cast_rec": "release_red"}


def bake_all() -> tuple[list[np.ndarray], dict]:
    L = layers()
    C = poses()
    # phase 2: the lantern stays crimson (the lead, 00:59): every clip whose lantern is unlit gets a "_p2" twin with it crimson
    for nm in P2_CLIPS:
        c = C[nm]
        C[nm + "_p2"] = dict(c, frames=[dict(k, lamp="red" if k.get("lamp", "off") == "off" else k["lamp"]) for k in c["frames"]])
    frames: list[np.ndarray] = []
    clips: dict = {}
    infos: list[dict] = []
    for nm, c in C.items():
        idx = []
        base = nm[:-3] if nm.endswith("_p2") else nm
        prev = C[LEAD_IN[base]]["frames"][-1] if base in LEAD_IN else None  # the smear starts from the drawing before the clip
        for k in c["frames"]:
            img, info = frame(L, k, prev)
            prev = k
            idx.append(len(frames))
            frames.append(img)
            infos.append(info)
        clips[nm] = {"frames": idx, "holds": c.get("holds", []), "loop": bool(c.get("loop", False))}
    meta = {"cell": [CW, CH], "anchor": [OX, OY], "cols": COLS, "clips": clips, "info": infos}
    return frames, meta


def sheet(frames: list[np.ndarray]) -> Image.Image:
    rows = (len(frames) + COLS - 1) // COLS
    s = np.zeros((rows * CH, COLS * CW, 4), np.uint8)
    for i, f in enumerate(frames):
        r, c = divmod(i, COLS)
        s[r * CH:(r + 1) * CH, c * CW:(c + 1) * CW] = f
    return Image.fromarray(s)


def contact(frames: list[np.ndarray], meta: dict, out: Path) -> None:
    """Every clip on one row at 1x (and 3x), the drawings cropped to the moving area, on the hall's dark."""
    out.mkdir(parents=True, exist_ok=True)
    x0, x1, y0 = 8, CW - 40, 8
    rows = []
    for nm, c in meta["clips"].items():
        ims = [frames[i][y0:, x0:x1] for i in c["frames"]]
        w = sum(i.shape[1] for i in ims) + 2 * len(ims)
        r = np.zeros((CH - y0, w, 4), np.uint8)
        r[...] = (30, 26, 40, 255)
        x = 0
        for i in ims:
            m = i[..., 3] > 0
            r[:, x:x + i.shape[1]][m] = i[m]
            x += i.shape[1] + 2
        rows.append((nm, r))
    W = max(r.shape[1] for _, r in rows)
    H = sum(r.shape[0] + 2 for _, r in rows)
    g = np.zeros((H, W, 4), np.uint8)
    g[...] = (18, 16, 26, 255)
    y = 0
    for _, r in rows:
        g[y:y + r.shape[0], :r.shape[1]] = r
        y += r.shape[0] + 2
    im = Image.fromarray(g)
    im.save(out / "rig_all_1x.png")
    im.resize((im.width * 2, im.height * 2), Image.NEAREST).save(out / "rig_all_2x.png")
    for nm, r in rows:
        Image.fromarray(r).resize((r.shape[1] * 3, r.shape[0] * 3), Image.NEAREST).save(out / f"clip_{nm}_3x.png")


def main() -> None:
    opt = {a[2:].split("=")[0]: (a.split("=", 1)[1] if "=" in a else "1") for a in sys.argv[1:] if a.startswith("--")}
    out = ROOT / opt.get("out", "proofs/r60/d/rig")
    frames, meta = bake_all()
    contact(frames, meta, out)
    print("drawings", len(frames), "clips", {k: len(v["frames"]) for k, v in meta["clips"].items()})
    print("stand body box", meta["info"][meta["clips"]["stand"]["frames"][0]]["body"], "lantern", meta["info"][0]["lantern"])
    if "export" in opt:
        ASSETS.mkdir(parents=True, exist_ok=True)
        sheet(frames).save(ASSETS / "headmaster.png")
        (ASSETS / "headmaster.json").write_text(json.dumps(meta, indent=1))
        print("exported", ASSETS / "headmaster.png")


if __name__ == "__main__":
    main()
