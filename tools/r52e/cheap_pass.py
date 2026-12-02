"""Run 52 lane E: the CHEAPER PASS for an enemy without a rig (LANE_RULES "the method"): the shipped sheet copied to assets/enemies_r52/<world>/<name>/ and
  * every loop clip with 4 or more drawings (idle, walk) retimed to its SPEC fps (4-6 ticks a drawing); a clip with fewer than 4 drawings is NEVER retimed (2 drawings at 4 ticks = a 7.5 Hz strobe);
  * the redone attack clips (the R45 extras) get RAW tick holds that add up to the attack's data ticks: a FREEZE (10-14 ticks) on the last drawing of the tell, a 10-14 tick END POSE first in the recovery,
    the rest at <= 6 ticks, a looping tail (loop_from) where the recovery is longer than its drawings;
  * every drawing whose feet sit below the anchor row is lifted to it (whole pixels, nothing resampled);
  * optional "breath" (a whole-sprite 1 px bob on a 2-drawing idle; the lead passes it on ONE enemy first);
  * the json says "r52_bar": "cheap" (the enemy step applies the full bar to "full" only).
No pixel of any drawing is redrawn; numbers (tell / active / recover, rect, knock) are untouched.
python tools/r52e/cheap_pass.py <world> <name> [--dry]
"""
from __future__ import annotations

import json
import shutil
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r45m"))
import clipkit as ck  # noqa: E402

# per enemy: retime {base clip: fps}; extra {clip: {"holds": [...ticks], "loop_from": k (optional), "loop": bool (optional)}}; breath {clip: [..]} ; air: skip the feet lift
SPEC: dict[str, dict] = {
    "snow/bell": {
        "extra": {"toll_tell": {"holds": [6, 6, 5, 5, 14]}, "toll_strike": {"holds": [3, 3, 2]}, "toll_settle": {"holds": [12, 5, 5, 4, 4]}},
    },
    "snow/wisp": {
        "air": True,
        "retime": {"idle": 15},
        "extra": {"needle_tell": {"holds": [7, 7, 6, 6, 14]}, "needle_strike": {"holds": [2, 2, 2]}, "needle_recover": {"holds": [12, 4, 4, 4, 4, 4, 4]}},
    },
    "snow/ram": {
        "retime": {"walk": 10},
        "extra": {"charge_tell": {"holds": [4, 4, 4, 4, 4, 6, 14]}, "charge_strike": {"holds": [4, 4, 4], "loop_from": 0}, "charge_recover": {"holds": [12, 6, 6, 6, 6, 6], "loop_from": 3}},
    },
    "snow/stump": {
        "retime": {"idle": 15},
        "extra": {"bite_tell": {"holds": [6, 6, 5, 5, 14]}, "bite_strike": {"holds": [3, 4, 3]}, "bite_recover": {"holds": [12, 6, 6, 6, 6, 6, 6], "loop_from": 4},
                  "idle_r45": {"holds": [4, 4, 4, 4], "loop_from": 0}},
    },
    # ---- the Forest (behind R52 FOREST ENEMIES). Base clips play by fps and a one-shot holds its last drawing: a tell_fps that leaves the tell clip's last drawing held 8-14 ticks IS the freeze (no code).
    "forest/gold_bloom": {
        "retime": {"idle": 10},
        "extra": {"seed_tell": {"holds": [7, 7, 7, 7, 14]}, "seed_spit": {"holds": [2, 1, 1]}, "seed_recover": {"holds": [12, 4, 4, 4, 4, 4, 4], "loop_from": 4}},
    },
    "forest/hanging_husk": {"retime": {"idle": 10}, "tell_fps": {"tell": 12}},
    "forest/lantern_bloom": {"retime": {"idle": 10}, "tell_fps": {"tell": 15}},
    "forest/logroller": {"retime": {"idle_log": 15, "idle": 15, "walk_log": 10, "walk": 10}, "tell_fps": {"heave": 12}},
    "forest/mawroot": {
        "retime": {"idle": 15},
        "extra": {"bite_tell": {"holds": [6, 6, 5, 5, 14]}, "bite_strike": {"holds": [3, 4, 3]}, "bite_recover": {"holds": [12, 6, 6, 6, 6, 6, 6], "loop_from": 4},
                  "idle_r45": {"holds": [4, 4, 4, 4], "loop_from": 0}},
    },
    "forest/root_thrall": {"retime": {"idle": 15, "walk": 12}, "tell_fps": {"coil": 10}},
    "forest/rot_crow": {
        "retime": {"idle": 15},
        "extra": {"dive_tell": {"holds": [5, 5, 5, 5, 4, 14]}, "dive_strike": {"holds": [4, 6, 6], "loop_from": 1}, "dive_steep": {"holds": [4, 6, 6], "loop_from": 1},
                  "dive_recover": {"holds": [12, 6, 6, 6, 6], "loop_from": 2}, "fly_r45": {"holds": [4, 4, 4, 4], "loop_from": 0}},
    },
    "forest/sap_lurker": {"retime": {"idle": 15}, "tell_fps": {"tell": 10}},
    "forest/burrow_maw": {"retime": {"idle": 15, "walk": 15}},
    "snow/tortoise": {
        "retime": {"idle": 15, "walk": 15},
        "extra": {"snap_tell": {"holds": [6, 6, 5, 5, 14]}, "snap_strike": {"holds": [4, 4, 4]}, "snap_recover": {"holds": [12, 6, 6, 6, 6, 6, 6], "loop_from": 4}},
    },
}


FLAGGED: list[int] = []


def lift(cell_im: Image.Image, row: int) -> Image.Image:
    """Moved so the lowest opaque row is `row` when it sits below it (up) or more than 2 rows above it (down): feet on the anchor row, whole pixels."""
    a = np.array(cell_im.convert("RGBA"))
    ys = np.where(a[..., 3].max(axis=1) > 0)[0]
    if len(ys) == 0:
        return cell_im
    low = int(ys.max())
    if row - 2 <= low <= row:
        return cell_im
    if low > row + 3 or low < row - 5:  # a deliberate pose (a flier, an emerging root, a leap): left alone, the json says "air"
        FLAGGED.append(low - row)
        return cell_im
    b = np.zeros_like(a)
    d = low - (row if low > row else row - 1)  # >0: up by d; <0: down by -d
    if d > 0:
        b[:-d] = a[d:]
    else:
        b[-d:] = a[:d]
    return Image.fromarray(b)


def shift_up(cell_im: Image.Image, n: int) -> Image.Image:
    a = np.array(cell_im.convert("RGBA"))
    b = np.zeros_like(a)
    b[:-n] = a[n:]
    return Image.fromarray(b)


def process_sheet(src_png: Path, dst_png: Path, cell: list[int], anchor: list[int], clips: dict, air: bool) -> int:
    im = Image.open(src_png).convert("RGBA")
    cw, ch = cell
    out = im.copy()
    n_lift = 0
    if not air:
        for cn, cd in clips.items():
            row = int(cd["row"])
            for i in range(int(cd["frames"])):
                box = (i * cw, row * ch, (i + 1) * cw, (row + 1) * ch)
                c = im.crop(box)
                c2 = lift(c, int(anchor[1]))
                if c2 is not c:
                    out.paste(Image.new("RGBA", (cw, ch), (0, 0, 0, 0)), box)
                    out.alpha_composite(c2, (box[0], box[1]))
                    n_lift += 1
    dst_png.parent.mkdir(parents=True, exist_ok=True)
    out.save(dst_png)
    return n_lift


def trim_extra(png: Path, e: dict) -> None:
    """Crops every cell of an extra sheet to the union box of its drawings (+ 1 px), keeping the anchor on the feet; updates e["cell"] / e["anchor"] (nothing is resampled: the cheaper pass only moves whole cells)."""
    im = Image.open(png).convert("RGBA")
    cw, ch = e["cell"]
    ax, ay = e.get("anchor", [cw // 2, ch])
    cells = {}
    x0 = y0 = 10 ** 6
    x1 = y1 = -1
    for cn, cd in e["clips"].items():
        row = int(cd["row"])
        for i in range(int(cd["frames"])):
            c = im.crop((i * cw, row * ch, (i + 1) * cw, (row + 1) * ch))
            cells[(cn, i)] = c
            b = c.getchannel("A").getbbox()
            if b:
                x0, y0, x1, y1 = min(x0, b[0]), min(y0, b[1]), max(x1, b[2]), max(y1, b[3])
    x0, y0 = max(0, x0 - 1), max(0, y0 - 1)
    x1, y1 = min(cw, x1 + 1), min(ch, max(y1, ay + 1) + 1)
    nw, nh = x1 - x0, y1 - y0
    if nw * nh >= cw * ch:
        return
    cols = max(int(cd["frames"]) for cd in e["clips"].values())
    rows = max(int(cd["row"]) for cd in e["clips"].values()) + 1
    out = Image.new("RGBA", (cols * nw, rows * nh), (0, 0, 0, 0))
    for (cn, i), c in cells.items():
        out.alpha_composite(c.crop((x0, y0, x1, y1)), (i * nw, int(e["clips"][cn]["row"]) * nh))
    out.save(png)
    e["cell"] = [nw, nh]
    e["anchor"] = [ax - x0, ay - y0]


def main() -> None:
    world, name = sys.argv[1], sys.argv[2]
    key = f"{world}/{name}"
    spec = SPEC[key]
    src_dir = ROOT / "assets/enemies" / world / name
    dst_dir = ROOT / "assets/enemies_r52" / world / name
    j = json.loads((src_dir / f"{name}.json").read_text(encoding="utf-8"))
    air = bool(spec.get("air", False))
    if air:
        j["air"] = True  # a flier / hoverer: the enemy step does not hold its feet to the anchor row
    old = dst_dir / f"{name}.json"
    if old.exists() and json.loads(old.read_text(encoding="utf-8")).get("r52_bar") == "full":
        sys.exit(f"{key}: already at the FULL bar (tools/r52e/{name}52.py): the cheaper pass never overwrites it")
    dst_dir.mkdir(parents=True, exist_ok=True)
    FLAGGED.clear()
    lifted = process_sheet(src_dir / f"{name}.png", dst_dir / f"{name}.png", j["cell"], j["anchor"], j["clips"], air)
    for e in j.get("extra", []):
        lifted += process_sheet(src_dir / e["png"], dst_dir / e["png"], e["cell"], e.get("anchor", j["anchor"]), e["clips"], air)
    if FLAGGED and not air:
        j["air"] = True  # some drawings sit 4+ px off the anchor row on purpose: the enemy step does not hold this one's feet
        print("  note:", len(FLAGGED), "drawings are deliberately off the anchor row (", sorted(set(FLAGGED))[:6], ") -> air")
    # retime the base loops (4+ drawings only)
    for cn, fps in spec.get("retime", {}).items():
        cd = j["clips"][cn]
        assert int(cd["frames"]) >= 4 and cd["loop"], (cn, "needs 4+ drawings and a loop")
        cd["fps"] = int(fps)
    for cn, fps in spec.get("tell_fps", {}).items():
        cd = j["clips"][cn]
        assert int(cd["frames"]) >= 4 and not cd["loop"], (cn, "a one-shot tell with 4+ drawings")
        cd["fps"] = int(fps)
    # the 1 px breath (a 2-drawing idle becomes 4 drawings: A, A up 1 px, B, B up 1 px)
    br = spec.get("breath")
    if br:
        cn = br["clip"]
        cd = j["clips"][cn]
        assert int(cd["frames"]) == 2
        sheet = Image.open(dst_dir / f"{name}.png").convert("RGBA")
        cw, ch = j["cell"]
        row = int(cd["row"])
        A = sheet.crop((0, row * ch, cw, (row + 1) * ch))
        B = sheet.crop((cw, row * ch, 2 * cw, (row + 1) * ch))
        new = [A, shift_up(A, 1), B, shift_up(B, 1)]
        # the base sheet must be wide enough for 4 cells: widen it if not
        if sheet.width < 4 * cw:
            wide = Image.new("RGBA", (4 * cw, sheet.height), (0, 0, 0, 0))
            wide.alpha_composite(sheet, (0, 0))
            sheet = wide
        for i, f in enumerate(new):
            sheet.paste(Image.new("RGBA", (cw, ch), (0, 0, 0, 0)), (i * cw, row * ch))
            sheet.alpha_composite(f, (i * cw, row * ch))
        sheet.save(dst_dir / f"{name}.png")
        cd["frames"] = 4
        cd["fps"] = 15
        cd["loop"] = True
        cd["holds"] = list(br["holds"])
        cd["raw"] = True
        cd["freeze"] = [i for i, h in enumerate(br["holds"]) if h > 4]
    # the redone attack clips: raw tick holds
    for ex in j.get("extra", []):
        for cn, cd in ex["clips"].items():
            sp = spec.get("extra", {}).get(cn)
            if sp is None:
                continue
            assert len(sp["holds"]) == int(cd["frames"]), (cn, len(sp["holds"]), cd["frames"])
            cd["holds"] = list(sp["holds"])
            cd["raw"] = True
            if "loop_from" in sp:
                cd["loop_from"] = int(sp["loop_from"])
            elif "loop_from" in cd:
                del cd["loop_from"]
    base_e = {"cell": j["cell"], "anchor": j["anchor"], "clips": j["clips"]}
    trim_extra(dst_dir / f"{name}.png", base_e)  # the base sheet too (its clips share one cell)
    j["cell"], j["anchor"] = base_e["cell"], base_e["anchor"]
    for ex in j.get("extra", []):  # the first-use cost follows the cell area (EnemyArt walks every pixel of every drawing twice): trim each extra sheet's cell to what is drawn
        trim_extra(dst_dir / ex["png"], ex)
    j["r52_bar"] = "cheap"
    j["_about"] = "Run 52 lane E: the cheaper pass (tools/r52e/cheap_pass.py): the shipped drawings, retimed (4+ drawing loops), raw holds with a freeze and an end pose, feet lifted to the anchor row."
    (dst_dir / f"{name}.json").write_text(json.dumps(j, indent=1) + "\n", encoding="utf-8", newline="\n")
    print(key, "feet lifted in", lifted, "drawings;", "breath" if br else "", "retime", spec.get("retime", {}))


if __name__ == "__main__":
    main()
