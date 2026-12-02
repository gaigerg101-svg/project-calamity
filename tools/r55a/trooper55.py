"""Run 55 lane A: the Wasteland Trooper on a rig (Run 52's way: parts cut from its ONE approved drawing, the R43 idle drawing 0), its lunge as its own
tell / strike / recovery (ANSWERS 5) at the data's ticks (data/enemies/wl_trooper.json lunge: tell 36 / active 12 / recover 54, unchanged).
python tools/r55a/trooper55.py [--write] [--method=i|ii|iii]
  lunge_tell_r55    7 drawings = 36: it rises a little and tips the blade up (the other way first), then draws back and sinks, the rifle pulled to the hip,
                    a coiled freeze, a 1 px tremble (the tail loops from drawing 5 when a teach room's first coil is 48)
  lunge_attack_r55  3 drawings = 12: the launch (smear), the full extension (smear), the extension as it travels
  lunge_recover_r55 10 holds = 54: the deep lunge strains (two drawings traded every 6 ticks for 30 = the punish window), then it pulls the rifle back,
                    rises, steps back, settles to the guard
The parts: head, body (torso, pack, the rear arm, the stock), rifle (the fore end, the front hand, the bayonet), skirt (the greatcoat below the
waist), the two boots (planted). Method ii swaps the boots for drawn shin + boot parts (tools/r55a/parts/); iii swaps one drawn extreme in.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "tools" / "r45m"))
sys.path.insert(0, str(ROOT / "tools" / "r52e"))
sys.path.insert(0, str(ROOT / "tools" / "r54e"))
sys.path.insert(0, str(HERE))
import clipkit as ck  # noqa: E402
import bake55  # noqa: E402
import still55  # noqa: E402

SHIP = ROOT / "assets/enemies/wl_trooper_r43"
SRC = HERE / "src" / "trooper_idle.png"
PROOF = ROOT / "proofs/r55/a/trooper"
CELL = (88, 74)
ANCHOR = (42, 70)
STEEL_HI = (0xf4, 0xee, 0xe0)
STEEL = (0xa8, 0x94, 0x9c)
NL = chr(10)

PARTS = [
    {"name": "skirt", "poly": [[23, 52.5], [47, 52.5], [47, 62.5], [23, 62.5]], "colours": "any", "pivot": [35, 53], "parent": None, "z": 0},
    {"name": "bfoot", "poly": [[21, 62.5], [35, 62.5], [35, 68], [21, 68]], "colours": "any", "pivot": [28, 63], "parent": None, "z": 1},
    {"name": "ffoot", "poly": [[35.5, 62.5], [49, 62.5], [49, 68], [35.5, 68]], "colours": "any", "pivot": [41, 63], "parent": None, "z": 1},
    {"name": "head", "poly": [[34.5, 32], [47, 32], [47, 41.5], [34.5, 41.5]], "colours": "any", "pivot": [38.5, 41.5], "parent": "body", "z": 3},
    {"name": "rifle", "keep_cols": 5, "poly": [[42.5, 41.5], [68, 41.5], [68, 48.5], [42.5, 48.5]], "colours": "any", "pivot": [44, 45], "parent": "body", "z": 4},
    {"name": "body", "poly": None, "pivot": [35, 53], "parent": None, "z": 2},
]


def fr(body=(0, 0, 0), head=0, rifle=(0, 0, 0), skirt=(0, 0, 0), bf=(0, 0, 0), ff=(0, 0, 0), smear=0) -> dict:
    def t(v):
        return {"rot": v[0], "dx": v[1], "dy": v[2]}
    return {"body": t(body), "head": {"rot": head}, "rifle": t(rifle), "skirt": t(skirt), "bfoot": t(bf), "ffoot": t(ff), "_smear": smear}


GUARD = fr()
TELL = [
    fr(body=(-2, 0, -1), head=-2, rifle=(-5, 0, 0)),                                                     # 0 the other way first: up, blade tipped up
    fr(body=(-4, -1, 0), head=-3, rifle=(-2, -2, 0), skirt=(1, -1, 0), bf=(0, -1, 0)),                  # 1 drawing back
    fr(body=(-7, -2, 1), head=-4, rifle=(2, -4, 1), skirt=(2, -1, 1), bf=(0, -1, 0)),                   # 2 sinking
    fr(body=(-9, -3, 2), head=-4, rifle=(4, -5, 1), skirt=(3, -2, 1), bf=(0, -2, 0), ff=(0, -1, 0)),    # 3
    fr(body=(-10, -4, 3), head=-3, rifle=(6, -6, 2), skirt=(3, -2, 2), bf=(0, -2, 0), ff=(0, -1, 0)),   # 4 the blade levelled low at the hip
    fr(body=(-11, -4, 3), head=-2, rifle=(7, -6, 2), skirt=(3, -2, 2), bf=(0, -2, 0), ff=(0, -1, 0)),   # 5 the coiled freeze
    fr(body=(-11, -4, 4), head=-2, rifle=(7, -7, 3), skirt=(3, -2, 2), bf=(0, -2, 0), ff=(0, -1, 0)),   # 6 a 1 px tremble
]
TELL_H = [3, 5, 5, 5, 5, 6, 7]  # 36; the tail (5, 6) loops when a first coil runs longer (48)
STRIKE = [
    fr(body=(8, 4, 1), head=4, rifle=(-2, 3, 0), skirt=(-3, 3, 0), bf=(0, -2, 0), ff=(0, 4, 0), smear=1),    # 0 the launch
    fr(body=(13, 6, 2), head=6, rifle=(-3, 4, 0), skirt=(-6, 4, 1), bf=(0, -3, 0), ff=(0, 7, 0), smear=2),  # 1 full extension
    fr(body=(12, 6, 2), head=6, rifle=(-2, 4, 0), skirt=(-6, 4, 1), bf=(0, -3, 0), ff=(0, 7, 0)),            # 2 the extension as it travels
]
STRIKE_H = [2, 3, 7]  # 12
STRAIN_A = STRIKE[2]
STRAIN_B = fr(body=(11, 6, 3), head=5, rifle=(-1, 4, 1), skirt=(-6, 4, 1), bf=(0, -3, 0), ff=(0, 7, 0))
RECOVER = [
    STRAIN_A, STRAIN_B, STRAIN_A, STRAIN_B, STRAIN_A,                                                 # the deep lunge held: the punish window
    fr(body=(7, 4, 2), head=3, rifle=(2, 2, 1), skirt=(-4, 3, 1), bf=(0, -2, 0), ff=(0, 5, 0)),     # it pulls the rifle back
    fr(body=(2, 2, 1), head=1, rifle=(3, 1, 1), skirt=(-2, 2, 1), bf=(0, -1, 0), ff=(0, 3, 0)),      # rising
    fr(body=(-3, 0, 1), head=-2, rifle=(1, 0, 0), skirt=(0, 1, 0), ff=(0, 1, 0)),                    # a step back, over-settling
    fr(body=(-1, 0, 0), head=-1),                                                                     # settle
    GUARD,
]
RECOVER_H = [6, 6, 6, 6, 6, 4, 4, 4, 4, 8]  # 54


def rig(frames: list[dict], parts: list[dict] | None = None) -> dict:
    return {"source": str(SRC.relative_to(ROOT)).replace("\\", "/"), "keep_source_colours": True, "ground": 66,
            "parts": parts or PARTS, "frames": frames}


def ensure_src() -> None:
    if not SRC.exists():
        SRC.parent.mkdir(parents=True, exist_ok=True)
        Image.open(SHIP / "wl_trooper_r43.png").convert("RGBA").crop((0, 0, CELL[0], CELL[1])).save(SRC)


def smear(im: Image.Image, prev_tip: tuple[int, int] | None, level: int) -> Image.Image:
    """A 2-row steel streak behind the bayonet tip (the strike's smear), pale, never crimson or gold; drawn UNDER the body."""
    f = ck.Frame(im)
    a = np.array(im)[..., 3] > 0
    ys, xs = np.where(a[36:60, :])
    if len(xs) == 0:
        return im
    tip_x = int(xs.max())
    tip_y = int(ys[xs.argmax()]) + 36
    n = 10 if level == 2 else 6
    for k in range(n):
        x = tip_x - 6 - k
        f.put(x, tip_y, STEEL_HI if k < n // 2 else STEEL, under=True)
        if k < n - 3:  # a solid second row, shorter (a dotted line is a walk fail class)
            f.put(x - 1, tip_y + 1, STEEL, under=True)
    return f.done()


def bake_clip(frames: list[dict], parts: list[dict] | None = None, tag: str = "i") -> tuple[list[Image.Image], list[np.ndarray], list[dict]]:
    res = bake55.bake(rig(frames, parts), PROOF / "work" / tag)
    ims, owns, keys = [], [], []
    for (im, own, key), p in zip(res, frames):
        if p.get("_smear"):
            im = smear(im, None, p["_smear"])
        ims.append(im)
        owns.append(own)
        keys.append(key)
    return ims, owns, keys


def today_as_played() -> list[tuple[str, list[Image.Image], list[int]]]:
    """The R43 sheet as ThrallLancer._frame_index plays it today (tell 36, active 12, recover 54): coil 0-3 every 4 ticks, then 3 / 4 trading every 3;
    the attack asks lunge drawings 5-8 of a 6-drawing row (clamped to 5: the guard drawing); the recovery 7 / 8 (clamped to 5) for 34, 6 (5) for 8, then 0."""
    sheet = Image.open(SHIP / "wl_trooper_r43.png").convert("RGBA")
    j = json.loads((SHIP / "wl_trooper_r43.json").read_text(encoding="utf-8"))

    def row(nm):
        cd = j["clips"][nm]
        return [sheet.crop((i * CELL[0], cd["row"] * CELL[1], (i + 1) * CELL[0], (cd["row"] + 1) * CELL[1])) for i in range(cd["frames"])]
    coil, lunge = row("coil"), row("lunge")
    seq: list[Image.Image] = []
    for f in range(36):
        i = min(3, f // 4) if f < 16 else (3 if f < 36 - 15 or (f // 3) % 2 == 0 else 4)
        seq.append(coil[i])
    for f in range(12):
        seq.append(lunge[min(len(lunge) - 1, 5 + min(3, (f * 4) // 10))])
    for f in range(54):
        if f < 34:
            i = 7 if (f // 6) % 2 == 1 else 8
        elif f < 42:
            i = 6
        else:
            i = 0
        seq.append(lunge[min(len(lunge) - 1, i)])
    return seq


def expand(ims: list[Image.Image], holds: list[int]) -> list[Image.Image]:
    out = []
    for im, h in zip(ims, holds):
        out += [im] * h
    return out


def main() -> None:
    write = "--write" in sys.argv
    ensure_src()
    ck.use_source_colours(SRC)
    t_ims, t_own, t_key = bake_clip(TELL, tag="tell")
    s_ims, s_own, s_key = bake_clip(STRIKE, tag="strike")
    r_ims, r_own, r_key = bake_clip(RECOVER, tag="recover")
    clips = {"lunge_tell_r55": t_ims, "lunge_attack_r55": s_ims, "lunge_recover_r55": r_ims}
    holds = {"lunge_tell_r55": TELL_H, "lunge_attack_r55": STRIKE_H, "lunge_recover_r55": RECOVER_H}
    assert sum(TELL_H) == 36 and sum(STRIKE_H) == 12 and sum(RECOVER_H) == 54
    PROOF.mkdir(parents=True, exist_ok=True)
    ck.contact_sheet(clips, PROOF / "trooper_r55_i_3x.png", PROOF / "trooper_r55_i_sil_3x.png", scale=3, holds=holds)
    allf = t_ims + s_ims + r_ims
    print("still (i):", still55.still(allf, t_own + s_own + r_own, t_key + s_key + r_key, [p["name"] for p in PARTS]))
    if write:
        write_sheet()


OUT = ROOT / "assets/enemies/wl_trooper_r43"


def write_sheet() -> None:
    """Method (ii) (the bake-off's pick): wl_trooper_r43_r55.png + .json beside the R43 sheet, loaded by EnemyArt only while R55Scope.enemy_anim()."""
    sys.path.insert(0, str(ROOT / "tools" / "r52e"))
    from trim import trim_sheet
    ensure_src()
    ck.use_source_colours(SRC)
    P = parts_ii()
    clips = {"lunge_tell_r55": bake_clip(TELL_II, P, "w_tell")[0], "lunge_attack_r55": bake_clip(STRIKE_II, P, "w_strike")[0],
             "lunge_recover_r55": bake_clip(RECOVER_II, P, "w_rec")[0]}
    meta = {"lunge_tell_r55": {"holds": TELL_H, "fps": 10, "loop": False, "raw": True, "loop_from": 5},
            "lunge_attack_r55": {"holds": STRIKE_H, "fps": 10, "loop": False, "raw": True},
            "lunge_recover_r55": {"holds": RECOVER_H, "fps": 10, "loop": False, "raw": True}}
    xclips, xcell, xanchor = trim_sheet(clips, ANCHOR)
    entry = ck.write_extra_sheet(OUT / "wl_trooper_r43_r55.png", xclips, xcell, xanchor, meta)
    entry["_about"] = "Run 55 lane A: tools/r55a/trooper55.py (method ii: the rig on the R43 drawing + drawn shins); loaded by EnemyArt only while R55Scope.enemy_anim() (F2 WORLD > R55 ENEMY ANIM)"
    (OUT / "wl_trooper_r43_r55.json").write_text(json.dumps(entry, indent=1) + NL, encoding="utf-8", newline=NL)
    print("wrote", OUT / "wl_trooper_r43_r55.png", xcell, xanchor)



# ---- method (iv): the rig's poses as skeleton keypoints for animate_with_skeleton_v3 (PixelLab estimate_skeleton on the idle, 23:05) ----
EST = [{"x": 0.4646, "y": 0.5446, "label": "NOSE", "z_index": -2}, {"x": 0.3994, "y": 0.5778, "label": "NECK", "z_index": -2},
       {"x": 0.3404, "y": 0.5649, "label": "RIGHT SHOULDER", "z_index": 0}, {"x": 0.3264, "y": 0.6055, "label": "RIGHT ELBOW", "z_index": 0},
       {"x": 0.4258, "y": 0.6314, "label": "RIGHT ARM", "z_index": 0}, {"x": 0.4584, "y": 0.5908, "label": "LEFT SHOULDER", "z_index": -4},
       {"x": 0.4832, "y": 0.6277, "label": "LEFT ELBOW", "z_index": -4}, {"x": 0.5314, "y": 0.6148, "label": "LEFT ARM", "z_index": -4},
       {"x": 0.3653, "y": 0.7181, "label": "RIGHT HIP", "z_index": -1}, {"x": 0.3389, "y": 0.8104, "label": "RIGHT KNEE", "z_index": -1},
       {"x": 0.3001, "y": 0.8677, "label": "RIGHT LEG", "z_index": -1}, {"x": 0.4211, "y": 0.7163, "label": "LEFT HIP", "z_index": -3},
       {"x": 0.4863, "y": 0.792, "label": "LEFT KNEE", "z_index": -3}, {"x": 0.4879, "y": 0.8695, "label": "LEFT LEG", "z_index": -3},
       {"x": 0.446, "y": 0.528, "label": "RIGHT EYE", "z_index": -1}, {"x": 0.4708, "y": 0.5261, "label": "LEFT EYE", "z_index": -3},
       {"x": 0.4227, "y": 0.5169, "label": "RIGHT EAR", "z_index": 0}, {"x": 0.4506, "y": 0.5132, "label": "LEFT EAR", "z_index": -4}]
JOINT_PART = {"NOSE": "head", "RIGHT EYE": "head", "LEFT EYE": "head", "RIGHT EAR": "head", "LEFT EAR": "head", "NECK": "body",
              "RIGHT SHOULDER": "body", "RIGHT ELBOW": "body", "RIGHT ARM": "body", "LEFT SHOULDER": "body", "LEFT ELBOW": "rifle", "LEFT ARM": "rifle",
              "RIGHT HIP": "skirt", "RIGHT KNEE": "skirt", "LEFT HIP": "skirt", "LEFT KNEE": "skirt", "RIGHT LEG": "bfoot", "LEFT LEG": "ffoot"}


def _forward(parts: list[dict], fr_: dict, name: str, x: float, y: float) -> tuple[float, float]:
    import math
    ix = {p["name"]: p for p in parts}
    q = name
    while q:
        p = ix[q]
        k = fr_.get(q, {})
        a = math.radians(float(k.get("rot", 0.0)))
        px, py = p["pivot"]
        c, s = math.cos(a), math.sin(a)
        x, y = px + (x - px) * c - (y - py) * s + float(k.get("dx", 0.0)), py + (x - px) * s + (y - py) * c + float(k.get("dy", 0.0))
        q = p.get("parent")
    return x, y


def keypoints(frames: list[dict], shifts: list[int], parts: list[dict] | None = None) -> list[list[dict]]:
    parts = parts or PARTS
    out = []
    for fr_, sh in zip(frames, shifts):
        sk = []
        for j in EST:
            x, y = _forward(parts, fr_, JOINT_PART[j["label"]], j["x"] * CELL[0], j["y"] * CELL[1])
            sk.append({"label": j["label"], "x": round(x / CELL[0], 4), "y": round((y + sh) / CELL[1], 4), "z_index": j["z_index"]})
        out.append(sk)
    return out


KEY14 = TELL + STRIKE + [STRAIN_B, RECOVER[5], RECOVER[6], RECOVER[7]]  # the 14 key drawings a skeleton take redraws (tell 7, strike 3, recovery 4)


def write_keypoints(path: Path) -> None:
    res = bake55.bake(rig(KEY14), None)
    shifts = [int(k["body"][-1]) for _, _, k in res]
    path.write_text(json.dumps(keypoints(KEY14, shifts)), encoding="utf-8", newline="\n")
    print("keypoints", path, len(KEY14))


# ---- method (ii): NEW drawn rigid parts (batch 09: inpaint_image_pro_flash beside the soldier, ONE image, its two legs at his own size),
# each cut at the knee into thigh / shin + boot, mapped onto the trooper's own colours, placed once on the cell; the original boots dropped.
PARTS_SRC = HERE / "src" / "trooper_legs_b09.png"  ## batch 09, candidate 0
LEGS = {  # name: (source box x0, y0, x1, y1 inclusive, placed dx, dy)
    "fthigh": ((52, 42, 62, 47), -13, 7), "fshin": ((52, 48, 62, 59), -13, 7),
    "bthigh": ((71, 38, 80, 47), -47, 7), "bshin": ((71, 48, 80, 59), -47, 7),
}


def own_colours(a: np.ndarray, ref: np.ndarray) -> np.ndarray:
    """Every opaque pixel of `a` to the nearest colour the trooper's own drawing uses (its ramp: nothing new appears)."""
    rc = np.unique(ref[ref[..., 3] > 0][:, :3].astype(np.int32), axis=0)
    out = a.copy()
    m = out[..., 3] > 127
    px = out[m][:, :3].astype(np.int32)
    d = ((px[:, None, :] - rc[None, :, :]) ** 2).sum(-1)
    out[m, :3] = rc[d.argmin(1)].astype(np.uint8)
    out[..., 3] = np.where(m, 255, 0)
    out[~m] = 0
    return out


def build_leg_layers() -> dict[str, str]:
    src = np.array(Image.open(PARTS_SRC).convert("RGBA"))
    ref = np.array(Image.open(SRC).convert("RGBA"))
    paths = {}
    for nm, ((x0, y0, x1, y1), dx, dy) in LEGS.items():
        lay = np.zeros((CELL[1], CELL[0], 4), dtype=np.uint8)
        piece = own_colours(src[y0:y1 + 1, x0:x1 + 1], ref)
        lay[y0 + dy:y1 + 1 + dy, x0 + dx:x1 + 1 + dx] = piece
        p = HERE / "parts" / f"trooper_{nm}.png"
        p.parent.mkdir(parents=True, exist_ok=True)
        Image.fromarray(lay).save(p)
        paths[nm] = str(p.relative_to(ROOT)).replace("\\", "/")
    return paths


def parts_ii() -> list[dict]:
    lp = build_leg_layers()
    base = [dict(p) for p in PARTS]
    for p in base:
        if p["name"] in ("bfoot", "ffoot"):
            p["drop"] = [p["name"]]
    return base + [
        # the thighs stay under the greatcoat (drawn, cut, but never seen: a thigh that pokes out of the coat reads as a lump, 23:45): the shins hang from the knee
        {"name": "bshin", "layer": lp["bshin"], "poly": None, "pivot": [29, 55], "parent": "skirt", "z": -1},
        {"name": "fshin", "layer": lp["fshin"], "poly": None, "pivot": [43, 55], "parent": "skirt", "z": -1},
    ]


def legs(f: dict, ft=0.0, fs=0.0, bt=0.0, bs=0.0, fdx=0.0, bdx=0.0) -> dict:
    g = dict(f)
    g["fshin"] = {"rot": ft + fs, "dx": fdx, "dy": 0}
    g["bshin"] = {"rot": bt + bs, "dx": bdx, "dy": 0}
    return g


# the legs per drawing (thigh / shin rotations about hip / knee): guard = the front knee tucked under the coat
LEG_GUARD = (0, 0, 0, 0, 0, 0)
TELL_II = [legs(f, *a) for f, a in zip(TELL, [LEG_GUARD, (14, -14, 2, 0, 0, 0), (16, -18, 4, 0, 0, 0), (18, -22, 6, -2, 0, 0),
                                                (20, -24, 7, -3, 0, 0), (20, -24, 8, -3, 0, 0), (20, -25, 8, -3, 0, 0)])]
STRIKE_II = [legs(f, *a) for f, a in zip(STRIKE, [(-4, 2, 12, 0, 1, 0), (-16, 10, 22, -6, 2, 0), (-15, 9, 21, -6, 2, 0)])]
RECOVER_II = [legs(f, *a) for f, a in zip(RECOVER, [(-15, 9, 21, -6, 2, 0), (-14, 8, 20, -6, 2, 0), (-15, 9, 21, -6, 2, 0), (-14, 8, 20, -6, 2, 0),
                                                     (-15, 9, 21, -6, 2, 0), (-6, 2, 14, -3, 1, 0), (4, -4, 7, 0, 0, 0), (12, -10, 2, 0, 0, 0),
                                                     (14, -14, 0, 0, 0, 0), LEG_GUARD])]


if __name__ == "__main__":
    main()
