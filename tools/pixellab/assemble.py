#!/usr/bin/env python3
"""assemble: build one game clip from chosen PixelLab frames (Run 05, lane A).

    python -I tools/pixellab/assemble.py tools/pixellab/recipes/sword_hit1.json

A recipe lists the drawings in play order: {"src": "takes/V1/raw/f03.png", "hold": 3, "name": "smear", "erase": [[x0,y0,x1,y1]], "paint": [...]}.
Per drawing: snap onto the hero palette by kind (pl_common.snap_hero), drop floating specks (largest blob), put the REAR boot on the pivot
column and the lowest row on the baseline (feet do not slide), then the hand fixes of the recipe ("erase" rectangles on the final canvas, for
baked sparks the take left behind). Writes assets/approved/hero_pl/<clip>.png (a strip, one 128x96 cell per drawing), data/anim/hero_pl/<clip>.json
(cell, anchor, holds in 60 Hz frames, per-drawing feet x and rear-foot x, names) and, beside the sources, the drawings one by one.
Nothing here runs in the game.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import pl_common as pc  # noqa: E402

HP = pc.ROOT / "assets" / "wip" / "hero_pixellab"


def auto_lift(raws: list[np.ndarray]) -> float:
    import form_check as fc  # noqa: PLC0415
    master = pc.load_master()
    ref = fc.colour_hist([pc.snap_hero(np.array(Image.open(pc.IDLE_KEY).convert("RGBA")))], master)
    best, best_v = pc.CLOTH_LIFT, -1.0
    for lift in np.arange(-0.15, 0.0501, 0.01):
        v = float(np.minimum(fc.colour_hist([pc.snap_hero(f, float(lift)) for f in raws], master), ref).sum())
        if v > best_v:
            best, best_v = float(lift), v
    print(f"auto lift {best:+.2f} (histogram match {best_v:.3f})")
    return best


def build(recipe: dict) -> tuple[list[np.ndarray], dict]:
    cw, ch = recipe.get("canvas", [pc.CANVAS_W, pc.CANVAS_H])
    base, piv = int(recipe.get("baseline", pc.BASELINE_Y)), int(recipe.get("pivot_x", pc.PIVOT_X))
    out: list[np.ndarray] = []
    meta = []
    align = recipe.get("align", "rear")  # rear: rear boot on the pivot per drawing (attacks) | clip: one shift for the clip, baseline per drawing (idle) | none: as drawn
    clip_dx = None
    take_shift = None
    raws = [np.array(Image.open(HP / d["src"]).convert("RGBA")) for d in recipe["drawings"]]
    if recipe.get("colour_match", False):  # one OKLab transfer for the whole clip onto the idle key (the long-sword takes drift lighter / bluer)
        raws = pc.colour_match(raws, pc.load_frames([pc.IDLE_KEY]), float(recipe.get("colour_match_strength", 1.0)))
    if recipe.get("cloth_match", False):  # lightness-only transfer for the cloth: the jacket keeps the idle key's night / dusk / slate mix
        raws = pc.cloth_level_match(raws, pc.load_frames([pc.IDLE_KEY]), float(recipe.get("cloth_match_strength", 1.0)), bool(recipe.get("cloth_quantile", False)))
    lift = recipe.get("lift", None)  # None: pl_common.CLOTH_LIFT | a number | "auto": the lift (-0.15..0.05) whose snapped clip matches the idle key's colour mix best.
    # Takes that started from keys already lifted come back a step too light, so their recipes say "auto" (one number for the whole clip, never per drawing).
    if lift == "auto":
        lift = auto_lift(raws)
    for d, f in zip(recipe["drawings"], raws):
        s = pc.snap_hero(f, lift)
        s, _ = pc.keep_largest_blob(s)
        bb = pc.bbox(s)
        rf = pc.rear_foot_x(s)
        if align == "take":  # one shift for the whole take: the take's reference frame (the key it started from, standing) goes on the baseline; flight drawings stay above it
            if take_shift is None:
                r0 = pc.snap_hero(np.array(Image.open(HP / recipe["take_ref"]).convert("RGBA")), lift)
                r0, _ = pc.keep_largest_blob(r0)
                b0 = pc.bbox(r0)
                take_shift = (piv - int(round(float(np.mean(pc.feet_rows(r0)[0])))), base - b0[3])
            dx, dy = take_shift
        elif align == "none":
            dx, dy = (cw - f.shape[1]) // 2, ch - f.shape[0]
        elif align == "centre":  # Run 06 A: a tumbling drawing (double jump flip): its bounding-box centre goes to the pivot column and `centre_y` px above the baseline
            dx = piv - (bb[0] + bb[2]) // 2
            dy = (base - int(recipe.get("centre_y", 24))) - (bb[1] + bb[3]) // 2
        elif align == "clip":
            if clip_dx is None:
                clip_dx = piv - int(round(float(np.mean(pc.feet_rows(s)[0]))))
            dx, dy = clip_dx, base - bb[3]
        else:
            dx, dy = piv - int(round(rf)), base - bb[3]
        dy -= int(d.get("float", 0))  # px the drawing floats above the baseline (a tucked flight drawing: the sprite must stay close to the collider's feet)
        dx += int(d.get("dx", 0))
        dy += int(d.get("dy", 0))  # hand nudge (an airborne drawing of the run: smooths a centre jump)
        cell = np.zeros((ch, cw, 4), dtype=np.uint8)
        for y in range(s.shape[0]):
            ty = y + dy
            if 0 <= ty < ch:
                x0, x1 = max(0, -dx), min(s.shape[1], cw - dx)
                if x1 > x0:
                    cell[ty, x0 + dx:x1 + dx] = s[y, x0:x1]
        for (x0, y0, x1, y1) in d.get("erase", []):
            cell[y0:y1 + 1, x0:x1 + 1] = 0
        if "erase_white" in d:  # Run 06 A: baked dust: near-white pixels in the rows from this one down (boots and hands are brown / skin, never this light), then the specks it leaves
            y0 = int(d["erase_white"])
            sub = cell[y0:, :]
            sub[(sub[..., 3] == 255) & (sub[..., :3].min(axis=2) > int(d.get("white_min", 150)))] = 0
            cell, _ = pc.keep_largest_blob(cell)
        for (x0, y0, x1, y1, col) in d.get("lines", []):  # hand-drawn 1 px lines (a blade the erase had to remove with its baked smear)
            n = max(abs(x1 - x0), abs(y1 - y0), 1)
            for k in range(n + 1):
                px, py = round(x0 + (x1 - x0) * k / n), round(y0 + (y1 - y0) * k / n)
                if 0 <= py < ch and 0 <= px < cw:
                    cell[py, px] = (*pc.hex_to_rgb(col), 255)
        for (x0, y0, x1, y1, col) in d.get("recolor", []):  # every opaque pixel in the rectangle gets this colour (a blade the take drew gold instead of steel)
            sub = cell[y0:y1 + 1, x0:x1 + 1]
            sub[sub[..., 3] == 255, :3] = pc.hex_to_rgb(col)
        out.append(cell)
        meta.append({"name": d.get("name", ""), "src": d["src"], "hold": int(d["hold"]), "shift": [dx, dy]})
    return out, {"cell": [cw, ch], "anchor": [piv, base], "drawings": meta, "loop": bool(recipe.get("loop", False)),
                 "holds": [m["hold"] for m in meta], "ticks": sum(m["hold"] for m in meta)}


def main() -> int:
    rp = Path(sys.argv[1])
    recipe = json.loads(rp.read_text(encoding="utf-8"))
    frames, info = build(recipe)
    clip = recipe["clip"]
    info["clip"] = clip
    info["feet_x"] = [round(pc.rear_foot_x(f), 1) for f in frames]
    info["front_foot_x"] = [round(pc.front_foot_x(f), 1) for f in frames]
    out_dir = pc.ROOT / "assets" / "approved" / "hero_pl"
    out_dir.mkdir(parents=True, exist_ok=True)
    cw, ch = info["cell"]
    strip = np.zeros((ch, cw * len(frames), 4), dtype=np.uint8)
    for i, f in enumerate(frames):
        strip[:, i * cw:(i + 1) * cw] = f
    Image.fromarray(strip, "RGBA").save(out_dir / f"{clip}.png")
    for old in (HP / "clips" / clip).glob("d*.png"):  # a shorter re-assembly must not leave the old last drawings behind
        old.unlink()
    pc.save_frames(frames, HP / "clips" / clip, "d")
    jdir = pc.ROOT / "data" / "anim" / "hero_pl"
    jdir.mkdir(parents=True, exist_ok=True)
    (jdir / f"{clip}.json").write_text(json.dumps(info, indent=1), encoding="utf-8")
    print(f"{clip}: {len(frames)} drawings, {info['ticks']} ticks at 60 Hz, holds {info['holds']}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
