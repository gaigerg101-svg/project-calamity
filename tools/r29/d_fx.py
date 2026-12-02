"""Lane D: the awakening's effects (Run 29), all from pixelfx (tools/pixelfx/tools/game-export.mjs, rendered into
assets/wip/fx/r29d/ first) and the game's own weapon drawings. Writes assets/story/desire_new/fx/*.png + fx.json (cell, frames, fps,
pivot). Every pixel is the effect's own; alpha stays 0/255.

  time_stop   arcane/time-stop, recoloured steel/ink (drained of colour, never gold); its loose single pixels (the dotted rings: GG's
              "no dotted light") removed: a pixel with no opaque 8-neighbour is dropped
  circle      arcane/magic-circle-cast in dim brass (ramp to #9c6a42 only: no #b08d57, no white: the gold detector), ONLY the circle drawing itself on its plane (frames before the column fires),
              cropped to the circle's rows: the small circle over Desire's palm
  beam_<k>    pickups/loot-beam in each weapon's own ramp (Ferrum steel, never crimson = danger; Arcanum violet, Sagitta teal), the dropped sword at its foot
              and its floor rings cropped away, the top 16 rows thinned by the effect's own Bayer order: a short column out of the palm
  wind        calamity/dash-wind at -90 (rising streaks), steel ramp (data/fx_picks.json rows 69/70's look)
  obj_sword / obj_bow   the weapon layer's own drawings (assets/approved/weapons: Ferrum atlas 22 point-up, Sagitta atlas 6), cropped
  (the focus = assets/approved/fx/arcanum_palm_rune, Arcanum's own sigil, used as is)

usage: python tools/r29/d_fx.py
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "assets/wip/fx/r29d"
OUT = ROOT / "assets/story/desire_new/fx"
SHATTER_AT = 84  ## time_stop: before this frame the dashed rings go (bits <= 6 px); after it the shards are the effect
BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


def frames(name: str) -> tuple[list[Image.Image], dict]:
    j = json.loads((SRC / name / f"{name}.json").read_text(encoding="utf-8"))
    im = Image.open(SRC / name / f"{name}.png").convert("RGBA")
    fr = j["frames"]
    fl = list(fr.values()) if isinstance(fr, dict) else fr
    out = []
    for f in fl:
        r = f["frame"]
        out.append(im.crop((r["x"], r["y"], r["x"] + r["w"], r["y"] + r["h"])))
    return out, j["meta"].get("pixelfx", {})


def strip(fs: list[Image.Image]) -> Image.Image:
    w, h = fs[0].size
    s = Image.new("RGBA", (w * len(fs), h), (0, 0, 0, 0))
    for i, f in enumerate(fs):
        s.alpha_composite(f, (i * w, 0))
    return s


def drop_loose(im: Image.Image) -> Image.Image:
    im = im.copy()
    src = im.copy().load()
    px = im.load()
    w, h = im.size
    for y in range(h):
        for x in range(w):
            if src[x, y][3] == 0:
                continue
            n = 0
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    if (dx or dy) and 0 <= x + dx < w and 0 <= y + dy < h and src[x + dx, y + dy][3]:
                        n += 1
            if n == 0:
                px[x, y] = (0, 0, 0, 0)
    return im


def drop_small(im: Image.Image, n_max: int) -> Image.Image:
    """Removes 8-connected bits of <= n_max px (the clock's dashed rings read as dotted light)."""
    im = im.copy()
    px = im.load()
    w, h = im.size
    seen: set = set()
    for y in range(h):
        for x in range(w):
            if px[x, y][3] == 0 or (x, y) in seen:
                continue
            comp = []
            todo = [(x, y)]
            while todo:
                q = todo.pop()
                if q in seen or not (0 <= q[0] < w and 0 <= q[1] < h) or px[q][3] == 0:
                    continue
                seen.add(q)
                comp.append(q)
                todo += [(q[0] + dx, q[1] + dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1) if dx or dy]
            if len(comp) <= n_max:
                for q in comp:
                    px[q] = (0, 0, 0, 0)
    return im


def union_rows(fs: list[Image.Image]) -> tuple[int, int, int, int]:
    x0, y0, x1, y1 = 10**6, 10**6, -1, -1
    for f in fs:
        b = f.getbbox()
        if b:
            x0, y0, x1, y1 = min(x0, b[0]), min(y0, b[1]), max(x1, b[2]), max(y1, b[3])
    return x0, y0, x1, y1


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    meta: dict = {}
    # time stop
    fs, m = frames("ts")
    fs = [drop_small(f, 6) if i < SHATTER_AT else drop_loose(f) for i, f in enumerate(fs)]
    b = union_rows(fs)
    piv = m.get("pivot", [77, 99])
    fs = [f.crop(b) for f in fs]
    strip(fs).save(OUT / "time_stop.png")
    meta["time_stop"] = {"cell": list(fs[0].size), "n": len(fs), "fps": 30, "pivot": [piv[0] - b[0], piv[1] - b[1]]}
    # the circle: frames before the column (its first opaque pixel above the circle's rows)
    fs, m = frames("mc")
    piv = m.get("pivot", [81, 193])
    keep = []
    for f in fs:
        b = f.getbbox()
        if b and b[1] < piv[1] - 40:  # the column fired: stop
            break
        keep.append(drop_loose(f))
    b = union_rows(keep)
    keep = [f.crop(b) for f in keep]
    strip(keep).save(OUT / "circle.png")
    meta["circle"] = {"cell": list(keep[0].size), "n": len(keep), "fps": 30, "pivot": [piv[0] - b[0], piv[1] - b[1]]}
    # the beams
    for k in ("ferrum", "arcanum", "sagitta"):
        fs, m = frames(f"lb_{k}" if k != "ferrum" else "lb_steel")  # the sword's beam in steel: a crimson column would read as danger
        top, bot = 36, 138  # the column only: the dropped sword and the floor rings (rows 138-160) cut away
        out = []
        for f in fs:
            c = f.crop((0, top, f.width, bot)).copy()
            px = c.load()
            for y in range(16):
                for x in range(c.width):
                    if px[x, y][3] and BAYER[y % 4][x % 4] >= y:  # thin out toward the top
                        px[x, y] = (0, 0, 0, 0)
            out.append(drop_loose(c))
        strip(out).save(OUT / f"beam_{k}.png")
        meta[f"beam_{k}"] = {"cell": list(out[0].size), "n": len(out), "fps": 30, "pivot": [out[0].width // 2, out[0].height - 1]}
    # wind
    fs, m = frames("wind")
    strip(fs).save(OUT / "wind.png")
    meta["wind"] = {"cell": list(fs[0].size), "n": len(fs), "fps": 30, "pivot": m.get("pivot", [16, 10])}
    # the objects
    for key, wname, strip_name, idx in (("sword", "ferrum", "ferrum_t1", 22), ("bow", "sagitta", "sagitta", 6)):
        j = json.loads((ROOT / f"assets/approved/weapons/{wname}.json").read_text(encoding="utf-8"))
        cw, ch = j["cell"]
        cols = j["atlas_cols"]
        im = Image.open(ROOT / f"assets/approved/weapons/{strip_name}.png").convert("RGBA")
        c = im.crop(((idx % cols) * cw, (idx // cols) * ch, (idx % cols) * cw + cw, (idx // cols) * ch + ch))
        c = c.crop(c.getbbox())
        c.save(OUT / f"obj_{key}.png")
        meta[f"obj_{key}"] = {"cell": list(c.size), "n": 1}
    # take 2 (the critic, 14:10: "the sword rises as a huge white glowing bar"): a DIM glow at most 24 px tall under each weapon, the
    # loot-beam's own column bottom in a dark ramp (no white), its top 10 rows thinned by the Bayer order
    for k, src in (("ferrum", "lbd_steel"), ("arcanum", "lbd_arc"), ("sagitta", "lbd_sag")):
        fs, m = frames(src)
        out = []
        for f in fs:
            c = f.crop((0, 114, f.width, 138)).copy()
            px = c.load()
            for y in range(10):
                for x in range(c.width):
                    if px[x, y][3] and BAYER[y % 4][x % 4] >= int(y * 1.6):
                        px[x, y] = (0, 0, 0, 0)
            out.append(drop_small(c, 2))
        b = union_rows(out)
        out = [o.crop((b[0], 0, b[2], o.height)) for o in out]
        strip(out).save(OUT / f"glow_{k}.png")
        meta[f"glow_{k}"] = {"cell": list(out[0].size), "n": len(out), "fps": 30, "pivot": [out[0].width // 2, out[0].height - 1]}
    # the focus: pickups/crystal-shard in Arcanum's ramp (a cut crystal, never round), its ground shadow and loose sparkle dots cut
    fs, m = frames("cs")
    out = [drop_small(f.crop((0, 0, f.width, 50)), 6) for f in fs]  # the crystal alone: its loose sparkle bits read as dots
    b = union_rows(out)
    out = [o.crop(b) for o in out]
    strip(out).save(OUT / "focus.png")
    meta["focus"] = {"cell": list(out[0].size), "n": len(out), "fps": 30, "pivot": [out[0].width // 2, out[0].height // 2]}
    (OUT / "fx.json").write_text(json.dumps(meta, indent=1), encoding="utf-8")
    print(json.dumps(meta))
    return 0


if __name__ == "__main__":
    sys.exit(main())
