"""Run 27 lane W: the story stills (3, the lead's cut): world (the dead god as a mountain range), ichor (Ichor in the stone), academy
(Cairnspire on its cliff, the camera drifting down to the town's roofs). Two layers each, original art only (PixelLab text-only generations
and the game's own layers; never a mock-up).

  python tools/r27/w_stills.py [world|ichor|academy|all]

Writes art/stills/<id>/back.png, front.png (+ _emit), props.json (the Run 26 manifest, "sky": true) and rooms/story/spaces/still_<id>.tscn:
root Node2D, two Parallax2D (back: scroll_scale BACK_S, front: 1.0), Marker2D CamLeft/CamRight (camera centres). T's stills scene drifts its
Camera2D from CamLeft to CamRight (~5 s, whole px) and draws the line in the bottom 40 px (kept calm).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

from w_kit import GEN, ROOT, as_array, canvas, ember, fill, key_corner, no_gold, paste, rgb, rng, save, stones, value_noise

OUT = ROOT / "art" / "stills"
SCENES = ROOT / "rooms" / "story" / "spaces"


def scene(sid: str, back_s: float, cam_l: tuple[int, int], cam_r: tuple[int, int], emit_gain: float = 1.6, rain: bool = False) -> None:
    has = {n: (OUT / sid / f"{n}.png").exists() for n in ("back", "back_emit", "front", "front_emit")}
    res = []
    lines = []
    k = 1
    for n in ("back", "back_emit", "front", "front_emit"):
        if has[n]:
            res.append((n, k))
            lines.append(f'[ext_resource type="Texture2D" path="res://art/stills/{sid}/{n}.png" id="{k}_{n}"]')
            k += 1
    out = [f"[gd_scene load_steps={len(res) + 1} format=3]", ""] + lines + ["", f'[node name="Still_{sid}" type="Node2D"]',
           f'metadata/still_id = "{sid}"', ""]
    for layer, s, z in (("back", back_s, -20), ("front", 1.0, -10)):
        out += [f'[node name="{layer.capitalize()}" type="Parallax2D" parent="."]', f"scroll_scale = Vector2({s}, {s})", f"z_index = {z}", ""]
        for n, kk in res:
            if n.split("_")[0] != layer:
                continue
            out += [f'[node name="{n}" type="Sprite2D" parent="{layer.capitalize()}"]', "texture_filter = 1", f'texture = ExtResource("{kk}_{n}")',
                    "centered = false"]
            if n.endswith("_emit"):
                out += [f"self_modulate = Color({emit_gain}, {emit_gain}, {emit_gain}, 1)"]
            out += [""]
    if rain:  # the opening's rain (FallSky, rain only: no bands), screen-fixed in front of the picture
        out[0] = f"[gd_scene load_steps={len(res) + 2} format=3]"
        out.insert(2, '[ext_resource type="Script" path="res://game/fall/fall_sky.gd" id="90_rain"]')
        out += ['[node name="RainLayer" type="CanvasLayer" parent="."]', "layer = 1", "",
                '[node name="Rain" type="Node2D" parent="RainLayer"]', 'script = ExtResource("90_rain")', "bands_on = false", "ground_mode = true", "tilt = 1", ""]
    out += ['[node name="CamLeft" type="Marker2D" parent="."]', f"position = Vector2({cam_l[0]}, {cam_l[1]})", "",
            '[node name="CamRight" type="Marker2D" parent="."]', f"position = Vector2({cam_r[0]}, {cam_r[1]})", ""]
    (SCENES / f"still_{sid}.tscn").write_text("\n".join(out), newline="\n") if False else (SCENES / f"still_{sid}.tscn").open("w", newline="\n").write("\n".join(out))


def manifest(sid: str, w: int, items: list[dict], made: str) -> None:
    m = {"room": sid, "made_by": made, "room_w": w, "floor_y": 360, "plates": {}, "sky": True, "items": items,
         "note": "a story still: no floor, no props on a walk line; the detectors read its sky band (box) and gold"}
    (OUT / sid / "props.json").write_text(json.dumps(m, indent=1))


# ------------------------------------------------------------------------------------------------------------------------------ world
def world() -> None:
    """Back (fixed): the generated range (the dead god's profile in the peaks), the 641x360 content cropped 1:1. Front (drifts 80 px): the
    near forested hills at dusk, dark, from the street's own skyline picture (its lowest rows), mirror-joined so it runs 720 px."""
    sid = "world"
    (OUT / sid).mkdir(parents=True, exist_ok=True)
    src = Image.open(GEN / "still_world_pro.png").convert("RGB")
    a = np.asarray(src).astype(int)
    nw = ~((a > 245).all(axis=2))
    ys, xs = np.nonzero(nw)
    x0, y0 = int(xs.min()), int(ys.min())
    back = canvas(640, 360)
    crop = np.asarray(src.crop((x0, y0, x0 + 640, y0 + 360))).astype(np.float32)
    back[..., :3] = crop
    back[..., 3] = 255
    # the judge's one note (take 2): a straight-edged checker-dither strip across the upper sky (rows 61-79): its dither pixels become three
    # flat bands stepping from the colour above to the colour below (bands edge to edge; clouds, stars and the face untouched)
    dith = [(92, 70, 116), (81, 61, 106), (68, 48, 96), (70, 54, 91)]
    steps = [(61, 68, (68, 54, 106)), (68, 74, (76, 57, 108)), (74, 80, (84, 59, 109))]
    bi = back[..., :3].astype(int)
    for y0s, y1s, col in steps:
        for y in range(y0s, y1s):
            m = np.zeros(640, dtype=bool)
            for d in dith:
                m |= (bi[y] == np.array(d)).all(axis=1)
            back[y, m, :3] = np.array(col, dtype=np.float32)
    no_gold(back)
    save(back, OUT / sid / "back.png")
    # take 2 (the judge: a flat navy band with a ruler-straight top cut the painting off; start and end looked the same): the front is the
    # town on its hill as a real silhouette, keyed out of the street skyline picture (its sky gone, its ragged roofline kept, its windows
    # lit), mirror-joined to 720 px, low (its highest roof ~58 px up) so the valley shows above it; its drift (80 px) reads against the peaks
    ha = as_array(Image.open(GEN / "street_house_a.png"))
    hb = as_array(Image.open(GEN / "street_house_b.png"))
    front = canvas(720, 360)
    x, i = -40, 0
    while x < 760:  # the near town: roofs and upper floors, night-dark, windows lit; each house a different height: a ragged roofline
        h = (ha if i % 2 == 0 else hb).copy()
        if i % 3 == 1:
            h = h[:, ::-1]
        h[..., :3] *= np.array([0.3, 0.28, 0.46], dtype=np.float32)
        h[..., :3] += np.array([8, 6, 22], dtype=np.float32)
        rows = np.nonzero((h[..., 3] > 0).any(axis=1))[0]
        h = h[int(rows[0]):]
        paste(front, h, x, 360 - 58 + (i * 13) % 22)
        x += 104 + (i % 3) * 18
        i += 1
    no_gold(front)
    fe = canvas(720, 360)
    f = front[..., :3]
    lit = (f[..., 0] > 110) & (f[..., 0] > f[..., 2] + 20) & (front[..., 3] > 0)
    fe[lit] = front[lit]
    ember(fe)
    save(front, OUT / sid / "front.png")
    save(fe, OUT / sid / "front_emit.png")
    manifest(sid, 720, [], "tools/r27/w_stills.py world (back: PixelLab create_image_pro text-only; front: the street skyline's hills)")
    scene(sid, 0.0, (320, 180), (400, 180))
    print("still world")


# ------------------------------------------------------------------------------------------------------------------------------ ichor
def ichor() -> None:
    """Back (fixed): deep rock strata in the dark with veins of Ichor running through them, glowing at their own pixels (ember-amber, kept
    under the gold band: gold is parry only). Front (drifts 80 px): the cave mouth's dark rock framing it, its inner rims lit by the veins."""
    sid = "ichor"
    (OUT / sid).mkdir(parents=True, exist_ok=True)
    W, H = 640, 360
    back = canvas(W, H)
    sidm, mortar, rim = stones(W, H, 30, 81, 0.35)  # flat strata
    tone = rng(82).random(sidm.max() + 1).astype(np.float32)
    nz = value_noise(W, H, 4, 83)
    back[..., :3] = rgb("1c1828")[None, None, :] + ((tone[sidm] - 0.5) * 10 + (nz - 0.5) * 6)[..., None]
    keep = rng(84).random(sidm.max() + 1) < 0.6
    back[mortar & keep[sidm], :3] = rgb("0e0c16")
    back[rim & keep[sidm], :3] = rgb("2a2538")
    back[..., 3] = 255
    emit = canvas(W, H)
    r = rng(85)
    veins = np.zeros((H, W), dtype=bool)
    for k in range(9):  # veins: random walks that branch, thicker in the middle
        x, y = float(r.integers(-40, W)), float(r.integers(40, H - 80))
        ang = float(r.uniform(-0.5, 0.5))
        for step in range(int(r.integers(160, 380))):
            ang += float(r.uniform(-0.18, 0.18))
            x += np.cos(ang)
            y += np.sin(ang) * 0.6
            ix, iy = int(x), int(y)
            if 0 <= ix < W and 1 <= iy < H - 1:
                veins[iy, ix] = True
                if step % 40 < 26:
                    veins[iy + 1, ix] = True
                if step % 60 < 14:
                    veins[iy - 1, ix] = True
            if r.random() < 0.006:
                ang += float(r.choice([-0.9, 0.9]))
    core = veins & np.roll(veins, 1, axis=0)
    emit[veins, :3] = rgb("a8461a")
    emit[core, :3] = rgb("d8642a")
    emit[veins, 3] = 255
    # the rock next to a vein takes its light (1-2 px), the vein itself is the source
    near = (np.roll(veins, 1, 0) | np.roll(veins, -1, 0) | np.roll(veins, 1, 1) | np.roll(veins, -1, 1)) & ~veins
    back[near, :3] = back[near, :3] * 0.6 + rgb("6a2e1e") * 0.4
    back[veins, :3] = emit[veins, :3]
    no_gold(back)
    ember(emit)
    save(back, OUT / sid / "back.png")
    save(emit, OUT / sid / "back_emit.png")
    # the front: a mine's timber frame in the dark near the eye (two posts, a lintel, a brace), its inner faces lit by the veins; the floor of
    # the drift in front (the line's calm band)
    FW = 720
    front = canvas(FW, H)
    wood, edge, dark = rgb("2a1c18"), rgb("6a3422"), rgb("120c0c")
    for x0 in (60, 560):
        fill(front, x0, 0, x0 + 26, H, wood)
        fill(front, x0 + 24, 0, x0 + 26, H, dark)
        fill(front, x0 if x0 > 300 else x0 + 22, 0, (x0 + 2) if x0 > 300 else x0 + 24, H, edge)
        g = value_noise(26, H, 3, x0)
        front[:, x0:x0 + 24, :3] += ((g[:, :24] - 0.5) * 10)[..., None]
    fill(front, 40, 0, 620, 30, wood)
    fill(front, 40, 28, 620, 30, edge)
    fill(front, 40, 30, 620, 32, dark)
    for k in range(40):  # the brace, a diagonal beam in whole pixels
        fill(front, 86 + k * 2, 32 + k * 2, 86 + k * 2 + 12, 32 + k * 2 + 3, wood)
    fill(front, 0, H - 30, FW, H, rgb("0c0a12"))
    fill(front, 0, H - 30, FW, H - 29, rgb("3a1e1e"))
    no_gold(front)
    save(front, OUT / sid / "front.png")
    manifest(sid, FW, [], "tools/r27/w_stills.py ichor (all drawn here: strata, veins, the cave mouth)")
    scene(sid, 0.0, (320, 180), (400, 180))
    print("still ichor")


# ---------------------------------------------------------------------------------------------------------------------------- academy
def academy() -> None:
    """Take 2 (the judge: flat purple slabs, a ruler-straight seam under the castle, the drift end cropped the castle, no rain): back (fixed)
    the opening's own storm sky; front (the camera drifts DOWN 80 px, the castle whole at both ends) Cairnspire growing out of its sky
    island (the cliff's rock: strata, cracks, moss, moonlit rims; the rock rises round the castle's foot, no seam), the island's jagged
    underside, and the town's roofs at the foot of the drift; the opening's rain over it (a FallSky in the still's scene, rain only)."""
    from w_cliff import rims, rock, underside
    sid = "academy"
    (OUT / sid).mkdir(parents=True, exist_ok=True)
    back = canvas(640, 360)
    back[..., :3] = rgb("100d18")
    back[..., 3] = 255
    sky = as_array(Image.open(ROOT / "art" / "arenas" / "opening" / "r21" / "far.png"))
    paste(back, sky[:360], 0, 0)
    save(back, OUT / sid / "back.png")
    H = 440
    front = canvas(640, H)
    cs = key_corner(Image.open(GEN / "cliff_cairnspire.png"), 14)
    ca = as_array(cs)
    ca[..., :3] *= np.array([0.8, 0.8, 0.95], dtype=np.float32)
    ca[:188, :48, 3] = 0  # the lamp post (it lit nothing)
    FOOT = 188
    CX, CY = 170, 92
    castle = ca[:FOOT].copy()
    rims(castle, rgb("4a4878"), "right")  # the moon is up and to the right: its walls catch a 1 px rim on top and on that side
    on = np.nonzero(castle[FOOT - 1, :, 3] > 0)[0]
    x0, x1 = CX + int(on.min()) - 30, CX + int(on.max()) + 34
    rk, _ = rock(640, H, 331, dim=0.85)
    r = rng(332)
    bot = underside(x0, x1, 330, 410, 333)
    m = np.zeros((H, 640), dtype=bool)
    # the island's top: rises round the castle's foot (ragged, up to 14 px over the foot row between and beside the walls)
    topn = value_noise(x1 - x0, 1, 6, 334)[0]
    for i, x in enumerate(range(x0, x1)):
        ty = CY + FOOT - 4 - int(topn[i] * 14)
        if x - x0 < 26 or x1 - x < 26:  # the island's shoulders fall away at its two ends
            ty += int((26 - min(x - x0, x1 - x)) * 1.2)
        for y in range(max(0, ty), min(H, int(bot[i]))):
            m[y, x] = True
    island = rk.copy()
    island[~m, 3] = 0
    rims(island, rgb("5a5486") * 0.9, "right")
    paste(front, island, 0, 0)
    # the castle over its rock, then the rock again over the castle's foot with a ragged top: the walls rise out of the stone (no seam)
    paste(front, castle, CX, CY)
    over = island.copy()
    fn = value_noise(640, 1, 4, 335)[0]
    for x in range(640):
        cut_y = CY + FOOT - 9 + int(fn[x] * 7)
        over[:cut_y, x, 3] = 0
    paste(front, over, 0, 0)
    # the town's roofs at the foot of the drift (the street's houses, night-dark, a few windows lit), under the island
    ha = as_array(Image.open(GEN / "street_house_a.png"))
    hb = as_array(Image.open(GEN / "street_house_b.png"))
    x = -30
    i = 0
    while x < 660:
        h = (ha if i % 2 == 0 else hb).copy()
        if i % 3 == 1:
            h = h[:, ::-1]
        h[..., :3] *= np.array([0.34, 0.31, 0.5], dtype=np.float32)
        h[..., :3] += np.array([8, 6, 22], dtype=np.float32)
        paste(front, h[:110], x, H - 64 + (i % 2) * 8)
        x += 120 + (i % 3) * 14
        i += 1
    no_gold(front)
    fe = canvas(640, H)
    f = front[..., :3]
    lit = (f[..., 0] > 70) & (f[..., 0] > f[..., 2] + 12) & (front[..., 3] > 0)
    fe[lit] = front[lit]
    ember(fe)
    save(front, OUT / sid / "front.png")
    save(fe, OUT / sid / "front_emit.png")
    manifest(sid, 640, [], "tools/r27/w_stills.py academy take 2 (the opening's sky, the generated academy on a drawn rock island, the street's houses)")
    scene(sid, 0.0, (320, 180), (320, 260), rain=True)
    print("still academy take 2")


def main() -> None:
    w = sys.argv[1] if len(sys.argv) > 1 else "all"
    for name, fn in (("world", world), ("ichor", ichor), ("academy", academy)):
        if w in (name, "all"):
            try:
                fn()
            except FileNotFoundError as e:
                print("skip", name, e)


if __name__ == "__main__":
    main()
