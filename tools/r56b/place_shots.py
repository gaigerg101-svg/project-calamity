#!/usr/bin/env python3
"""Run 56 lane B: a place ON beside OFF at 1x, from the data file the game reads (data/world_r56/bands/<place>.json), drawn the way
StorySpace (plate rule) and R56Bands (explicit rates) draw it. Offline: no Godot (the in-game capture is the lane check's).

    python tools/r56b/place_shots.py <place> <space_id> <out_dir> [--lefts=0,480,960] [--strip=0,80,...] [--hero_x=260]

Writes <out_dir>/<space>_onoff_1x.png (each camera left: OFF | ON side by side) and <space>_strip_1x.png (ON at each strip left, stacked,
OFF beside it) + _grey versions.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bake_strip  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
LAYERS = ["sky", "far", "far_emit", "mid", "mid_emit", "near", "near_emit", "play", "play_emit", "fg"]
Z = {"sky": -24, "far": -20, "mid": -15, "near": -12, "play": -10, "fg": 30}


def scene_info(space: str) -> tuple[int, int]:
    t = (ROOT / f"rooms/story/spaces/{space}.tscn").read_text()
    rw, fy = 640, 320
    for line in t.splitlines():
        if line.startswith("room_w ="):
            rw = int(line.split("=")[1])
        if line.startswith("floor_y ="):
            fy = int(line.split("=")[1])
    return rw, fy


def base_layers(space: str) -> list[dict]:
    out = []
    for n in LAYERS:
        p = ROOT / f"art/arenas/{space}/{n}.png"
        if p.exists():
            base = n.split("_")[0]
            out.append({"name": n, "png": str(p.relative_to(ROOT)).replace("\\", "/"), "rate": 1 if base == "play" else "plate",
                        "z": Z[base] + (1 if n.endswith("_emit") else 0)})
    return out


def on_layers(space: str, entry: dict) -> list[dict]:
    ls = [l for l in base_layers(space) if l["name"] not in entry.get("hide", [])]
    for l in ls:
        if l["name"] in entry.get("swap", {}):
            l["png"] = entry["swap"][l["name"]].replace("res://", "")
    for b in entry.get("bands", []) + entry.get("pieces", []):
        ls.append({"png": b["png"].replace("res://", ""), "rate": b.get("rate", 1.0), "x": b.get("x", 0), "y": b.get("y", 0),
                   "z": b.get("z", -16), "wrap": b.get("wrap", False)})
    return ls


def main() -> int:
    place, space, out = sys.argv[1], sys.argv[2], Path(sys.argv[3])
    opts = {k.lstrip("-"): v for k, _, v in (a.partition("=") for a in sys.argv[4:] if a.startswith("--"))}
    rw, fy = scene_info(space)
    lefts = [int(v) for v in opts.get("lefts", f"0,{(rw - 640) // 2},{rw - 640}").split(",")]
    strip = [int(v) for v in opts.get("strip", ",".join(str(80 * i) for i in range(8))).split(",")]
    data = json.loads((ROOT / f"data/world_r56/bands/{place}.json").read_text())
    entry = data["spaces"][space]
    hx = int(opts.get("hero_x", 260))
    off = {"room_w": rw, "floor_y": fy, "hero_x": hx, "layers": base_layers(space)}
    on = {"room_w": rw, "floor_y": fy, "hero_x": hx, "layers": on_layers(space, entry)}
    out.mkdir(parents=True, exist_ok=True)
    cache: dict = {}
    for name, ls in (("onoff", lefts), ("strip", strip)):
        for grey in (False, True):
            sheet = Image.new("RGB", (1288, 368 * len(ls)), (0, 0, 0))
            d = ImageDraw.Draw(sheet)
            for i, left in enumerate(ls):
                a = bake_strip.frame(off, left, cache)
                b = bake_strip.frame(on, left, cache)
                if grey:
                    a, b = a.convert("L"), b.convert("L")
                sheet.paste(a.convert("RGB"), (0, 368 * i))
                sheet.paste(b.convert("RGB"), (648, 368 * i))
                for x0, t in ((0, f"OFF cam {left}"), (648, f"ON  cam {left}")):
                    d.rectangle((x0 + 2, 368 * i + 2, x0 + 90, 368 * i + 14), fill=(0, 0, 0))
                    d.text((x0 + 4, 368 * i + 3), t, fill=(255, 255, 255))
            p = out / f"{space}_{name}{'_grey' if grey else ''}_1x.png"
            sheet.save(p)
            print(p, sheet.size)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
