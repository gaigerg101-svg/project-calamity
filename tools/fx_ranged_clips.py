#!/usr/bin/env python3
"""fx_ranged_clips: Run 06 lane B (B1). Turn the chosen PixelLab take frames of the cast / beam bodies into UPPER-LAYER clips in lane A's clip format and
write a contact sheet. Reads tools/pixellab/assemble.py and pl_common.py (lane A's, not edited): snap onto the hero palette, one shift per take (the
take's own standing frame 0 goes on the baseline), then the belt cut.

    python -I tools/fx_ranged_clips.py            builds every clip of CLIPS
    python -I tools/fx_ranged_clips.py cast_r     one clip

Output (nothing here runs in the game; lane A wires it in session 2):
  assets/wip/hero_pl_b/clips/<clip>_<dir>.png    one strip per direction, a 64x64 cell per drawing, upper layer only (rows below the belt are empty)
  assets/wip/hero_pl_b/clips/<clip>.json         lane A's clip format: cell, anchor, holds, loop, layer "upper", dirs {name: strip file}, plant, belt_y, overlap,
                                                 names (per direction, the take frames chosen) and notes
  proofs/r6/ranged/<clip>_contact.png            every direction, each drawing over the idle LEGS (cut at the belt) so the seam can be judged at 3x
The belt: `belt_y` px above the feet (the cut line); the upper layer keeps rows down to belt + `overlap` (2 px) so it overlaps the legs layer.
Directions are relative to facing: fwd (east), upfwd (north-east), up (north), downfwd (south-east), down (south). Missing = fwd (the contract).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools" / "pixellab"))
import assemble  # noqa: E402
import pl_common as pc  # noqa: E402

TAKES = ROOT / "assets" / "wip" / "hero_pl_b" / "takes"
OUT = ROOT / "assets" / "wip" / "hero_pl_b" / "clips"
PROOF = ROOT / "proofs" / "r6" / "ranged"
CELL = [64, 64]
BASELINE = 59
PIVOT_X = 32
BELT_Y = 21
OVERLAP = 2

# drawing order for the casts: 0 wind-up, 1 release, 2 hold, 3 hold, 4 recover. holds are SUGGESTIONS in 60 Hz frames (MoveRunner / AttackData own the timing).
# A drawing is a take frame number (the direction's take) or {"t": other take, "f": frame, "dx": px, "dy": px, "erase": [[x0, y0, x1, y1]]}; dx / dy are whole-pixel
# shifts baked into the strip (a recoil), never a rotation.
def R(take: str, f: int, dx: int = 0, dy: int = 0) -> dict:
    return {"t": take, "f": f, "dx": dx, "dy": dy}


CLIPS: dict[str, dict] = {
    "cast_r": {
        "note": "one-hand cast, right hand (the hand nearest the camera when facing right)",
        "holds": [3, 2, 5, 5, 4], "loop": False,
        "dirs": {"fwd": ("cast_fwd", [1, 2, 3, 6, 8]), "upfwd": ("cast_upfwd", [1, 2, 3, 6, 8]), "up": ("cast_up", [1, 2, 3, 6, 8]),
                 "downfwd": ("cast_downfwd_v3", [0, 3, 4, 6, 8]), "down": ("cast_down_v4", [1, 2, 5, 6, 8])},
    },
    "cast_l": {
        "note": "one-hand cast, the other hand (alternate with cast_r): fwd, upfwd, up, downfwd, down",
        "holds": [3, 2, 5, 5, 4], "loop": False,
        "dirs": {"fwd": ("cast_fwd_left", [1, 2, 6, 7, 8]), "upfwd": ("cast_upfwd_left", [2, 4, 5, 7, 8]), "up": ("cast_up_left", [1, 5, 6, 7, 8]),
                 "downfwd": ("cast_downfwd_left", [0, 4, 5, 7, 8]), "down": ("cast_down_v4", [1, 2, 6, 7, 8])},
    },
    "cast_two": {
        "note": "two-hand finisher cast: hands to the chest, then both palms thrust forward. Forward only for now",
        "holds": [4, 2, 6, 6, 5], "loop": False,
        "dirs": {"fwd": ("cast_two", [1, 2, 4, 6, 8])},
    },
    "beam_charge": {
        "note": "beam charge loop: both arms spread wide, then drawn in to the chest with the shoulders hunched, then spread again (upright, no crouch, so the belt seam holds). Forward only (missing = fwd)",
        "holds": [4, 4, 4, 4, 4, 4, 4, 4], "loop": True,
        "dirs": {"fwd": ("beam_charge_v6", [1, 2, 3, 4, 5, 6, 7, 8])},
    },
    "beam_fire": {
        "note": "beam fire: braced stance, both hands out. Drawings 2-5 are the hold (loop them while firing). Directions: fwd, upfwd, up, downfwd, down",
        "holds": [3, 3, 4, 4, 4, 5], "loop": False,
        "erase": [[0, 30, 21, 41]],  # the streaming coat tail reached 20 px behind him and read as a sword at the hip
        "dirs": {"fwd": ("beam_fire", [1, 2, 3, 4, 6, 8]), "upfwd": ("beam_fire_upfwd", [1, 2, 3, 4, 6, 8]), "up": ("beam_fire_up", [1, 2, 3, 4, 6, 8]),
                 "downfwd": ("beam_fire_downfwd", [1, 4, 5, 6, 7, 8]), "down": ("beam_fire_down_v3", [1, 2, 3, 4, 6, 8])},
    },
    # ---- bow (Sagitta): the bow is PART of the drawing (weapon_baked), lane A must not draw a second one. sagitta_quick / sagitta_heavy / sagitta_charge ----
    "bow_draw": {
        "note": "Sagitta bow, the draw: 0 ready (bow raised), 1 nock, 2 pull, 3 full draw. For sagitta_quick / sagitta_heavy / sagitta_charge startup. weapon_baked: the bow is in the drawing. down shows the down-forward-ish take bow_down_v3 (a bow pointing straight down is cut by the belt line)",
        "holds": [3, 3, 3, 4], "loop": False, "weapon_baked": True,
        "dirs": {"fwd": ("bow_fwd_v2", [2, 3, 4, 5]), "upfwd": ("bow_upfwd_v3", [1, 2, 3, 4]), "up": ("bow_up_v5", [1, 2, 3, 4]),
                 "downfwd": ("bow_downfwd", [1, 3, 4, 5]), "down": ("bow_down_v3", [1, 2, 3, 4])},
    },
    "bow_hold": {
        "note": "Sagitta bow, held full draw (loop, a small strain between two drawings): the charge hold of sagitta_charge and the aim hold of the heavy shot. weapon_baked",
        "holds": [7, 7], "loop": True, "weapon_baked": True,
        "dirs": {"fwd": ("bow_fwd_v2", [5, 6]), "upfwd": ("bow_upfwd_v3", [4, 5]), "up": ("bow_up_v5", [5, 6]),
                 "downfwd": ("bow_downfwd", [5, 6]), "down": ("bow_down_v3", [5, 6])},
    },
    "bow_release": {
        "note": "Sagitta bow, the release and recoil: 0 the string lets go (the hold drawing kicked back 1-2 px), 1 recoil / right hand comes up, 2 recover, 3 ready again. For the moment the arrow leaves (sagitta_quick active frames and recovery). weapon_baked",
        "holds": [2, 3, 4, 5], "loop": False, "weapon_baked": True,
        "dirs": {"fwd": ("bow_fwd_v2", [R("bow_fwd_v2", 6, -1), 7, 8, 2]),
                 "upfwd": ("bow_upfwd_v3", [R("bow_upfwd_v3", 5, -2), 8, 7, 2]),
                 "up": ("bow_up_v5", [R("bow_up_v5", 6, -2), R("bow_up_v5", 6, -1), 7, 8]),
                 "downfwd": ("bow_downfwd", [R("bow_downfwd", 6, -2), R("bow_downfwd", 6, -1), 3, 1]),  # f7 / f8 of this take lose the bow
                 "down": ("bow_down_v3", [R("bow_down_v3", 6, -1), 7, 8, 8])},
    },
    "bow_charged": {
        "note": "Sagitta bow, the strained full draw of the charged shot (loop: widened stance, shoulders shaking). Forward and up-forward (the others fall back to fwd). weapon_baked",
        "holds": [5, 5, 5, 5], "loop": True, "weapon_baked": True,
        "dirs": {"fwd": ("bow_charged_fwd", [5, 6, 7, 8]), "upfwd": ("bow_charged_upfwd", [4, 5, 6, 7])},
    },
    # ---- the throw (Umbra daggers' ranged move; the knife leaves his hand on drawing 2) ----
    "throw": {
        "note": "dagger throw: 0 wind-up (knife behind the head or low at the hip), 1 cocked, 2 release (arm out, knife gone), 3 follow-through, 4 recover. For the daggers' ranged throw",
        "holds": [3, 2, 3, 4, 4], "loop": False,
        "dirs": {"fwd": ("throw_fwd", [2, 4, 5, 6, 8]), "upfwd": ("throw_upfwd", [2, 4, 6, 7, 8]), "up": ("throw_up_v2", [1, 4, 6, 7, 8]),
                 "downfwd": ("throw_downfwd_v2", [2, 3, 4, 5, 7]), "down": ("throw_down_v2", [1, 2, 3, 4, 6])},
    },
}


def build_dir(take: str, frames: list, holds: list[int], erase: list[list[int]] | None = None) -> tuple[list[np.ndarray], dict]:
    ref = (TAKES / take).resolve() / "f00.png"
    drs = []
    for item, h in zip(frames, holds):
        spec = item if isinstance(item, dict) else {"t": take, "f": int(item), "dx": 0, "dy": 0}
        src = (TAKES / spec["t"]).resolve() / f"f{spec['f']:02d}.png"
        drs.append({"name": f"{spec['t']}/f{spec['f']:02d}", "src": str(src), "hold": int(h), "erase": (erase or []) + spec.get("erase", []),
                    "dx": int(spec.get("dx", 0)), "dy": int(spec.get("dy", 0))})
    recipe = {"canvas": CELL, "baseline": BASELINE, "pivot_x": PIVOT_X, "align": "take", "take_ref": str(ref), "lift": "auto", "drawings": drs}
    drawn, info = assemble.build(recipe)
    cut = BASELINE - BELT_Y + OVERLAP  # rows 0..cut stay, everything below is the legs layer's
    out = []
    for f in drawn:
        g = f.copy()
        g[cut + 1:, :, :] = 0
        out.append(g)
    return out, info


def build_clip(name: str) -> None:
    spec = CLIPS[name]
    OUT.mkdir(parents=True, exist_ok=True)
    PROOF.mkdir(parents=True, exist_ok=True)
    n = len(spec["holds"])
    dirs_out: dict[str, str] = {}
    names: dict[str, list[str]] = {}
    sheets: list[tuple[str, list[np.ndarray]]] = []
    for d, val in spec["dirs"].items():
        if isinstance(val, str):  # "=downfwd": this direction shows another direction's strip (written as the same file, listed under both names)
            dirs_out[d] = dirs_out[val[1:]]
            names[d] = names[val[1:]]
            continue
        take, frames = val
        assert len(frames) == n, f"{name}/{d}: {len(frames)} drawings, holds say {n}"
        drawn, info = build_dir(take, frames, spec["holds"], spec.get("erase"))
        strip = np.zeros((CELL[1], CELL[0] * n, 4), dtype=np.uint8)
        for i, f in enumerate(drawn):
            strip[:, i * CELL[0]:(i + 1) * CELL[0]] = f
        fname = f"{name}_{d}.png"
        Image.fromarray(strip, "RGBA").save(OUT / fname)
        dirs_out[d] = fname
        names[d] = [(f"{i['t']}/f{i['f']:02d}" + (f" dx{i['dx']}" if i.get("dx") else "")) if isinstance(i, dict) else f"{take}/f{i:02d}" for i in frames]
        sheets.append((d, drawn))
    js = {"cell": CELL, "anchor": [PIVOT_X, BASELINE], "holds": spec["holds"], "ticks": sum(spec["holds"]), "loop": spec["loop"], "layer": "upper",
          "dirs": dirs_out, "plant": False, "belt_y": BELT_Y, "overlap": OVERLAP, "clip": name, "names": names, "note": spec["note"]}
    if spec.get("weapon_baked"):
        js["weapon_baked"] = True
    (OUT / f"{name}.json").write_text(json.dumps(js, indent=1), encoding="utf-8")
    contact(name, sheets)
    print(f"{name}: dirs {list(dirs_out)}, {n} drawings, {js['ticks']} ticks")


def legs_of_idle() -> np.ndarray:
    idle = np.array(Image.open(ROOT / "assets" / "approved" / "hero_pl" / "idle.png").convert("RGBA"))[:, :CELL[0]]
    g = idle.copy()
    g[: BASELINE - BELT_Y + 1, :, :] = 0  # the legs layer starts at the belt line
    return g


def contact(name: str, sheets: list[tuple[str, list[np.ndarray]]]) -> None:
    legs = legs_of_idle()
    S = 3
    rows = len(sheets)
    n = len(sheets[0][1])
    bg = (52, 48, 72, 255)
    img = Image.new("RGBA", (n * CELL[0] * S, rows * CELL[1] * S), bg)
    for r, (_d, drawn) in enumerate(sheets):
        for i, f in enumerate(drawn):
            cell = Image.new("RGBA", tuple(CELL), bg)
            cell.alpha_composite(Image.fromarray(legs, "RGBA"))
            cell.alpha_composite(Image.fromarray(f, "RGBA"))
            img.paste(cell.resize((CELL[0] * S, CELL[1] * S), Image.NEAREST), (i * CELL[0] * S, r * CELL[1] * S))
    img.save(PROOF / f"{name}_contact.png")


def demo_gif() -> None:
    """proofs/r6/ranged/cast_demo.gif: every clip and direction over the idle LEGS (cut at the belt), 4x, 30 fps (2 ticks per GIF frame), for GG to judge."""
    from PIL import ImageDraw
    legs = Image.fromarray(legs_of_idle(), "RGBA")
    idle = Image.open(ROOT / "assets" / "approved" / "hero_pl" / "idle.png").convert("RGBA").crop((0, 0, 64, 64))
    S, bg = 4, (52, 48, 72, 255)
    frames: list[Image.Image] = []
    for clip, spec in CLIPS.items():
        js = json.loads((OUT / f"{clip}.json").read_text(encoding="utf-8"))
        for d in js["dirs"]:
            strip = Image.open(OUT / js["dirs"][d]).convert("RGBA")
            for _rep in range(3 if js["loop"] else 2):
                for i, h in enumerate(js["holds"]):
                    cell = Image.new("RGBA", (64, 64), bg)
                    cell.alpha_composite(legs)
                    cell.alpha_composite(strip.crop((i * 64, 0, (i + 1) * 64, 64)))
                    big = cell.resize((64 * S, 64 * S), Image.NEAREST)
                    ImageDraw.Draw(big).text((4, 4), f"{clip} {d}", fill=(255, 255, 255, 255))
                    frames += [big] * max(1, round(h / 2))
                cell = Image.new("RGBA", (64, 64), bg)
                cell.alpha_composite(idle)
                big = cell.resize((64 * S, 64 * S), Image.NEAREST)
                ImageDraw.Draw(big).text((4, 4), f"{clip} {d}", fill=(255, 255, 255, 255))
                frames += [big] * 8
    pal = [f.convert("P", palette=Image.ADAPTIVE, colors=64) for f in frames]
    pal[0].save(PROOF / "cast_demo.gif", save_all=True, append_images=pal[1:], duration=33, loop=0, disposal=1)
    print(f"cast_demo.gif: {len(frames)} frames")


def main() -> int:
    ids = [a for a in sys.argv[1:] if a != "gif"]
    for c in ids or list(CLIPS):
        build_clip(c)
    demo_gif()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
