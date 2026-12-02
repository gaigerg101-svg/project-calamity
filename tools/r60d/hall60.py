"""Run 60 lane D: the last fight's hall painted (X5). The arena (B's rooms/boss/cairnspire_r59.tscn): 2560 x 360 world px, the floor at y 296, the
camera fixed in y (view 0..360) and free in x (its left edge 0..1920), three one-way galleries at y 208 (A 440..620, B 1100..1260, C 1720..1900),
the lid y 0..16 over 240..2144.
Depth bands (CLAUDE.md "Arenas": one picture per depth band, PixelLab, style = our own kept art (the Hall's mid_near), never a mock-up):
  far   (scroll 0.30) batch H1 seed 6201: the great hall's far wall (vaults, tall lancet windows in cool moonlight, candle sconces, the lit stone
        band behind the fighters); mirror-tiled (a mirror join is seamless by construction)
  mid   (scroll 0.60) batch H2 seed 6211: the library set piece (bookcases, ladder, mezzanine, an arcade) placed twice along the band
  play  (scroll 1.00) the floor strip and the three stone balconies over B's grey plates (drawn in context: batches H3 / H4)
  fg    (scroll 1.25) dark pillar silhouettes at the top and bottom edges only (batch H5), the middle clear
A band at scroll f sits at x = cam_left * (1 - f) (the art script moves it each frame on whole pixels).
python tools/r60d/hall60.py [--export] [--view=<cam_left,...>]  -> proofs/r60/d/hall/view_<x>.png (1x / 3x) and, with --export,
  art/arenas/cairnspire_r59/*.png + hall.json (the data the art script reads)"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "tools/r60d/src/hall"
OUT = ROOT / "proofs/r60/d/hall"
ART = ROOT / "art/arenas/cairnspire_r59"
ROOM_W, VIEW_W, VIEW_H, FLOOR_Y = 2560, 640, 360, 296
CAM_MAX = ROOM_W - VIEW_W
GALLERIES = [("A", 440, 620), ("B", 1100, 1260), ("C", 1720, 1900)]
GALLERY_Y = 208
BANDS = {"far": 0.30, "mid": 0.60, "fg": 1.25}


def need_w(f: float) -> int:
    return int(VIEW_W + CAM_MAX * f) + 2


def rgba(p: Path) -> Image.Image:
    im = Image.open(p).convert("RGBA")
    a = np.array(im)
    a[..., 3] = np.where(a[..., 3] > 0, 255, 0)
    return Image.fromarray(a)


def mirror_strip(tile: Image.Image, width: int) -> Image.Image:
    out = Image.new("RGBA", (width, tile.height), (0, 0, 0, 0))
    x = 0
    k = 0
    while x < width:
        t = tile if k % 2 == 0 else tile.transpose(Image.FLIP_LEFT_RIGHT)
        out.alpha_composite(t, (x, 0))
        x += tile.width
        k += 1
    return out


def far_band() -> tuple[Image.Image, int]:
    """The far wall: the picture's bottom row on the view's bottom (its wainscot hides under the floor strip)."""
    t = rgba(SRC / "far_6201.png")
    return mirror_strip(t, need_w(BANDS["far"])), VIEW_H - t.height


def mid_pieces() -> list[tuple[Image.Image, int, int]]:
    """The library set piece, cut to its drawn box, its floor line (the piece's lowest row) on the floor; at band x 120 and band x 1130 (flipped)."""
    p = rgba(SRC / "mid_6211.png")
    p = p.crop(p.getbbox())
    y = FLOOR_Y - p.height + 1
    out = [(p, 120, y), (p.transpose(Image.FLIP_LEFT_RIGHT), 1130, y)]
    # (05:05, the lead: variety so the far wall and the library do not visibly repeat) four set pieces drawn with my own hall as style, in the
    # gaps of the mid band (band x 612..1130 and 1622..1888), each on the floor line
    for nm, bx in (("lectern", 650), ("statue", 790), ("cabinet", 980), ("chandelier", 1680)):
        f = SRC / f"midp_{nm}.png"
        if f.exists():
            q = rgba(f)
            out.append((q, bx, FLOOR_Y - q.height + 1))
    return out


def layers() -> dict:
    L: dict = {}
    far, fy = far_band()
    L["far"] = [(far, 0, fy)]
    L["mid"] = mid_pieces()
    play: list = []
    if (SRC / "corridor.png").exists():  # the corridor after the east seal (where the route ends), under the floor strip
        cm = json.loads((SRC / "corridor.json").read_text())
        play.append((rgba(SRC / "corridor.png"), int(cm["x"]), int(cm["y"])))
    if (SRC / "floor.png").exists():
        fl = rgba(SRC / "floor.png")
        play.append((mirror_strip(fl, ROOM_W), 0, FLOOR_Y - int(json.loads((SRC / "floor.json").read_text())["top_above_floor"])))
    for gid, x0, x1 in GALLERIES:
        gp = SRC / f"gallery_{gid}.png"
        if gp.exists():
            meta = json.loads((SRC / f"gallery_{gid}.json").read_text())
            play.append((rgba(gp), int(meta["x"]), int(meta["y"])))
    L["play"] = play
    fg: list = []
    for i, fp in enumerate(sorted(SRC.glob("fg_*.png"))):
        meta = json.loads(fp.with_suffix(".json").read_text())
        fg.append((rgba(fp), int(meta["x"]), int(meta["y"])))
    L["fg"] = fg
    return L


def view(L: dict, cam: int, hero_x: int | None = None, boss: Image.Image | None = None, boss_x: int | None = None) -> Image.Image:
    v = Image.new("RGBA", (VIEW_W, VIEW_H), (12, 10, 18, 255))
    for name, f in (("far", BANDS["far"]), ("mid", BANDS["mid"]), ("play", 1.0)):
        off = int(round(cam * (1.0 - f)))
        for im, x, y in L[name]:
            v.alpha_composite(im, (x + off - cam, y)) if -im.width < x + off - cam < VIEW_W else None
    if hero_x is not None:
        h = Image.open(ROOT / "assets/approved/hero_pl/idle.png").convert("RGBA").crop((0, 0, 64, 64))
        h = h.crop(h.getbbox())
        v.alpha_composite(h, (hero_x - cam - h.width // 2, FLOOR_Y - h.height))
    if boss is not None and boss_x is not None:
        v.alpha_composite(boss, (boss_x - cam - (208 - 72), FLOOR_Y - 164))
    off = int(round(cam * (1.0 - BANDS["fg"])))
    for im, x, y in L["fg"]:
        if -im.width < x + off - cam < VIEW_W:
            v.alpha_composite(im, (x + off - cam, y))
    return v


def export(L: dict) -> None:
    ART.mkdir(parents=True, exist_ok=True)
    data: dict = {"_about": "Run 60 lane D: the hall's painted bands (tools/r60d/hall60.py writes this). A band at scroll f: x = cam_left * (1 - f).",
                  "on": True, "bands": []}  # the lead 02:22: YES to the hall, ON (still behind r59_final_boss and F2 ARENA ART)
    z = {"far": -95, "mid": -85, "play": -6, "fg": 30}
    for name, items in L.items():
        f = BANDS.get(name, 1.0)
        for i, (im, x, y) in enumerate(items):
            fn = f"{name}_{i}.png"
            if name == "play" and i == 0 and items and items[0][1] == 2144:
                fn = "corridor.png"
            im.save(ART / fn)
            data["bands"].append({"id": f"{name}_{i}", "path": f"res://art/arenas/cairnspire_r59/{fn}", "scroll": f, "x": x, "y": y, "z": z[name]})
    if (SRC / "door.png").exists():  # the side door drawn (05:05): a child of B's SideDoor node (it shows when B shows the door), behind B's rect
        rgba(SRC / "door.png").save(ART / "door.png")
        data["door"] = {"path": "res://art/arenas/cairnspire_r59/door.png", "x": 2272, "y": 214}
    if (SRC / "far_6201_p2.png").exists():  # phase 2 (Desire's power let through): the far wall's windows crimson, swapped at the phase line
        t = mirror_strip(rgba(SRC / "far_6201_p2.png"), need_w(BANDS["far"]))
        t.save(ART / "far_p2.png")
        data["far_p2"] = {"path": "res://art/arenas/cairnspire_r59/far_p2.png", "of": "far_0"}
    if (SRC / "seal.png").exists():  # the two seals' picture (an iron portcullis, H7 seed 6601's middle 32 columns): a child of each seal body
        rgba(SRC / "seal.png").save(ART / "seal.png")
        data["seal"] = {"path": "res://art/arenas/cairnspire_r59/seal.png", "z": -7}
    (ART / "hall.json").write_text(json.dumps(data, indent=1))
    print("exported", len(data["bands"]), "pictures to", ART)


def main() -> None:
    opt = {a[2:].split("=")[0]: (a.split("=", 1)[1] if "=" in a else "1") for a in sys.argv[1:] if a.startswith("--")}
    OUT.mkdir(parents=True, exist_ok=True)
    L = layers()
    boss = None
    hm = ROOT / "assets/bosses/r59/headmaster.png"
    if hm.exists():
        boss = Image.open(hm).convert("RGBA").crop((0, 0, 208, 168)).transpose(Image.FLIP_LEFT_RIGHT)
    for cam in [int(c) for c in opt.get("view", "0,400,800,1200,1600,1920").split(",")]:
        v = view(L, cam, hero_x=cam + 220, boss=boss, boss_x=cam + 420 + 64)
        v.save(OUT / f"view_{cam}.png")
        v.resize((VIEW_W * 3, VIEW_H * 3), Image.NEAREST).save(OUT / f"view_{cam}_3x.png")
    print("views", OUT)
    if "export" in opt:
        export(L)


if __name__ == "__main__":
    main()
