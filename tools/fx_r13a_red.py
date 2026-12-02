#!/usr/bin/env python3
"""fx_r13a_red: Run 13 lane A: red means dodge. Her dodge-only hazards (columns, pillars, sunburst, sigils, the spark of a red hit) were baked gold in Night 02, and the old arena still
uses them. This writes a `<id>_red` copy of each sheet on the tell_dodge ramp (by brightness, outlines kept) and adds it to data/fx_catalog_r13a.json. The finale asks for the
`_red` sheets through DesireHazards.sheet(). Run tools/fx_import.gd for the catalog afterwards (fx_r13a_build.py ... --godot does)."""
from __future__ import annotations

import json
import shutil
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
CAT = ROOT / "data" / "fx_catalog_r13a.json"
WORLD = ROOT / "data" / "fx_catalog_world.json"
IDS = ["world_desire_pillar", "world_desire_column_low", "world_desire_sunburst", "world_desire_sigil", "world_desire_sigil_burst", "world_desire_smite_hit"]
IVORY_IDS = ["world_desire_shield"]  ## her shield at rest: ivory (gold only while a gold blow is coming)
IVORY = [(0xB8, 0xA5, 0x8A), (0xF4, 0xEE, 0xE0), (0xF8, 0xF2, 0xE0)]
RAMP = [(0x9A, 0x1D, 0x3C), (0xFF, 0x3B, 0x2F), (0xFF, 0x7A, 0x66), (0xF8, 0xF2, 0xE0)]


def lum(c: tuple) -> float:
    return (0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2]) / 255.0


def to_ivory(c: tuple) -> tuple:
    v = lum(c)
    if v < 0.16:
        return c
    if v < 0.55:
        return IVORY[0]
    if v < 0.85:
        return IVORY[1]
    return IVORY[2]


def to_red(c: tuple) -> tuple:
    v = lum(c)
    if v < 0.16:
        return c  # outlines and ink stay
    if v < 0.42:
        return RAMP[0]
    if v < 0.68:
        return RAMP[1]
    if v < 0.9:
        return RAMP[2]
    return RAMP[3]


def res(p: Path) -> str:
    return "res://" + p.relative_to(ROOT).as_posix()


def main() -> int:
    world = json.loads(WORLD.read_text(encoding="utf-8"))
    cat = json.loads(CAT.read_text(encoding="utf-8")) if CAT.exists() else {}
    for gid, suffix, fn, ramp in [(g, "_red", to_red, "tell_dodge") for g in IDS] + [(g, "_ivory", to_ivory, "desire_ivory") for g in IVORY_IDS]:
        e = world[gid]
        src_png = ROOT / e["sheet"].replace("res://", "")
        src_js = ROOT / e["json"].replace("res://", "")
        new = gid + suffix
        dest = ROOT / "assets" / "approved" / "fx" / new
        dest.mkdir(parents=True, exist_ok=True)
        im = Image.open(src_png).convert("RGBA")
        px = im.load()
        cache: dict = {}
        for y in range(im.height):
            for x in range(im.width):
                p = px[x, y]
                if p[3] == 0:
                    continue
                k = p[:3]
                if k not in cache:
                    cache[k] = fn(k)
                px[x, y] = cache[k] + (255,)
        im.save(dest / f"{new}.png")
        meta = json.loads(src_js.read_text(encoding="utf-8"))
        meta["meta"]["image"] = f"{new}.png"
        (dest / f"{new}.json").write_text(json.dumps(meta, indent=1), encoding="utf-8")
        ne = dict(e)
        ne["sheet"] = res(dest / f"{new}.png")
        ne["json"] = res(dest / f"{new}.json")
        ne["sprite_frames"] = res(dest / f"{new}.tres")
        ne["palette_ramp"] = ramp
        cat[new] = ne
        print("ok", new, im.size, len(cache), "colours")
    CAT.write_text(json.dumps(cat, indent=1), encoding="utf-8")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
