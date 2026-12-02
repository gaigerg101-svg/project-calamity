#!/usr/bin/env python3
"""Run 18 lane B (the Build 1 critic, a hard fail, and GG live: "it's on its knees but it's done in the sky so it looks weird"): the true
form's end of the Fall in the AIR. Its impact, its crumple and the spare's rise were drawn on a floor (land_*, breath_*, reachup_*: on all
fours on the cloud tops). New drawings (PixelLab: the limp key t_limp3 from its own hover_0 + dive_3, chains tl_hit dive -> limp, tl_br the
limp breathing, tl_up limp -> hover; docs/pixellab_log_r18.md) are snapped to the palette, turned to face +x like the sheet, placed with
their mass centre on hover_0's and APPENDED to assets/bosses/desire_true/ (every old cell stays). Clips (the names the room plays):
  true_impact       30 ticks: the dive struck, it jolts and goes limp in mid-air (the old floor landing: true_impact_ground)
  true_downed       32-tick loop: hanging limp, face down, breathing (the old crumple: true_downed_ground)
  true_spare_reach  the limp rise into the hover, then its own airborne reach (the old one knelt: true_spare_reach_ground)
  python -I tools/r18b/true_limp.py   (then a Godot import)"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r15"))
import desire_build as b  # noqa: E402

D = ROOT / "assets" / "bosses" / "desire_true"
RAW = ROOT / "assets" / "wip" / "desire_r18" / "raw"
NEW = ["t_limp3"] + [f"tl_hit_{i}" for i in range(1, 4)] + [f"tl_br_{i}" for i in range(1, 4)] + [f"tl_up_{i}" for i in range(1, 4)]


def mass(im: Image.Image) -> tuple[float, float]:
    px = im.load()
    xs = ys = n = 0
    for y in range(im.height):
        for x in range(im.width):
            if px[x, y][3]:
                xs += x
                ys += y
                n += 1
    return xs / max(1, n), ys / max(1, n)


def main() -> int:
    meta = json.loads((D / "desire.json").read_text())
    if "r18_limp" in meta.get("frame_names", []):
        print("already appended: restore desire_true from git first")
        return 1
    sheet = Image.open(D / "desire.png").convert("RGBA")
    glow = Image.open(D / "desire_glow.png").convert("RGBA")
    cw, ch = meta["cell"]
    cols = meta["atlas_cols"]
    names: list = meta["frame_names"]
    idx = {n: i for i, n in enumerate(names)}
    h0 = meta["frames"][idx["hover_0"]]["frame"]
    hx, hy = mass(sheet.crop((h0["x"], h0["y"], h0["x"] + cw, h0["y"] + ch)))
    pal = b.palette()
    start = len(names)
    total = start + len(NEW)
    rows = (total + cols - 1) // cols
    W, H = cols * cw, rows * ch
    big = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    big.alpha_composite(sheet, (0, 0))
    bigg = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    bigg.alpha_composite(glow, (0, 0))
    for k, n in enumerate(NEW):
        im = b.clean(Image.open(RAW / f"{n}.png"), pal).transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        mx, my = mass(im)
        cell = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
        cell.alpha_composite(im, (int(round(hx - mx)), int(round(hy - my))))
        i = start + k
        x, y = (i % cols) * cw, (i // cols) * ch
        big.alpha_composite(cell, (x, y))
        name = "r18_limp" if n == "t_limp3" else "r18_" + n
        names.append(name)
        meta["frames"].append({"filename": name, "frame": {"x": x, "y": y, "w": cw, "h": ch}})
        meta["sockets"][name] = dict(meta["sockets"]["hover_0"])
    ix = {n: i for i, n in enumerate(names)}
    A = meta["animations"]
    for old in ("true_impact", "true_downed", "true_spare_reach"):
        A[old + "_ground"] = A[old]

    def clip(seq: list, loop: bool, src: str) -> dict:
        t2f = [ix[n] for n, t in seq for _ in range(t)]
        return {"first": t2f[0], "count": len({n for n, _t in seq}), "tick_to_frame": t2f, "loop": loop, "ticks": len(t2f), "source": src}

    src = "R18 B (tools/r18b/true_limp.py): in the AIR (the Build 1 critic / GG: never on its knees on the cloud tops)"
    A["true_impact"] = clip([("dive_3", 4), ("r18_tl_hit_1", 5), ("r18_tl_hit_2", 5), ("r18_tl_hit_3", 6), ("r18_limp", 10)], False, src)
    A["true_downed"] = clip([("r18_limp", 8), ("r18_tl_br_1", 8), ("r18_tl_br_2", 8), ("r18_tl_br_3", 8)], True, src)
    old_reach = A["true_spare_reach_ground"]["tick_to_frame"]
    tail = [f for f in old_reach if names[f].startswith("reach_")]
    up = [("r18_limp", 8), ("r18_tl_up_1", 6), ("r18_tl_up_2", 6), ("r18_tl_up_3", 6), ("hover_0", 6)]
    c = clip(up, False, src)
    c["tick_to_frame"] += tail
    c["ticks"] = len(c["tick_to_frame"])
    A["true_spare_reach"] = c
    meta["sheet"] = [W, H]
    big.save(D / "desire.png")
    bigg.save(D / "desire_glow.png")
    (D / "desire.json").write_text(json.dumps(meta, indent=1))
    print("appended", len(NEW), "drawings; sheet", W, H, "; spare reach", c["ticks"], "ticks")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
