"""Run 57 lane D: the Iron Procession on the rig (the pinned method: PixelLab-drawn RIGID parts, cut once, posed by curves, baked offline by
tools/r55a/bake55.py: RotSprite 8x, palette snap to art/palette.json, joint outline close, owner maps for the still-part check).

Coordinates: one CELL per drawing, 240 x 176, the boss's origin (the floor under the hull's centre, W's size block) at cell (120, 172); drawn
facing RIGHT (flip_h in game). Sources (facing right after a flip):
  * the hull: batch 06 (seed 32 of batch 05 with its thighs painted out) or batch 05 seed 32 itself, the legs below the belly erased;
  * the leg: batch 02 seed 42 (hip disc, thigh, knee disc, shin, foot pad), cut into three rigid segments: thigh (+ the knee disc on top),
    shin, foot; four legs = this one leg twice near (z in front of the hull) and twice far (one value step darker, behind the hull).
Poses are curves: 2-bone IK per leg from a foot target (the foot pad kept flat), hull bob, a stand breath.
python tools/r57d/rig57.py [--hull=06:51|05:32] [--leg=42] [--out=proofs/r57/d/rig]
Writes <out>/parts/*.png (cell-size layers), <out>/<clip>/rig_NN.png, <out>/sheet_1x.png (+ _3x), <out>/eye_1x.png (on a still of the Eye's
trench beside the hero), and prints the still-part numbers."""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "tools" / "r55a"))
sys.path.insert(0, str(ROOT / "tools" / "r52e"))
import bake55  # noqa: E402
import bake52  # noqa: E402

CW, CH = 240, 176
OX, OY = 120, 172
B = ROOT / "proofs/r57/d/batches"
EYE_STILL = Path("C:/Users/gaige/calamity-demo-3-ci3/proofs/r57/walk_r57eyex1_0502154e/stills/000600_wasteland_eye42_eye.jpg")

# the machine drawing (canvas 256 x 192 facing right after the flip): hull centre x 96, floor y 184
M_CX, M_FLOOR = 96, 184
# leg 42 in its own canvas (208 x 192, already facing right): hip disc, knee disc, ankle, sole
LEG = {"hip": (175.5, 106.5), "knee": (186.0, 134.0), "ankle": (178.0, 172.0), "sole_y": 185, "knee_r": 8.5, "foot_top": 176}
# hips on the hull (cell coordinates): the near hip discs of seed 32 (canvas (133, 113) and (42, 113))
HIP_NEAR_F = (133 + (OX - M_CX), 113 + (OY - M_FLOOR) - 6)
HIP_NEAR_R = (42 + (OX - M_CX), 113 + (OY - M_FLOOR) - 6)
FAR_IN = 10  # far legs sit 10 px toward the centre (W's size block)
HULL_LIFT = 6  # the drawn leg is 7 px longer than seed 32's own: the hull rides 6 px higher so the stand is near-straight (belly ~68 px)


def palette() -> np.ndarray:
    return bake52.palette()


def snap(a: np.ndarray, pal: np.ndarray) -> np.ndarray:
    out = a.copy()
    m = out[..., 3] > 0
    rgb = out[m][:, :3].astype(np.int32)
    d = ((rgb[:, None, :] - pal[None, :, :]) ** 2).sum(-1)
    out[m, :3] = pal[d.argmin(1)].astype(np.uint8)
    out[..., 3] = np.where(m, 255, 0)
    return out


def darker(a: np.ndarray, pal: np.ndarray, k: float = 0.72) -> np.ndarray:
    """one value step darker: scale, then snap to the palette (far legs read as depth)."""
    out = a.copy()
    m = out[..., 3] > 0
    out[m, :3] = np.clip(out[m, :3].astype(np.float32) * k, 0, 255).astype(np.uint8)
    return snap(out, pal)


def place(src: np.ndarray, dx: int, dy: int) -> np.ndarray:
    """a source canvas moved into a fresh cell by (dx, dy)."""
    cell = np.zeros((CH, CW, 4), np.uint8)
    h, w = src.shape[:2]
    for y in range(h):
        ty = y + dy
        if 0 <= ty < CH:
            xs = np.arange(w) + dx
            ok = (xs >= 0) & (xs < CW)
            cell[ty, xs[ok]] = src[y, np.arange(w)[ok]]
    return cell


def load_hull(tag: str) -> np.ndarray:
    batch, seed = tag.split(":")
    if batch == "06":
        p = B / "06_hull_clean" / f"cand_{seed}.png"
    else:
        p = B / "05_machine_noturret" / f"cand_{seed}.png"
    im = np.array(Image.open(p).convert("RGBA").transpose(Image.FLIP_LEFT_RIGHT))
    im[127:] = 0
    # keep only the machine (drop the context figures at the canvas' right edge after the flip: x >= 200)
    im[:, 200:] = 0
    return im


def cut_leg(seed: str) -> dict[str, np.ndarray]:
    im = np.array(Image.open(B / "02_leg" / f"cand_{seed}.png").convert("RGBA"))
    im[:, :150] = 0
    H, W = im.shape[:2]
    yy, xx = np.mgrid[0:H, 0:W]
    kx, ky = LEG["knee"]
    disc = (xx - kx) ** 2 + (yy - ky) ** 2 <= LEG["knee_r"] ** 2
    alpha = im[..., 3] > 0
    thigh = alpha & ((yy < ky - 4) | disc)
    foot = alpha & (yy >= LEG["foot_top"]) & ~thigh
    shin = alpha & ~thigh & ~foot
    out = {}
    for name, m in (("thigh", thigh), ("shin", shin), ("foot", foot)):
        a = np.zeros_like(im)
        a[m] = im[m]
        out[name] = a
    return out


def ik(hip: tuple[float, float], foot: tuple[float, float], l1: float, l2: float) -> tuple[float, float]:
    """absolute angles (radians, image space, y down) of thigh and shin for a 2-bone chain with the knee FORWARD (+x)."""
    dx, dy = foot[0] - hip[0], foot[1] - hip[1]
    d = max(1e-3, min(l1 + l2 - 1e-3, math.hypot(dx, dy)))
    base = math.atan2(dy, dx)
    c = (l1 * l1 + d * d - l2 * l2) / (2 * l1 * d)
    off = math.acos(max(-1.0, min(1.0, c)))
    a1 = base - off  # knee toward +x when the leg points down (y+): rotate toward smaller angle
    kx, ky = hip[0] + l1 * math.cos(a1), hip[1] + l1 * math.sin(a1)
    a2 = math.atan2(foot[1] - ky, foot[0] - kx)
    return a1, a2


def ease(t: float) -> float:
    return 0.5 - 0.5 * math.cos(math.pi * t)


class Machine:
    def __init__(self, hull_tag: str, leg_seed: str, out: Path):
        self.out = out
        self.pal = palette()
        (out / "parts").mkdir(parents=True, exist_ok=True)
        hull = load_hull(hull_tag)
        self.hull_cell = place(hull, OX - M_CX, OY - M_FLOOR - HULL_LIFT)
        leg = cut_leg(leg_seed)
        # the body's own colours (the enemy rigs' precedent, bake55 keep_source_colours): a snap to art/palette.json turns the olive plates purple
        cols = [hull[hull[..., 3] > 0][:, :3]] + [v[v[..., 3] > 0][:, :3] for v in leg.values()]
        self.pal = np.unique(np.concatenate(cols).astype(np.int32), axis=0)
        hx, hy = LEG["hip"]
        kx, ky = LEG["knee"]
        ax, ay = LEG["ankle"]
        self.l1 = math.hypot(kx - hx, ky - hy)
        self.l2 = math.hypot(ax - kx, ay - ky)
        self.rest1 = math.atan2(ky - hy, kx - hx)
        self.rest2 = math.atan2(ay - ky, ax - kx)
        self.sole_drop = LEG["sole_y"] - ay  # ankle to sole
        self.parts: list[dict] = []
        self.layers: dict[str, str] = {}
        Image.fromarray(self.hull_cell).save(out / "parts" / "hull.png")
        self.parts.append({"name": "hull", "layer": str((out / "parts" / "hull.png").relative_to(ROOT)).replace("\\", "/"),
                           "pivot": [OX, OY - 88], "parent": None, "z": 1})
        self.legs = {}
        for lid, hip, near in (("fn", HIP_NEAR_F, True), ("rn", HIP_NEAR_R, True),
                               ("ff", (HIP_NEAR_F[0] - FAR_IN, HIP_NEAR_F[1]), False), ("rf", (HIP_NEAR_R[0] + FAR_IN, HIP_NEAR_R[1]), False)):
            dx, dy = int(round(hip[0] - hx)), int(round(hip[1] - hy))
            seg_pivots = {"thigh": (hx + dx, hy + dy), "shin": (kx + dx, ky + dy), "foot": (ax + dx, ay + dy)}
            for seg in ("thigh", "shin", "foot"):
                lay = place(leg[seg], dx, dy)
                if not near:
                    lay = darker(lay, self.pal)
                p = out / "parts" / f"{seg}_{lid}.png"
                Image.fromarray(lay).save(p)
                par = None if seg == "thigh" else (f"thigh_{lid}" if seg == "shin" else f"shin_{lid}")
                z = (3 if near else 0) + {"thigh": 0.2, "shin": 0.1, "foot": 0.0}[seg]
                self.parts.append({"name": f"{seg}_{lid}", "layer": str(p.relative_to(ROOT)).replace("\\", "/"),
                                   "pivot": [seg_pivots[seg][0], seg_pivots[seg][1]], "parent": par, "z": z})
            self.legs[lid] = {"hip": (hip[0], hip[1]), "dx": dx, "dy": dy}
        # a source canvas for bake55 (its size and owner maps): the stand composite
        src = np.zeros((CH, CW, 4), np.uint8)
        Image.fromarray(src).save(out / "parts" / "_src.png")
        self.src = str((out / "parts" / "_src.png").relative_to(ROOT)).replace("\\", "/")

    def frame(self, feet: dict[str, tuple[float, float]], bob: float = 0.0) -> dict:
        """feet: leg id -> (x, lift) in cell space relative to the hip's x, lift up in px; bob: hull down px."""
        fr: dict[str, dict] = {"hull": {"rot": 0.0, "dx": 0.0, "dy": bob}}
        for lid, L in self.legs.items():
            hx, hy = L["hip"][0], L["hip"][1] + bob
            fx, lift = feet[lid]
            ankle = (hx + fx, OY - self.sole_drop - lift)
            a1, a2 = ik((hx, hy), ankle, self.l1, self.l2)
            r1 = math.degrees(a1 - self.rest1)
            r2 = math.degrees(a2 - self.rest2) - r1
            r3 = -(r1 + r2)  # the foot pad stays flat
            fr[f"thigh_{lid}"] = {"rot": r1, "dx": 0.0, "dy": bob}
            fr[f"shin_{lid}"] = {"rot": r2, "dx": 0.0, "dy": 0.0}
            fr[f"foot_{lid}"] = {"rot": r3, "dx": 0.0, "dy": 0.0}
        return fr

    def bake(self, name: str, frames: list[dict]) -> list[tuple[Image.Image, np.ndarray, dict]]:
        rig = {"source": self.src, "keep_source_colours": True, "parts": self.parts, "frames": frames}
        return bake55.bake(rig, self.out / name)


def rest_x(m: Machine) -> float:
    """the foot's x offset from the hip when the drawn leg stands as drawn."""
    return LEG["ankle"][0] - LEG["hip"][0]


def stand(m: Machine, n: int = 4) -> list[dict]:
    fx = rest_x(m)
    out = []
    for i in range(n):
        b = round(1.0 * (0.5 - 0.5 * math.cos(2 * math.pi * i / n)))  # a 1 px breath
        out.append(m.frame({k: (fx, 0.0) for k in m.legs}, bob=b))
    return out


PHASE = {"rn": 0.0, "fn": 0.25, "rf": 0.5, "ff": 0.75}


def walk(m: Machine, n: int = 8, stride: float = 28.0, swing: float = 0.25, lift: float = 7.0) -> list[dict]:
    fx0 = rest_x(m)
    out = []
    for i in range(n):
        t = i / n
        feet = {}
        down = 0
        for lid in m.legs:
            p = (t + PHASE[lid]) % 1.0
            if p < swing:  # swing: lift and carry forward
                s = ease(p / swing)
                x = -stride / 2 + stride * s
                y = lift * math.sin(math.pi * p / swing)
            else:  # stance: the foot slides back under the moving body
                s = (p - swing) / (1 - swing)
                x = stride / 2 - stride * s
                y = 0.0
                down += 1
            feet[lid] = (fx0 + x, y)
        bob = 1.0 if down <= 3 and (i % 2 == 1) else 0.0
        out.append(m.frame(feet, bob=bob))
    return out


def sheet(clips: dict[str, list[Image.Image]], path: Path, scale: int) -> None:
    n = max(len(v) for v in clips.values())
    W = CW * n + 4 * (n + 1)
    H = (CH + 12) * len(clips) + 4
    g = Image.new("RGBA", (W, H), (44, 40, 52, 255))
    d = ImageDraw.Draw(g)
    y = 4
    for name, frames in clips.items():
        for i, f in enumerate(frames):
            g.alpha_composite(f.convert("RGBA"), (4 + i * (CW + 4), y))
            d.line([(4 + i * (CW + 4), y + OY), (4 + i * (CW + 4) + CW - 1, y + OY)], fill=(90, 84, 100, 255))
        d.text((6, y + CH), name, fill=(230, 230, 120, 255))
        y += CH + 12
    if scale != 1:
        g = g.resize((W * scale, H * scale), Image.NEAREST)
    g.save(path)


def on_eye(frames: list[Image.Image], path: Path) -> None:
    """the stand drawing and two walk drawings at 1x on a still of the Eye's trench (floor y 282), the hero's idle beside them."""
    bg = Image.open(EYE_STILL).convert("RGBA")
    hero = Image.open(ROOT / "assets/approved/hero_pl/idle.png").convert("RGBA").crop((0, 0, 64, 64))
    floor = 282
    xs = [150, 330, 500]
    for x, f in zip(xs, frames):
        bg.alpha_composite(f.convert("RGBA"), (x - OX, floor - OY))
    bg.alpha_composite(hero, (60 - 32, floor - 60))
    bg.save(path)
    bg.resize((bg.width * 2, bg.height * 2), Image.NEAREST).save(path.with_name(path.stem + "_2x.png"))


FAR = ("thigh_ff", "shin_ff", "foot_ff", "thigh_rf", "shin_rf", "foot_rf")


def export(m: Machine, clips: dict[str, tuple[list, list[dict], list[int]]], asset_dir: Path, data_path: Path, tag: str = "") -> dict:
    """The game's sheets: one row per pose, one CELL per drawing, split by depth: body_front<tag>.png (hull + near legs: drawn IN FRONT of the hero)
    and body_back<tag>.png (far legs: BEHIND him). The data file names every pose's row, drawing count, holds and the hull's offset per drawing
    (the turret, pod, plate and vents ride the hull)."""
    asset_dir.mkdir(parents=True, exist_ok=True)
    names = [p["name"] for p in m.parts]
    far_ix = [names.index(n) for n in FAR]
    ncol = max(len(v[0]) for v in clips.values())
    front = Image.new("RGBA", (CW * ncol, CH * len(clips)), (0, 0, 0, 0))
    back = Image.new("RGBA", (CW * ncol, CH * len(clips)), (0, 0, 0, 0))
    poses = {}
    for row, (pose, (baked, frames, holds)) in enumerate(clips.items()):
        offs = []
        for col, (im, own, _key) in enumerate(baked):
            a = np.array(im.convert("RGBA"))
            isfar = np.isin(own, far_ix)
            fa = a.copy()
            fa[isfar] = 0
            ba = np.zeros_like(a)
            ba[isfar] = a[isfar]
            front.paste(Image.fromarray(fa), (col * CW, row * CH))
            back.paste(Image.fromarray(ba), (col * CW, row * CH))
            h = frames[col].get("hull", {})
            offs.append([int(round(float(h.get("dx", 0.0)))), int(round(float(h.get("dy", 0.0))))])
        poses[pose] = {"row": row, "frames": len(baked), "holds": holds, "hull_off": offs}
    front.save(asset_dir / f"body_front{tag}.png")
    back.save(asset_dir / f"body_back{tag}.png")
    return poses


def main() -> None:
    opt = {a[2:].split("=")[0]: a.split("=", 1)[1] for a in sys.argv[1:] if a.startswith("--")}
    out = ROOT / opt.get("out", "proofs/r57/d/rig")
    m = Machine(opt.get("hull", "05:32"), opt.get("leg", "42"), out)
    st = m.bake("stand", stand(m))
    wk = m.bake("walk", walk(m))
    clips = {"stand": [f[0] for f in st], "walk": [f[0] for f in wk]}
    sheet(clips, out / "sheet_1x.png", 1)
    sheet(clips, out / "sheet_3x.png", 3)
    on_eye([st[0][0], wk[1][0], wk[5][0]], out / "eye_1x.png")
    sys.path.insert(0, str(ROOT / "tools" / "r55a"))
    import still55  # noqa: E402
    allf = st + wk
    print("still-part", still55.still([f[0] for f in allf], [f[1] for f in allf], [f[2] for f in allf], [p["name"] for p in m.parts]))
    json.dump({"parts": m.parts, "legs": {k: {"hip": v["hip"]} for k, v in m.legs.items()}}, open(out / "rig_parts.json", "w"), indent=1)
    print("wrote", out)


if __name__ == "__main__":
    main()
