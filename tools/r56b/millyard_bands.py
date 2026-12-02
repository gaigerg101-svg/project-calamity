#!/usr/bin/env python3
"""Run 56 lane B: the Mill Yard's bands (docs/goal56/MILLYARD_STYLE.md), built from the kept PixelLab results and lane T's scene.

    python tools/r56b/millyard_bands.py [--scene=<training56.tscn>]

Reads the scene's room_w and its Lessons/Y* markers (metadata x0, x1, kind). Writes, for StorySpace's own plate rule
(rate = (plate_w - 640) / (room_w - 640): the plate's width IS its rate):
  art/arenas/training56/far.png   1/32: the dead god's face across the river (NEW), 640 + (room_w - 640) / 32 wide
  art/arenas/training56/mid.png   1/8:  the far bank (fields, the town's last roofs, the river), the looped band tiled to 640 + (room_w - 640) / 8
  art/arenas/training56/near.png  1/2:  set pieces by THE RULE below, 640 + (room_w - 640) / 2 wide (at 1/4 three lessons' pieces shared a screen)
and, behind WORLD > R56 BACKGROUNDS (R56Bands): data/world_r56/bands/training.json "training56": the fg band (5/4, looped, y >= 330).
THE NEAR RULE: a piece's band x = s + round(L / 2), L = the camera's left edge at the zone's middle (clamped), s = its screen x there.
  gate (0 .. the first lesson): the mill at s = -40 (THE landmark at the gate; its wheel side in view, once: never looped);
  each lesson: NONE since 19:05 (its landmark is lane A's / P's piece in the play layer; at 1/2 a near piece drifts behind the next zone);
  each rest: NOTHING in the near band (the rest's view is the mid's far bank and the face: "a rest with a view");
  the spar (kind "spar"): none (lane A's ring is its landmark); the river end (kind "weir"): open water from s = 330 at the last camera (right of the ring) to the room's end
  (end_water(): palette rows, dithered, the sky's rose far and dark near, a few glints, its left shore receding); no weir drawing.
Near pieces are toned to MID values (luminance 0.10-0.26, the lead 17:03: the hero must read in front of them; no rim or aura on him).
Every piece's base sits on y 344 (24 px under the floor line: the ground hides it). Nothing in the near band collides.
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
RAW = ROOT / "proofs/r56/b/raw"
MY = ROOT / "proofs/r56/b/millyard"
SIL = MY / "sil"
OUT = ROOT / "art/arenas/training56"
RES = "res://art/arenas/training56/"
BASE_Y = 344  # bases sink 24 px under the floor line: the play ground (opaque from y 320) hides the cut ground blocks some pieces came with
LESSON_MARK = {"weir": "weir"}  # 19:05 (the readers' round 2 + the lead): no near piece in or near any TRY zone. With the camera fixed on each
# lesson's middle and the near band at 1/2, every band x between the mill and the end lies behind some lesson's try zone (computed: the
# forbidden intervals of consecutive lessons overlap), so the near band keeps only the mill (left of Y1's zone) and the end's open water.


BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]
WATER_ROWS = [("#5b3d6e", 5), ("#5b3d6e>#443060", 6), ("#443060", 8), ("#443060>#31244f", 6), ("#31244f", 9), ("#31244f>#221a3d", 5),
              ("#221a3d", 10)]  # the sky's rose on the far water, darker toward him (the lead, 17:52)


def end_water(w: int, seed: int = 56) -> Image.Image:
    """The open water at the yard's end: palette rows top (far, the sky's rose) to bottom (near, dark), dithered between rows, a few
    1 px glints; its top edge is the far shore's line (a water surface is level), its near edge is lane P's bank."""
    import random
    rnd = random.Random(seed)
    h = sum(n for _, n in WATER_ROWS)
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = im.load()
    hexrgb = lambda c: tuple(int(c[i:i + 2], 16) for i in (1, 3, 5)) + (255,)
    y = 0
    for spec, n in WATER_ROWS:
        a_, _, b_ = spec.partition(">")
        for k in range(n):
            for x in range(w):
                if b_:
                    t = (k + 0.5) / n
                    c = b_ if BAYER[y % 4][x % 4] / 16.0 < t else a_
                else:
                    c = a_
                px[x, y] = hexrgb(c)
            y += 1
    for yy in range(4):  # the far waterline is dithered into the far bank (no hard top edge)
        for x in range(w):
            if BAYER[yy % 4][x % 4] / 16.0 >= (yy + 1) / 5.0:
                px[x, yy] = (0, 0, 0, 0)
    for yy in range(h):  # the left shore recedes (far rows start further right), a 2 px dark bank along it
        x0 = int((h - 1 - yy) * 2.2) + rnd.randrange(0, 3)
        for x in range(0, min(w, x0)):
            px[x, yy] = (0, 0, 0, 0)
        for x in range(x0, min(w, x0 + 2)):
            px[x, yy] = hexrgb("#1d1b29")
    for _ in range(w // 9):  # glints: short streaks, lighter on the far water
        gy = rnd.randrange(0, h - 6)
        gx = rnd.randrange(0, w - 12)
        ln = rnd.randrange(3, 12)
        col = hexrgb("#94587a" if gy < 10 else "#774a78" if gy < 22 else "#5b3d6e")
        for x in range(gx, gx + ln):
            if px[x, gy][3] and px[x, gy][:3] != hexrgb("#1d1b29")[:3]:
                px[x, gy] = col
    return im


def bb(p: Path) -> Image.Image:
    im = Image.open(p).convert("RGBA")
    return im.crop(im.split()[3].getbbox())


def parse_scene(path: Path) -> tuple[int, list[dict]]:
    t = path.read_text()
    rw = int(re.search(r"^room_w = (\d+)", t, re.M).group(1))
    lessons = []
    for m in re.finditer(r'\[node name="(Y\w*)" type="Marker2D" parent="Lessons"\]\n(.*?)(?=\n\[|\Z)', t, re.S):
        body = m.group(2)
        g = lambda k: re.search(rf"^metadata/{k} = (.*)$", body, re.M)
        lessons.append({"name": m.group(1), "x0": int(g("x0").group(1)), "x1": int(g("x1").group(1)),
                        "kind": g("kind").group(1).strip('"') if g("kind") else ""})
    lessons.sort(key=lambda d: d["x0"])
    return rw, lessons


def main() -> int:
    opts = {k.lstrip("-"): v for k, _, v in (a.partition("=") for a in sys.argv[1:] if a.startswith("--"))}
    scene = Path(opts.get("scene", str(ROOT / "rooms/story/spaces/training56.tscn")))
    if not scene.exists():
        scene = Path("C:/Users/gaige/calamity-demo-3-r56t/rooms/story/spaces/training56.tscn")
    rw, lessons = parse_scene(scene)
    OUT.mkdir(parents=True, exist_ok=True)
    span = rw - 640
    # far: 1/32
    far_src = Image.open(MY / "far_wide.png").convert("RGBA")
    fw = 640 + round(span / 32)
    far = far_src.crop((0, int(opts.get("far_y", 12)), fw, int(opts.get("far_y", 12)) + 360))
    far.save(OUT / "far.png")
    import subprocess
    subprocess.run([sys.executable, str(ROOT / "tools/r56b/far_spire.py")], check=True, capture_output=True)  # the cut spire at x 682
    # mid: 1/8, the looped band tiled
    band = Image.open(MY / opts.get("mid", "mid513_trim.png")).convert("RGBA")
    mw = 640 + round(span / 8)
    mid = Image.new("RGBA", (mw, 360), (0, 0, 0, 0))
    x = 0
    while x < mw:
        mid.alpha_composite(band, (x, int(opts.get("mid_y", 104)))) if x + band.size[0] <= mw else mid.alpha_composite(band.crop((0, 0, mw - x, band.size[1])), (x, int(opts.get("mid_y", 104))))
        x += band.size[0]
    mid.save(OUT / "mid.png")
    # near: 1/4, the rule
    nw = 640 + round(span / 2)
    near = Image.new("RGBA", (nw, 360), (0, 0, 0, 0))
    placed: list[tuple[str, int, int]] = []

    def put(name: str, L: float, s: int) -> None:
        im = bb(SIL / f"{name}.png")
        bx = s + round(L / 2)
        if bx < 0:
            im = im.crop((-bx, 0, im.size[0], im.size[1]))
            bx = 0
        near.alpha_composite(im.crop((0, 0, min(im.size[0], nw - bx), im.size[1])), (bx, BASE_Y - im.size[1]))
        placed.append((name, bx, im.size[0]))

    def cam(xm: float) -> float:
        return min(max(xm - 320.0, 0.0), float(span))

    put("millA", 0.0, -40)
    for ls in lessons:
        mark = LESSON_MARK.get(ls["kind"], "")
        w = bb(SIL / f"{mark}.png").size[0] if mark else 0
        if not mark:
            continue  # the spar: its ring (lane A's) is the landmark; the near band stays open for the weir ahead
        if ls["kind"] == "weir":
            # the end: open water from the weir to the room's right edge (drawn by rule), the weir's low wall on it, its spill into it
            wx = 330 + round(span / 2)  # starts right of the ring's fighters at the ring's camera (the readers: "clutter the space we fight in")
            water = end_water(nw - wx)
            near.alpha_composite(water, (wx, 334 - water.size[1]))
            placed.append(("end_water", wx, water.size[0]))
            continue  # the weir drawing (its own flat water and straight edges) is not placed: open water is the arrival
        L = cam((ls["x0"] + ls["x1"]) / 2.0)
        s = int(min(ls["x1"] - L + 24, 640 - w // 2))
        put(mark, L, s)
    near.save(OUT / "near.png")
    # fg: R56Bands (WORLD > R56 BACKGROUNDS), looped at 5/4, the bottom of the screen only
    tufts = ["b17_fg_4", "b17_fg_11", "b17_fg_2", "b17_fg_7", "b17_fg_14", "b17_fg_0"]
    fg = Image.new("RGBA", (1024, 40), (0, 0, 0, 0))
    gaps = [0, 150, 310, 470, 640, 830]
    for name, gx in zip(tufts, gaps):
        t = bb(RAW / f"{name}.png")
        t = t.crop((0, max(0, t.size[1] - 34), t.size[0], t.size[1]))
        fg.alpha_composite(t, (gx, 40 - t.size[1]))
    fg.save(OUT / "fg_r56.png")
    dd = ROOT / "data/world_r56/bands"
    p = dd / "training.json"
    data = json.loads(p.read_text()) if p.exists() else {"spaces": {}}
    data["spaces"]["training56"] = {"bands": [{"name": "fg", "png": RES + "fg_r56.png", "rate": 1.25, "x": 0, "y": 320, "z": 30, "wrap": True}]}
    p.write_text(json.dumps(data, indent=1) + "\n", newline="\n")
    print("room_w", rw, "lessons", [(l["name"], l["x0"], l["x1"], l["kind"]) for l in lessons])
    print("far", far.size, "mid", mid.size, "near", near.size, "placed", placed)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
