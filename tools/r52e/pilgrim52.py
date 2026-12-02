"""Run 52 lane E: the Frozen Pilgrim to Rimefang's standard (a copy of tools/r45m/rigs/pilgrim.py, grown).
python tools/r52e/pilgrim52.py [--write] [--only=idle,walk,...]
The R45 rig (head, slab, cape, body on the ONE approved drawing, RotSprite bake, palette = the drawing's own colours) plus two feet (so a body lean never skates them) and these clips:
  base sheet  (64 x 64, anchor 32,62):  idle 8 drawings x 4 ticks (breath, head nod, cape sway), walk 8 x 4 (a trudge: the planted foot slides 6 px over 16 ticks = his 22 px/s),
                                        hurt (the blow from the front/above: head snaps back, body recoils) + hurt_back (from behind: lurches forward), the shipped tell/attack kept
  extra sheet (112 x 64, anchor 48,62): shove_tell 7 drawings = 36 ticks (crouch, rear back, peak, a 12-tick freeze), shove_strike 4 x 2 = 8, shove_recover 9 = 44 (12-tick end pose, drag back, a
                                        3-drawing settle at 4 ticks), death 8 drawings
All holds are RAW ticks. tell/active/recover ticks equal the shipped data (36 / 8 / 44): tests/r52_e_pilgrim_data_test.gd.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "tools" / "r45m"))
import clipkit as ck  # noqa: E402
sys.path.insert(0, str(Path(__file__).resolve().parent))
from trim import trim_sheet  # noqa: E402

SHIP = ROOT / "assets/enemies/snow/pilgrim"
OUT = ROOT / "assets/enemies_r52/snow/pilgrim"
WORK = ROOT / "proofs/r52/e/work/pilgrim"
PROOF = ROOT / "proofs/r52/e/pilgrim"
CELL_B = (64, 64)
ANCHOR_B = (32, 62)
CELL = (112, 64)
OFF = (16, 0)
ANCHOR = (48, 62)

ICE_HI = (0xf0, 0xf6, 0xff)
ICE = (0xc8, 0xd8, 0xff)
RED = (0xff, 0x3b, 0x2f)
RED_MID = (0x7a, 0x3f, 0x48)
SLAB_POLY = [[46.5, 8], [62, 8], [62, 64], [40.5, 64], [40.5, 33], [44, 33], [44, 24], [46.5, 24]]


def sh(poly: list[list[float]]) -> list[list[float]]:
    return [[x + OFF[0], y + OFF[1]] for x, y in poly]


def rig(src_rel: str, ground: int | None, frames: list[dict], slab_pivot: tuple[float, float] = (42, 60)) -> dict:
    r = {
        "source": src_rel,
        "keep_source_colours": True,
        "parts": [
            {"name": "head", "poly": sh([[33.5, 2], [46.4, 2], [46.4, 24.5], [40, 28], [33.5, 28]]), "colours": "any", "pivot": [38 + OFF[0], 26], "parent": "body", "z": 3},
            {"name": "slab", "poly": sh(SLAB_POLY), "colours": "any", "pivot": [slab_pivot[0] + OFF[0], slab_pivot[1]], "parent": "body", "z": 4},
            {"name": "foot_f", "poly": sh([[28, 52], [40.4, 52], [40.4, 64], [28, 64]]), "colours": "any", "pivot": [34 + OFF[0], 56], "parent": None, "z": 0},
            {"name": "foot_b", "poly": sh([[16.5, 53], [27.9, 53], [27.9, 64], [16.5, 64]]), "colours": "any", "pivot": [22 + OFF[0], 56], "parent": None, "z": 0},
            {"name": "cape", "poly": sh([[1, 37], [21, 37], [21, 59], [1, 59]]), "colours": "any", "pivot": [22 + OFF[0], 44], "parent": "body", "z": 0},
            {"name": "body", "poly": None, "pivot": [30 + OFF[0], 60], "parent": None, "z": 1},
        ],
        "frames": frames,
    }
    if ground is not None:
        r["ground"] = ground
    return r


def fr(body=(0, 0, 0), slab=(0, 0, 0), head=0, cape=0, ff=(0, 0, 0), fb=(0, 0, 0)) -> dict:
    """body = (rot, dx, dy); slab = (dx, dy, rot) (relative to the body); head, cape = rot; feet = (dx, dy, rot)."""
    return {"body": {"rot": body[0], "dx": body[1], "dy": body[2]},
            "slab": {"dx": slab[0], "dy": slab[1], "rot": slab[2]},
            "head": {"rot": head}, "cape": {"rot": cape},
            "foot_f": {"dx": ff[0], "dy": ff[1], "rot": ff[2]}, "foot_b": {"dx": fb[0], "dy": fb[1], "rot": fb[2]}}


# ---------------------------------------------------------------------------------------- the clips (frames) and their tick holds
BREATH = [0, 0, 1, 1, 1, 1, 0, 0]
NOD = [0, 1, -2, -5, -6, -3, 3, 4]
SWAY = [0, 3, 6, 8, 6, 3, -2, -4]  # (breath, nod, sway) differs between every neighbouring pair
IDLE = [fr(body=(0, 0, BREATH[i]), head=NOD[i], cape=SWAY[i]) for i in range(8)]
IDLE_H = [4] * 8

# walk: the planted foot slides 2,1,-1,-2 over a half cycle (16 ticks, 6 px: 22 px/s), the swing foot lifts and lands; the body dips as a foot lands
PLANT = [2, 1, -1, -2]
SWING = [-1, 0, 1, 2]
LIFT = [-1, -2, -2, -1]
CAPE_W = [0, 2, 4, 2, 0, -2, -4, -2]
WALK = []
for half in (0, 1):
    for i in range(4):
        planted = (PLANT[i], 0, 0)
        swing = (SWING[i], LIFT[i], 0)
        ff, fb = (planted, swing) if half == 0 else (swing, planted)
        dip = 1 if i == 3 or i == 0 else 0
        WALK.append(fr(body=(0, 0, dip), head=(-2 if i in (1, 2) else 0), cape=CAPE_W[half * 4 + i], ff=ff, fb=fb))
WALK_H = [4] * 8

TELL = [
    fr(body=(2, 1, 1), slab=(0, 1, 1), head=3, cape=-2),                    # 0 crouch (he gathers)
    fr(body=(4, 1, 2), slab=(0, 2, 2), head=5, cape=-4),                    # 1 deeper, leaning in
    fr(body=(-3, -1, 0), slab=(-2, -2, -3), head=-2, cape=4),               # 2 up and back
    fr(body=(-7, -2, 0), slab=(-4, -4, -6), head=-5, cape=7),               # 3 rearing, the slab lifts
    fr(body=(-11, -3, 0), slab=(-6, -6, -9), head=-9, cape=10),             # 4
    fr(body=(-12, -3, 0), slab=(-7, -7, -11), head=-10, cape=10),           # 5 peak
    fr(body=(-13, -4, 0), slab=(-8, -8, -12), head=-11, cape=11),           # 6 the freeze
]
TELL_H = [4, 4, 4, 4, 4, 4, 12]
TELL_GLOW = [0.0, 0.0, 0.15, 0.5, 0.9, 1.0, 1.0]

STRIKE = [
    fr(body=(4, 2, 0), slab=(6, -2, 2), head=3, cape=-3),                   # 0 the slab leaves
    fr(body=(8, 4, 0), slab=(11, 0, 4), head=6, cape=-6),                   # 1 full speed (the smear)
    fr(body=(9, 5, 0), slab=(13, 1, 5), head=7, cape=-7),                   # 2 contact
    fr(body=(9, 5, 0), slab=(13, 1, 5), head=7, cape=-7),                   # 3 contact, chips flying
]
STRIKE_H = [2, 2, 2, 2]
STRIKE_GLOW = [1.0, 1.0, 0.7, 0.5]

RECOVER = [
    fr(body=(9, 5, 0), slab=(12, 1, 4), head=7, cape=-6),                   # 0 the end pose (held 12)
    fr(body=(7, 4, 0), slab=(10, 2, 3), head=9, cape=-5),                   # 1 he drags it back
    fr(body=(5, 3, 0), slab=(7, 2, 2), head=11, cape=-3),
    fr(body=(3, 2, 0), slab=(4, 2, 1), head=8, cape=-1),
    fr(body=(1, 1, 0), slab=(2, 1, 0), head=4, cape=2),
    fr(body=(0, 0, 0), slab=(1, 0, 0), head=2, cape=2),
    fr(body=(0, 0, 1), slab=(0, 0, 0), head=0, cape=0),                     # 6-8 the settle (a loop, 4 ticks a drawing)
    fr(body=(0, 0, 1), slab=(0, 0, 0), head=-2, cape=-2),
    fr(body=(0, 0, 0), slab=(0, 0, 0), head=-2, cape=0),
]
RECOVER_H = [12, 4, 4, 4, 4, 4, 4, 4, 4]
RECOVER_GLOW = [0.3, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]

HURT = [
    fr(body=(-5, -2, 0), slab=(-1, 0, 0), head=-10, cape=7),                # 0 the head snaps back
    fr(body=(-7, -3, 0), slab=(-2, 0, -1), head=-12, cape=11),              # 1 peak recoil
    fr(body=(-2, -1, 0), slab=(0, 0, 0), head=-3, cape=3),                  # 2 nearly back (a 10-tick flinch ends here)
    fr(body=(-1, 0, 0), slab=(0, 0, 0), head=-1, cape=1),                   # 3
]
HURT_B = [
    fr(body=(5, 2, 0), slab=(2, 0, 1), head=8, cape=-8),                    # 0 shoved forward from behind
    fr(body=(7, 3, 0), slab=(4, 0, 2), head=11, cape=-12),                  # 1
    fr(body=(2, 1, 0), slab=(1, 0, 0), head=3, cape=-3),
    fr(body=(1, 0, 0), slab=(0, 0, 0), head=1, cape=-1),
]
HURT_H = [4, 4, 4, 4]

DEATH = [
    fr(body=(-6, -2, 0), slab=(-1, 0, 0), head=-9, cape=8),                 # 0 the last blow
    fr(body=(-3, -2, 2), slab=(0, 0, 4), head=-4, cape=4),                  # 1 the knees go, the slab slips (its pivot is its front foot on the ground)
    fr(body=(2, 0, 4), slab=(0, 0, 10), head=5, cape=-3),                   # 2 he sinks, the slab tips
    fr(body=(5, 1, 6), slab=(0, 0, 18), head=8, cape=-6),                   # 3
    fr(body=(7, 2, 7), slab=(0, 0, 26), head=10, cape=-8),                  # 4 the slab falls out of his hands
    fr(body=(8, 3, 8), slab=(0, 0, 32), head=11, cape=-9),                  # 5
    fr(body=(8, 3, 8), slab=(0, 0, 36), head=12, cape=-10),                 # 6 down
    fr(body=(8, 3, 8), slab=(0, 0, 36), head=12, cape=-9),                  # 7
]
DEATH_H = [4, 4, 4, 4, 4, 4, 4, 4]


def main() -> None:
    write = "--write" in sys.argv
    src_base = SHIP / "pilgrim.png"
    src = ck.source_png(src_base, (64, 64), 0, 0, CELL, OFF, WORK / "src_idle_pad.png")
    ck.use_source_colours(src)
    srcim = Image.open(src).convert("RGBA")
    ys = np.where(np.array(srcim)[..., 3] > 0)[0]
    ground = int(ys.max())
    groups = [("idle", IDLE), ("walk", WALK), ("shove_tell", TELL), ("shove_strike", STRIKE), ("shove_recover", RECOVER), ("hurt", HURT), ("hurt_back", HURT_B), ("death", DEATH)]
    frames: list[dict] = []
    names: list[str] = []
    for nm, fl in groups:
        frames += fl
        names += [nm] * len(fl)
    rel = str(src.relative_to(ROOT)).replace("\\", "/")
    # death is the one clip whose body sinks below the ground line: baked on its own without the ground clamp
    ground_frames = [f for f, n in zip(frames, names) if n != "death"]
    baked_g = ck.bake(rig(rel, ground, ground_frames), WORK / "bake")
    death_frames = DEATH
    baked_d = ck.bake(rig(rel, None, death_frames, slab_pivot=(62, 62)), WORK / "bake_death")
    mask = Image.new("L", srcim.size, 0)
    ImageDraw.Draw(mask).polygon([(x, y) for x, y in sh(SLAB_POLY)], fill=255)
    only = Image.new("RGBA", srcim.size, (0, 0, 0, 0))
    only.paste(srcim, (0, 0), mask)
    only_path = WORK / "src_slab_only.png"
    only.save(only_path)
    slab_g = ck.bake(rig(str(only_path.relative_to(ROOT)).replace("\\", "/"), ground, ground_frames), WORK / "bake_slab")
    baked: list[Image.Image] = []
    slab_b: list[Image.Image] = []
    gi = di = 0
    for n in names:
        if n == "death":
            baked.append(baked_d[di])
            slab_b.append(baked_d[di])  # unused (no arm in the death)
            di += 1
        else:
            baked.append(baked_g[gi])
            slab_b.append(slab_g[gi])
            gi += 1
    out: dict[str, list[Image.Image]] = {n: [] for n, _ in groups}
    glow_of = {"shove_tell": TELL_GLOW, "shove_strike": STRIKE_GLOW, "shove_recover": RECOVER_GLOW}
    for i, (nm, im) in enumerate(zip(names, baked)):
        f = ck.Frame(im)
        k = len(out[nm])
        fl = dict(groups)[nm]
        sdx, sdy = int(fl[k]["slab"]["dx"]), int(fl[k]["slab"]["dy"])
        body_dx = int(fl[k]["body"]["dx"])
        glow = glow_of.get(nm, [0.0] * 20)[k]
        if glow > 0:
            box = (40 + OFF[0] + sdx + body_dx, 8 + sdy - 2, 64 + OFF[0] + sdx + body_dx + 2, 64)
            cnt = 0

            def to_red(r: int, g: int, b: int, glow=glow) -> tuple[int, int, int] | None:
                nonlocal cnt
                lum = r + g + b
                if lum > 560:
                    cnt += 1
                    return RED if (cnt % 100) < glow * 100 else None
                if lum > 430 and glow > 0.7:
                    return RED_MID
                return None
            f.recolour(box, to_red)
        if nm == "shove_strike" and k in (0, 1):
            sl = slab_b[i].load()
            ys_s = [y for y in range(CELL[1]) if any(sl[x, y][3] > 0 for x in range(CELL[0]))]
            ytop, ybot = min(ys_s), max(ys_s)
            for gi2, g in enumerate([4, 9, 14] if k == 1 else [4, 7]):
                for y in range(ytop + 2, ybot - 1, 2):
                    row = [x for x in range(CELL[0]) if sl[x, y][3] > 0]
                    if not row:
                        continue
                    t = (y - (ytop + ybot) / 2.0) / ((ybot - ytop) / 2.0)
                    bow = int(round(5 * t * t)) + g
                    keep = (y // 2 + gi2) % (2 if gi2 == 0 else 3) != 0
                    if keep:
                        ln = 3 if gi2 == 0 else 2
                        for kk in range(ln):
                            f.put(min(row) - bow - kk, y, ICE_HI if (gi2 + y // 2) % 2 == 0 else ICE, under=True)
        if nm == "shove_strike" and k in (2, 3):
            fx = 62 + OFF[0] + sdx + body_dx
            chips = [(2, 12), (4, 9), (3, 17), (6, 14), (5, 22), (8, 19), (3, 28), (7, 31), (4, 36), (9, 26)]
            if k == 3:
                chips = [(dx + 2, dy + 3 + (dx % 3)) for dx, dy in chips[:8]]
            for (dx, dy) in chips:
                f.rect(fx + dx, 8 + sdy + dy, 2 if (dx + dy) % 3 else 1, 2 if dx % 2 else 1, ICE_HI if dx % 2 else ICE)
        if nm == "shove_recover" and k == 0:  # the end pose: a few chips settling off the slab's face
            fx = 62 + OFF[0] + sdx + body_dx
            for (dx, dy) in [(3, 22), (5, 30), (4, 41), (7, 36)]:
                f.rect(fx + dx, 8 + sdy + dy, 1, 2, ICE)
        # the arm that holds the slab when it stands off the body (R45's sleeve)
        if nm not in ("death",):
            sl2 = slab_b[i].load()
            mp = f.im.load()
            xl = min([x for y in range(34, 50) for x in range(CELL[0]) if sl2[x, y][3] > 0] or [999])
            bx = [x for y in range(36, 46) for x in range(0, xl) if mp[x, y][3] > 0 and sl2[x, y][3] == 0]
            if xl < 999 and bx and xl - max(bx) > 1:
                xb = max(bx)
                sleeve = (0x3b, 0x41, 0x60)
                dyl = 41 + (int(fl[k]["slab"]["dy"]) // 2)
                for xx in range(xb - 1, xl + 1):
                    yy = 41 + round((dyl - 41) * (xx - xb) / max(1, xl - xb))
                    for oy in (-2, 2):
                        f.put(xx, yy + oy, ck.INK)
                    for oy in (-1, 0, 1):
                        f.put(xx, yy + oy, (0x5a, 0x62, 0x86) if oy == -1 else sleeve)
                f.rect(xl - 1, dyl - 1, 2, 3, (0xb5, 0xb4, 0xd0))
        out[nm].append(f.done())
    # base clips are cropped back to the shipped 64 x 64 cell
    base_names = ("idle", "walk")
    crop = (OFF[0], 0, OFF[0] + CELL_B[0], CELL_B[1])
    base_clips: dict[str, list[Image.Image]] = {}
    for nm in base_names:
        cl = []
        for im in out[nm]:
            a = np.array(im)
            outside = a.copy()
            outside[:, crop[0]:crop[2]] = 0
            assert outside[..., 3].max() == 0, (nm, "pixels outside the 64 cell")
            cl.append(im.crop(crop))
        base_clips[nm] = cl
    hold_of = {"idle": IDLE_H, "walk": WALK_H, "shove_tell": TELL_H, "shove_strike": STRIKE_H, "shove_recover": RECOVER_H, "hurt": HURT_H, "hurt_back": HURT_H, "death": DEATH_H}
    ck.contact_sheet(out, PROOF / "pilgrim_r52_3x.png", PROOF / "pilgrim_r52_sil_3x.png", holds=hold_of)
    for nm, frs in out.items():
        print(nm, len(frs), "min neighbour diff %", round(min(ck.diff_pct(frs[i], frs[i + 1]) for i in range(len(frs) - 1)), 1), "ticks", sum(hold_of[nm]))
    if write:
        OUT.mkdir(parents=True, exist_ok=True)
        ship_j = json.loads((SHIP / "pilgrim.json").read_text(encoding="utf-8"))
        # base sheet: the shipped clips, idle / walk / hurt replaced, hurt_back added (one row per clip)
        src_sheet = Image.open(SHIP / "pilgrim.png").convert("RGBA")
        keep = {nm: [src_sheet.crop((i * 64, int(cd["row"]) * 64, (i + 1) * 64, (int(cd["row"]) + 1) * 64)) for i in range(int(cd["frames"]))] for nm, cd in ship_j["clips"].items()}
        base_all: dict[str, list[Image.Image]] = {}
        meta: dict[str, dict] = {}
        for nm in ("idle", "walk", "tell", "attack"):  # hurt / death: the extra sheet overrides the base names (not loaded twice)
            if nm in base_clips:
                base_all[nm] = base_clips[nm]
                meta[nm] = {"fps": 15, "loop": True, "holds": IDLE_H if nm == "idle" else WALK_H, "raw": True}
            else:
                base_all[nm] = keep[nm]
                meta[nm] = {"fps": int(ship_j["clips"][nm]["fps"]), "loop": bool(ship_j["clips"][nm]["loop"])}
        entry = ck.write_extra_sheet(OUT / "pilgrim.png", base_all, CELL_B, ANCHOR_B, meta)
        base_json = {"cell": list(CELL_B), "anchor": list(ANCHOR_B), "clips": entry["clips"], "r52_bar": "full",
                     "_about": "Run 52 lane E: tools/r52e/pilgrim52.py. idle/walk/hurt/hurt_back are rig-baked on the ONE approved drawing (4 ticks a drawing), the shove clips + death are in the extra sheet."}
        for nm2, cd2 in base_json["clips"].items():
            if nm2 not in ("idle", "walk"):
                cd2.pop("holds", None)  # the kept shipped clips play by their fps exactly as before
            else:
                cd2["freeze"] = []
        xclips, xcell, xanchor = trim_sheet({k: out[k] for k in ("shove_tell", "shove_strike", "shove_recover", "hurt", "hurt_back", "death")}, ANCHOR)
        extra = ck.write_extra_sheet(OUT / "pilgrim_r52.png", xclips, xcell, xanchor,
                                     {"shove_tell": {"holds": TELL_H, "fps": 10, "loop": False, "raw": True},
                                      "shove_strike": {"holds": STRIKE_H, "fps": 10, "loop": False, "raw": True},
                                      "shove_recover": {"holds": RECOVER_H, "fps": 10, "loop": False, "raw": True, "loop_from": 6},
                                      "hurt": {"holds": HURT_H, "fps": 15, "loop": False},
                                      "hurt_back": {"holds": HURT_H, "fps": 15, "loop": False},
                                      "death": {"holds": DEATH_H, "fps": 15, "loop": False}})
        base_json["extra"] = [extra]
        (OUT / "pilgrim.json").write_text(json.dumps(base_json, indent=1) + "\n", encoding="utf-8", newline="\n")
        print("wrote", OUT)


if __name__ == "__main__":
    main()
