#!/usr/bin/env python3
"""arc_follow: the arc that follows the blade (Run 07, lane A, rule 4). Baked OFFLINE, one sheet per sword clip, one frame per physics tick.

    python -I tools/pixellab/arc_follow.py            # writes assets/approved/fx/arc_r7/*.png + .tres, data/fx_catalog_r7a.json, data/arc_rects_r7a.json, and the hit rects of the attack files
    python -I tools/pixellab/arc_follow.py --sheet proofs/r7/a/arc_follow_sheet.png

The sword layer stores the blade's angle on every drawing (data/anim/hero_pl/<clip>.json `sword`). An arc is built from those keys: it starts on the smear drawing (arc_f = startup_f - 1), its
centre is the hand of that drawing, its outer radius is the blade tip's distance from the hand (+3 px), and on every tick its LEADING edge is the blade's own angle (the sweep so far, never
less than the last tick's, never more than the blade has swept): it cannot be ahead of the blade by construction (tests/r7_a0_test.gd checks it tick by tick from the running game).
The look is the pixelfx Ferrum slash arc ramp (cream edge, steel, lavender, crimson tail; data/fx_catalog_arcs.json arc_sword_slash): a crescent thick at the head and pointed at the tail, hard
alpha, the fade is an ordered dither. The pixelfx JS renderer is NOT used here: the arc must follow keys the engine owns, so it is drawn directly at 1 px = 1 game px and the sheet's pivot sits
on the chest socket, with the arc's centre offset from it (so `fx_socket = chest` stays and the hit rects are measured from the chest, like every other arc).
Hit 3 gets the bigger arc (radius +6, width x1.4). The golden Ichor arc is untouched. Nothing here runs in the game.
"""
from __future__ import annotations

import json
import math
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent.parent
CLIPS = ROOT / "data" / "anim" / "hero_pl"
ATT = ROOT / "data" / "attacks"
OUT = ROOT / "assets" / "approved" / "fx" / "arc_r7"
CATALOG = ROOT / "data" / "fx_catalog_r7a.json"
RECTS = ROOT / "data" / "arc_rects_r7a.json"
CELL = 160
CENTRE = (80, 80)             # the arc's centre pixel in its cell (the hand of the smear drawing; later frames move it with the hand)
CHEST = (8, -28)              # HeroPLVisual.SOCKETS chest, hero-local, facing right
FADE = 6                      # ticks the arc takes to fade out after the active frames
SPAN_MAX = 215.0
HIT_GROW = 0.25

CREAM, STEEL, LAV, CRIM, CRIM_D, CRIM_DD, CORAL = (248, 242, 224), (181, 180, 208), (118, 108, 152), (224, 49, 74), (154, 29, 60), (78, 16, 48), (255, 122, 102)

SPECS = {
    "arc_r7_sword_hit1": dict(attack="ferrum_slash_1_pl", clip="sword_hit1"),
    "arc_r7_sword_hit1_upfwd": dict(attack="ferrum_slash_1_pl", clip="sword_hit1_upfwd", variant=True),
    "arc_r7_sword_hit2": dict(attack="ferrum_slash_2_pl", clip="sword_hit2"),
    "arc_r7_sword_hit2_upfwd": dict(attack="ferrum_slash_2_pl", clip="sword_hit2_upfwd", variant=True),
    "arc_r7_sword_hit3": dict(attack="ferrum_slash_3_pl", clip="sword_hit3", big=True),
    "arc_r7_sword_air": dict(attack="ferrum_air_slash_pl", clip="sword_air"),
    "arc_r7_sword_air_upfwd": dict(attack="ferrum_air_slash_pl", clip="sword_air_upfwd", variant=True),
    "arc_r7_sword_air_downfwd": dict(attack="ferrum_air_slash_pl", clip="sword_air_downfwd", variant=True),
    "arc_r7_sword_up": dict(attack="ferrum_up_slash_pl", clip="sword_up"),
    # the running and air versions of hit 1 / the air hit (A1): the arc of the version that plays (MoveRunner asks HeroPLVisual.arc_suffix())
    "arc_r7_sword_hit1_run": dict(attack="ferrum_slash_1_pl", clip="sword_hit1_run", variant=True),
    "arc_r7_sword_air_air": dict(attack="ferrum_air_slash_pl", clip="sword_air_air", variant=True),
    # Run 07 A session 2: the running hit 2 (arc_suffix "_run")
    "arc_r7_sword_hit2_run": dict(attack="ferrum_slash_2_pl", clip="sword_hit2_run", variant=True),
    "arc_r7_sword_hit3_run": dict(attack="ferrum_slash_3_pl", clip="sword_hit3_run", variant=True, big=True),
    "arc_r7_sword_up_air": dict(attack="ferrum_up_slash_pl", clip="sword_up_air", variant=True),
}
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], float) / 16.0


def tres_int(text: str, key: str) -> int:
    m = re.search(rf"^{key} = (-?\d+)$", text, re.M)
    return int(m.group(1)) if m else -1


def move_info(spec: dict) -> dict:
    t = (ATT / f"{spec['attack']}.tres").read_text(encoding="utf-8")
    info = json.loads((CLIPS / f"{spec['clip']}.json").read_text(encoding="utf-8"))
    sdir = tres_int(t, "swing_dir")
    startup, active = tres_int(t, "startup_f"), tres_int(t, "active_f")
    holds = info["holds"]
    dmap = [i for i, h in enumerate(holds) for _ in range(h)]
    return dict(dir=sdir, startup=startup, active=active, total=len(dmap), dmap=dmap, keys=info["sword"], anchor=info["anchor"], text=t)


def blade_track(mi: dict, blade_len: float) -> dict:
    """The blade's angle on every tick from the smear on, and the arc's sweep (degrees, in the swing direction) after each tick: never less than before, never more than the blade swept."""
    arc_f = mi["startup"] - 1
    end_active = mi["startup"] + mi["active"] - 1
    key_at = lambda f: mi["keys"][mi["dmap"][min(f, mi["total"] - 1)]]  # noqa: E731
    a_s = float(key_at(arc_f)["angle"])
    h_s = key_at(arc_f)
    if arc_f >= 1:  # the smear drawing may already be mid-swing (hit 3's blade is forward on it): the arc then starts from the extreme of the windup, the drawing before
        a_prev = float(key_at(arc_f - 1)["angle"])
        if 20.0 < ((a_s - a_prev) * mi["dir"]) % 360.0 < 280.0:
            a_s = a_prev
    sweeps, angles, hands = [], [], []
    prev = 0.0
    for f in range(arc_f, mi["total"]):
        a = float(key_at(f)["angle"])
        d = ((a - a_s) * mi["dir"]) % 360.0
        if f > end_active or d > 280.0:  # past the active frames, or the blade went back: the arc holds
            d = prev
        d = max(prev, d)
        prev = d
        sweeps.append(d)
        angles.append(a)
        k = key_at(f)
        hands.append((int(k["x"]) - int(h_s["x"]), int(k["y"]) - int(h_s["y"])))  # where the hand is now, from where it was on the smear drawing
    return dict(hands=hands, a_s=a_s, hand=(int(h_s["x"]) - int(mi["anchor"][0]), int(h_s["y"]) - int(mi["anchor"][1])), sweeps=sweeps, angles=angles, arc_f=arc_f, end_active=end_active)


def render_frame(sweep: float, a_s: float, sdir: int, r_out: float, w_max: float, fade_k: int, centre: tuple[int, int] = CENTRE) -> np.ndarray:
    img = np.zeros((CELL, CELL, 4), np.uint8)
    if sweep < 1.0:
        sweep = 1.0
    span_full = min(sweep, SPAN_MAX)
    cut = 0.0
    if fade_k > 0:
        cut = span_full * min(1.0, 0.9 * fade_k / FADE)
    ys, xs = np.mgrid[0:CELL, 0:CELL]
    dx, dy = xs - centre[0], ys - centre[1]
    r = np.hypot(dx, dy)
    phi = np.degrees(np.arctan2(dy, dx)) % 360.0
    head = a_s + sdir * sweep
    u = ((head - phi) * sdir) % 360.0                      # degrees behind the head
    inside_span = (u <= span_full) & (u >= 0.0)
    u_vis = u - 0.0
    keep_span = np.maximum(span_full - cut, 1.0)
    v = np.where(span_full > 0, u_vis / span_full, 1.0)
    taper = np.clip(1.0 - v, 0.0, 1.0) ** 0.55  # Run 07 A s2: fuller body (was 0.8): thick until close to the pointed tail
    width = np.maximum(2.0, w_max * taper)
    ring = (r <= r_out) & (r >= r_out - width)
    vis = inside_span & ring & (u <= keep_span + 0.0001) if cut == 0 else inside_span & ring & (u >= cut)
    if fade_k > 0:  # the ordered dither eats the arc as it fades
        thr = BAYER[ys % 4, xs % 4]
        vis &= thr >= (fade_k / (FADE + 1.0)) * 0.9
    col = np.zeros((CELL, CELL, 3), np.uint8)
    # Run 07 A s2: colour by the position ACROSS the band like the pixelfx slash (cream outer edge, steel, lavender, crimson inside), the tail goes dark crimson
    s = (r_out - r) / np.maximum(width, 1.0)
    s = s + np.clip(v - 0.7, 0.0, 1.0) * 1.7
    col[:] = CRIM_DD
    col[s < 0.86] = CRIM_D
    col[s < 0.66] = CRIM
    col[s < 0.5] = LAV
    col[s < 0.36] = STEEL
    col[s < 0.22] = CREAM
    col[(u < 6.0) & (s < 0.8)] = CREAM                         # the head: a solid cream cap like the pixelfx slash
    col[(s > 0.28) & (s < 0.42) & (v < 0.5)] = CORAL if False else col[(s > 0.28) & (s < 0.42) & (v < 0.5)]
    img[vis, :3] = col[vis]
    img[vis, 3] = 255
    # Run 07 A s2 glow rim: a 2 px dithered cream / steel halo just outside the leading band (behind the head only, so it is never ahead of the blade), plus a few trailing sparks
    if fade_k < 3:
        rim = inside_span & (r > r_out) & (r <= r_out + 2.6) & (v < 0.5) & (u >= 0.0)
        rim &= (BAYER[ys % 4, xs % 4] < (0.62 - 0.5 * v)) & ~vis
        img[rim, :3] = CREAM
        img[rim, 3] = 255
        rim2 = inside_span & (r > r_out + 2.6) & (r <= r_out + 4.2) & (v < 0.3) & (u >= 4.0) & (BAYER[(ys * 3 + 1) % 4, (xs * 5 + 2) % 4] < 0.16) & ~vis
        img[rim2, :3] = STEEL
        img[rim2, 3] = 255
    return img


def bake(aid: str, spec: dict) -> dict:
    mi = move_info(spec)
    tier_len = float(json.loads((CLIPS / "sword.json").read_text(encoding="utf-8"))["tiers"]["1"]["len"])
    big = bool(spec.get("big"))
    r_out = tier_len + 3.0 + (6.0 if big else 0.0)
    w_max = (26.0 if not big else 34.0)   # Run 07 A s2: was 17 / 24 (GG: thinner than the pixelfx arc)
    tr = blade_track(mi, tier_len)
    sdir = mi["dir"]
    n_follow = len(tr["sweeps"])
    frames = []
    last_active_i = tr["end_active"] - tr["arc_f"]
    for i in range(n_follow):
        if i > last_active_i + FADE:
            break
        sweep = tr["sweeps"][i]
        fade_k = max(0, i - last_active_i)
        hd = tr["hands"][min(i, len(tr["hands"]) - 1)] if i <= last_active_i else tr["hands"][min(last_active_i, len(tr["hands"]) - 1)]
        frames.append(render_frame(sweep, tr["a_s"], sdir, r_out, w_max, fade_k, (CENTRE[0] + hd[0], CENTRE[1] + hd[1])))  # the crescent is drawn around the hand of THIS tick: the tip is where the blade's tip is
    # the sheet's pivot sits on the chest socket; the arc's centre is the hand of the smear drawing
    hx, hy = tr["hand"]
    pivot = (CENTRE[0] - (hx - CHEST[0]), CENTRE[1] - (hy - CHEST[1]))
    sheet = np.concatenate(frames, axis=1)
    OUT.mkdir(parents=True, exist_ok=True)
    Image.fromarray(sheet, "RGBA").save(OUT / f"{aid}.png")
    n = len(frames)
    ids = "".join(f'\n[sub_resource type="AtlasTexture" id="AtlasTexture_{i}"]\natlas = ExtResource("1_tex")\nregion = Rect2({i * CELL}, 0, {CELL}, {CELL})\n' for i in range(n))
    fr = ", ".join('{\n"duration": 1.0,\n"texture": SubResource("AtlasTexture_%d")\n}' % i for i in range(n))
    tres = (f'[gd_resource type="SpriteFrames" load_steps={n + 2} format=3]\n\n[ext_resource type="Texture2D" path="res://assets/approved/fx/arc_r7/{aid}.png" id="1_tex"]\n{ids}\n'
            f'[resource]\nanimations = [{{\n"frames": [{fr}],\n"loop": false,\n"name": &"a000",\n"speed": 60.0\n}}]\n')
    (OUT / f"{aid}.tres").write_text(tres, encoding="utf-8", newline="\n")
    # arc rects relative to the pivot (the format of data/arc_rects.json)
    rects, front = [], []
    for fi, fimg in enumerate(frames):
        ys, xs = np.nonzero(fimg[..., 3] > 0)
        if xs.size == 0:
            rects.append(None)
            front.append(None)
            continue
        x0, x1, y0, y1 = int(xs.min()), int(xs.max()), int(ys.min()), int(ys.max())
        rects.append([x0 - pivot[0], y0 - pivot[1], x1 - x0 + 1, y1 - y0 + 1])
        keep = ((xs - pivot[0]) >= -4) & ((ys - pivot[1]) <= 33)
        if keep.any():
            kx, ky = xs[keep], ys[keep]
            front.append([int(kx.min()) - pivot[0], int(ky.min()) - pivot[1], int(kx.max() - kx.min()) + 1, int(ky.max() - ky.min()) + 1])
        else:
            front.append(None)
    startup_i = mi["startup"] - tr["arc_f"]
    cat = {"pixelfx_id": "calamity/r7a-arc-follow", "palette_ramp": "ferrum", "kind": "arc_aimed", "angles": [0], "size": [CELL, CELL], "fps": 60, "pivot": [pivot[0], pivot[1]], "frames": n, "loop": False,
           "sheet": f"res://assets/approved/fx/arc_r7/{aid}.png", "json": f"res://assets/approved/fx/arc_r7/{aid}.png", "act": {"windup": 0.0, "hits": [startup_i / 60.0], "freeze": 0.1, "recovery": 0.1},
           "sprite_frames": f"res://assets/approved/fx/arc_r7/{aid}.tres", "about": "Run 07 A: baked from the sword keys of " + spec["clip"] + " (tools/pixellab/arc_follow.py); one sheet frame per tick, starts on the smear drawing"}
    heads = [round((tr["a_s"] + sdir * tr["sweeps"][min(i, len(tr["sweeps"]) - 1)]) % 360.0, 2) for i in range(n)]  # the LEADING edge of every sheet frame, degrees (the blade's own angle that tick)
    rect = {"fps": 60, "frames": n, "pivot": [pivot[0], pivot[1]], "angles": [0], "hit_frames": [startup_i], "rects": {"0": rects}, "rects_front": {"0": front},
            "a_s": tr["a_s"], "dir": sdir, "head": heads, "clip": spec["clip"]}
    # the hit rects of the move (hero-local, facing right): the front part of each active frame, grown 25% (ArcRects.hit_rects_for)
    hit_rects = []
    last = None
    for k in range(mi["active"]):
        r = front[min(startup_i + k, n - 1)]
        if r is not None:
            last = r
        if last is None:
            hit_rects.append((0, -64, 60, 42))
            continue
        cx, cy = last[0] + last[2] / 2.0, last[1] + last[3] / 2.0
        sw, sh = math.ceil(last[2] * (1 + HIT_GROW)), math.ceil(last[3] * (1 + HIT_GROW))
        gx, gy = math.floor(cx - sw / 2.0 + 0.5), math.floor(cy - sh / 2.0 + 0.5)
        ox, oy = CHEST
        x0 = max(gx + ox, -4.0)
        y1 = min(gy + oy + sh, 2.0)
        hit_rects.append((int(x0), int(gy + oy), int(gx + ox + sw - x0), int(y1 - (gy + oy))))
    return dict(cat=cat, rect=rect, hit_rects=hit_rects, sweeps=tr["sweeps"], angles=tr["angles"], a_s=tr["a_s"], sdir=sdir, arc_f=tr["arc_f"], n=n, hand=tr["hand"], pivot=pivot, r_out=r_out)


def set_hit_rects(attack: str, rects: list[tuple]) -> None:
    p = ATT / f"{attack}.tres"
    t = p.read_text(encoding="utf-8")
    lit = "Array[Rect2]([" + ", ".join("Rect2(%d, %d, %d, %d)" % r for r in rects) + "])"
    t = re.sub(r"^hit_rects = .*$", lambda _m: "hit_rects = " + lit, t, count=1, flags=re.M)
    p.write_text(t, encoding="utf-8", newline="\n")


def set_attack_fields(attack: str, arc_id: str, arc_f: int) -> None:
    p = ATT / f"{attack}.tres"
    t = p.read_text(encoding="utf-8")
    for key, lit in (("arc_fx", f'&"{arc_id}"'), ("arc_follow", "true"), ("fx_socket", '&"chest"'), ("arc_f", str(arc_f))):
        pat = re.compile(rf"^{key} = .*$", re.M)
        t = pat.sub(lambda _m: f"{key} = {lit}", t, count=1) if pat.search(t) else t.rstrip("\n") + f"\n{key} = {lit}\n"
    p.write_text(t, encoding="utf-8", newline="\n")


def build_all(dry: bool = False) -> None:
    global OUT
    if dry:  # a scratch run (look at the sheet without touching the game's files)
        import tempfile  # noqa: PLC0415
        OUT = Path(tempfile.gettempdir()) / "arc_r7_dry"
    cat, rects = {}, {}
    out = {}
    for aid, spec in SPECS.items():
        r = bake(aid, spec)
        cat[aid] = r["cat"]
        rects[aid] = r["rect"]
        out[aid] = r
        print(f"{aid}: {r['n']} frames, arc from f{r['arc_f']}, sweeps {[round(s) for s in r['sweeps'][:r['n']]]}, centre pivot {r['pivot']}, r_out {r['r_out']:.0f}")
        if not spec.get("variant") and not dry:
            set_hit_rects(spec["attack"], r["hit_rects"])
            set_attack_fields(spec["attack"], aid, r["arc_f"])
            print(f"   {spec['attack']}: hit rects {r['hit_rects']}")
    CATALOG.write_text(json.dumps(cat, indent=1), encoding="utf-8", newline="\n")
    RECTS.write_text(json.dumps(rects, indent=1), encoding="utf-8", newline="\n")


def sheet(path: Path) -> None:
    """Contact sheet of every arc frame with its blade: the arc (3x) over the sword at that tick's angle, the head angle and the blade's angle printed under each."""
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    import sword_socket as ss  # noqa: PLC0415
    from PIL import ImageDraw  # noqa: PLC0415
    rows = []
    for aid, spec in SPECS.items():
        if aid.endswith(("upfwd", "downfwd", "_run", "_air_air")):
            continue
        mi = move_info(spec)
        tr = blade_track(mi, 34.0)
        n = Image.open(OUT / f"{aid}.png").width // CELL
        sh = np.array(Image.open(OUT / f"{aid}.png").convert("RGBA"))
        tiles = []
        for i in range(min(n, 9)):
            cell = sh[:, i * CELL:(i + 1) * CELL].copy()
            ang = tr["angles"][min(i, len(tr["angles"]) - 1)]
            sw = ss.sword_cell(ang, 1)
            hd = tr["hands"][min(i, len(tr["hands"]) - 1)] if i <= (tr["end_active"] - tr["arc_f"]) else tr["hands"][tr["end_active"] - tr["arc_f"]]
            for y in range(sw.shape[0]):
                for x in range(sw.shape[1]):
                    if sw[y, x, 3] == 255:
                        tx, ty = x + CENTRE[0] + hd[0] - 48, y + CENTRE[1] + hd[1] - 48
                        if 0 <= tx < CELL and 0 <= ty < CELL:
                            cell[ty, tx] = sw[y, x]
            tiles.append((cell, ang, tr["sweeps"][min(i, len(tr["sweeps"]) - 1)]))
        rows.append((aid, tiles, mi))
    k = 2
    W = 9 * CELL * k
    H = len(rows) * (CELL * k + 16)
    im = Image.new("RGB", (W, H), (58, 66, 88))
    d = ImageDraw.Draw(im)
    for ri, (aid, tiles, mi) in enumerate(rows):
        y = ri * (CELL * k + 16)
        d.text((2, y + CELL * k + 2), f"{aid}  (tick = arc_f + frame; blade angle / head angle printed)", fill=(255, 235, 120))
        for ti, (cell, ang, sw) in enumerate(tiles):
            t = Image.fromarray(cell, "RGBA").resize((CELL * k, CELL * k), Image.NEAREST)
            bg = Image.new("RGBA", t.size, (58, 66, 88, 255))
            bg.alpha_composite(t)
            im.paste(bg.convert("RGB"), (ti * CELL * k, y))
            head = (mi_a_s(tiles, rows, ri) + mi["dir"] * sw) % 360
            d.text((ti * CELL * k + 3, y + 3), f"t{ti} blade {ang:.0f} head {head:.0f}", fill=(200, 220, 255))
    path.parent.mkdir(parents=True, exist_ok=True)
    im.save(path)
    print("sheet", path, im.size)


def mi_a_s(tiles, rows, ri) -> float:
    mi = rows[ri][2]
    return blade_track(mi, 34.0)["a_s"]


if __name__ == "__main__":
    if len(sys.argv) > 2 and sys.argv[1] == "--sheet":
        if len(sys.argv) > 3 and sys.argv[3] == "--dry":
            import tempfile  # noqa: PLC0415
            OUT = Path(tempfile.gettempdir()) / "arc_r7_dry"
        sheet(Path(sys.argv[2]))
    else:
        build_all("--dry" in sys.argv)
