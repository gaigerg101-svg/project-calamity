"""Run 52 lane E: the Cairn Warden to Rimefang's standard (grown from tools/r45m/rigs/warden.py, same rig: cap + lid + body on the ONE approved drawing).
python tools/r52e/warden52.py [--write]
  base sheet (64 x 64, anchor 32,62): idle 8 drawings x 4 ticks (the seam's ember breathes, the cap stone rocks); the shipped tell / attack / open clips are kept
  extra sheet (64 x 80, anchor 32,78): beam_tell 13 drawings = 60 ticks (gather, the lid lifts on a gap that goes dark red -> red -> white-hot, a 12-tick freeze), beam_fire 4 (the slam + flare,
    then a 3-drawing flicker loop at 4 ticks), beam_open 14 = 64 (a 12-tick end pose with the heart open and warm, it closes in 10 steps, a 3-drawing settle at 4 ticks: the heart is still a dim
    ember while it settles, the data keeps it open for the whole 64), hurt 4, death 8
All holds are RAW ticks. tell 60 / active 24 / recover 64, rect, knock = the shipped numbers (tests/r52_e_warden_data_test.gd).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "tools" / "r45m"))
sys.path.insert(0, str(ROOT / "tools" / "r45m" / "rigs"))
import clipkit as ck  # noqa: E402
sys.path.insert(0, str(Path(__file__).resolve().parent))
from trim import trim_sheet  # noqa: E402
import warden as w45  # noqa: E402  (the R45 rig: its main() does not run on import)
from PIL import Image  # noqa: E402

SHIP = ROOT / "assets/enemies/snow/warden"
OUT = ROOT / "assets/enemies_r52/snow/warden"
WORK = ROOT / "proofs/r52/e/work/warden"
PROOF = ROOT / "proofs/r52/e/warden"
OY = w45.OY
CELL = w45.CELL
ANCHOR = w45.ANCHOR
CELL_B = (64, 64)
ANCHOR_B = (32, 62)
RED, CRIMSON, RED_DK, HOT, WHITE_HOT, CORE = w45.RED, w45.CRIMSON, w45.RED_DK, w45.HOT, w45.WHITE_HOT, w45.CORE
GAP_X0, GAP_X1 = w45.GAP_X0, w45.GAP_X1
# the shipped seam's warm ramp, darkest to brightest (its own colours): a pulse of +-n steps along it
SEAM_RAMP = [(106, 46, 16), (164, 93, 50), (224, 138, 20), (255, 180, 48), (246, 232, 140)]
STONE = [(0x5a, 0x6a, 0x8a), (0x8a, 0x9a, 0xb4), (0xc8, 0xd8, 0xff)]


def fr(lid=(0, 0, 0), cap=(0, 0, 0), gap="", seam=0.0, flare=0, pulse=0, chips=None, white=False) -> dict:
    """lid = (dy, dx, rot), cap = (dy, dx, rot): relative to the idle drawing. pulse: steps along the seam's warm ramp (idle). chips: [(x, y), ...] stone chips (cell coords before the OY shift)."""
    d = w45.fr(lid[0], lid[1], lid[2], cap[0], cap[1], cap[2], gap, seam, flare)
    d["_pulse"] = pulse
    d["_chips"] = chips or []
    d["_white"] = white
    return d


IDLE_CAP = [(0, 0), (0, 0), (0, 1), (-1, 1), (-1, 1), (-1, 0), (-1, 0), (0, 0)]  # (dy, dx)
IDLE_PULSE = [0, 1, 2, 2, 1, 0, -1, -1]
IDLE = [fr(cap=(IDLE_CAP[i][0], IDLE_CAP[i][1], 0), pulse=IDLE_PULSE[i]) for i in range(8)]
IDLE_H = [4] * 8

TELL = [
    fr((1, 0, 0), (1, 0, 0), "", 0.2, pulse=1),
    fr((1, 0, 0.5), (1, 0, 1), "", 0.3, pulse=2),
    fr((0, 0, 0), (0, 0, 0), "", 0.5),
    fr((-1, 0, -0.5), (0, 1, -1), "dark", 0.6),
    fr((-2, 0, -1.0), (-1, 0, -2), "dark", 0.8),
    fr((-3, 0, -1.0), (-1, -1, -3), "red", 0.9),
    fr((-4, 1, -1.5), (-1, 0, -4), "red", 1.0),
    fr((-5, 0, -1.5), (-2, 1, -5), "red", 1.0),
    fr((-6, -1, -2.0), (-2, 0, -6), "hot", 1.0),
    fr((-6, 1, -2.5), (-2, -1, -7), "hot", 1.0),
    fr((-7, 0, -2.5), (-3, 1, -7), "hot", 1.0),
    fr((-6, -1, -2.0), (-2, 0, -6), "hot", 1.0),
    fr((-7, 0, -2.5), (-3, 0, -8), "hot", 1.0),
]
TELL_H = [4] * 12 + [12]

STRIKE = [
    fr((-2, 0, 0.5), (1, 0, 1), "white", 1.0, 3),
    fr((-5, 1, -1.5), (0, 1, -4), "white", 1.0, 2),
    fr((-3, -1, -0.5), (1, -1, -2), "white", 1.0, 1),
    fr((-4, 0, -1.0), (0, 0, -3), "white", 1.0, 2),
]
STRIKE_H = [2, 4, 4, 4]

RECOVER = [
    fr((-3, 0, 1.0), (1, 0, 2), "warm_hi"),
    fr((-3, 0, 0.5), (0, 0, 1), "warm_hi"),
    fr((-3, 0, 0.5), (0, 0, 1), "warm"),
    fr((-3, 0, 0.0), (0, 0, 0), "warm"),
    fr((-2, 0, 0.0), (0, 0, 0), "warm"),
    fr((-2, 1, 0.0), (0, 1, 0), "warm"),
    fr((-2, 0, 0.0), (0, 0, 0), "warm_dk"),
    fr((-2, -1, 0.0), (0, -1, 0), "warm_dk"),
    fr((-1, 0, 0.0), (0, 0, 0), "warm_dk"),
    fr((-1, 1, 0.0), (0, 1, 0), "warm_dk"),
    fr((-1, 0, 0.0), (1, 0, 0), "warm_dk"),
    fr((-1, 0, 0.0), (0, 0, 0), "warm_dk"),            # 11-13 the settle: a dim ember while it rocks (the data keeps the heart open to the last tick)
    fr((0, 0, 0.0), (0, 0, 0), "", 0.0, pulse=1),
    fr((-1, 0, 0.0), (0, 1, 0), "warm_dk"),
]
RECOVER_H = [12] + [4] * 13

HURT = [
    fr((0, -2, -1.5), (-2, -3, -8), "", 0.0, pulse=3, chips=[(50, 20), (53, 24), (52, 29)], white=True),
    fr((0, -3, -2.0), (-3, -5, -12), "", 0.0, pulse=3, chips=[(53, 17), (56, 22), (55, 30), (57, 26)]),
    fr((0, -1, -1.0), (-1, -2, -5), "", 0.0, pulse=2, chips=[(57, 19), (58, 28)]),
    fr((0, 0, -0.5), (0, -1, -2), "", 0.0, pulse=1),
]
HURT_H = [4, 4, 4, 4]
HURT_B = [  # a blow from behind: the lid and cap are shoved FORWARD (the chips fly from the rear of the slab)
    fr((0, 2, 1.5), (-2, 3, 8), "", 0.0, pulse=3, chips=[(14, 20), (11, 24), (12, 29)], white=True),
    fr((0, 3, 2.0), (-3, 5, 12), "", 0.0, pulse=3, chips=[(11, 17), (8, 22), (9, 30), (7, 26)]),
    fr((0, 1, 1.0), (-1, 2, 5), "", 0.0, pulse=2, chips=[(7, 19), (6, 28)]),
    fr((0, 0, 0.5), (0, 1, 2), "", 0.0, pulse=1),
]

DEATH = [
    fr((0, -3, -2.0), (-3, -5, -12), "", 0.0, pulse=4, chips=[(53, 17), (56, 22), (55, 30)], white=True),
    fr((-2, -2, -3.0), (-8, 3, 15), "white", 1.0, 0, chips=[(40, 4), (44, 8), (30, 2)]),
    fr((-3, -4, -6.0), (-10, 9, 35), "white", 1.0, 0, chips=[(48, 2), (42, 0), (52, 8)]),
    fr((-1, -4, -8.0), (-6, 11, 55), "hot", 0.0, 0),
    fr((2, -5, -10.0), (2, 12, 80), "red", 0.0, 0),
    fr((4, -5, -12.0), (10, 12, 95), "dark", 0.0, 0),
    fr((6, -5, -13.0), (16, 11, 105), "", 0.0, 0),
    fr((7, -5, -14.0), (17, 11, 108), "", 0.0, 0),
]
DEATH_H = [4] * 8


def seam_shift(f: "ck.Frame", box: tuple[int, int, int, int], steps: int) -> None:
    """The seam's orange pixels walk `steps` along their own warm ramp (a breath of the ember); a step past the ends is clamped."""
    def fn(r: int, g: int, b: int):
        if not (r > g + 40 and r > 90):
            return None
        best = min(range(len(SEAM_RAMP)), key=lambda i: sum((a - c) ** 2 for a, c in zip(SEAM_RAMP[i], (r, g, b))))
        return SEAM_RAMP[max(0, min(len(SEAM_RAMP) - 1, best + steps))]
    f.recolour(box, fn)


def main() -> None:
    write = "--write" in sys.argv
    src = ck.source_png(SHIP / "warden.png", (64, 64), 0, 0, CELL, (0, OY), WORK / "src_idle.png")
    rel = str(src.relative_to(ROOT)).replace("\\", "/")
    ck.use_source_colours(src)
    groups = [("idle", IDLE), ("beam_tell", TELL), ("beam_fire", STRIKE), ("beam_open", RECOVER), ("hurt", HURT), ("hurt_back", HURT_B), ("death", DEATH)]
    frames: list[dict] = []
    names: list[str] = []
    for nm, fl in groups:
        frames += fl
        names += [nm] * len(fl)
    baked = ck.bake(w45.rig(rel, frames), WORK / "bake")
    out: dict[str, list[Image.Image]] = {n: [] for n, _ in groups}
    for i, (nm, im) in enumerate(zip(names, baked)):
        f = ck.Frame(im)
        p = frames[i]
        lid_dy = int(round(p["lid"]["dy"]))
        lid_dx = int(round(p["lid"]["dx"]))
        pulse = int(p.get("_pulse", 0))
        if pulse:
            seam_shift(f, (6, 14 + lid_dy + OY, 54, 34 + lid_dy + OY), pulse)
        k = float(p["_seam"])
        if k > 0:  # the shipped orange band goes toward crimson as the tell builds
            def seam_recolour(r: int, g: int, b: int, k=k):
                if r > g + 40 and r > 120:
                    lum = r + g
                    ramp = RED if lum > 330 else (CRIMSON if lum > 230 else RED_DK)
                    return ramp if k >= 0.7 or lum % 3 != 0 else None
                return None
            f.recolour((6, 14 + lid_dy + OY, 54, 34 + lid_dy + OY), seam_recolour)
        if p.get("_white"):  # a blow lights the seam white-hot for the first drawing
            f.recolour((6, 14 + lid_dy + OY, 54, 34 + lid_dy + OY), lambda r, g, b: CORE if (r > g + 40 and r > 90) else None)
        if p["_gap"] and lid_dy < 0:
            n = -lid_dy
            y_top = 35 + OY + lid_dy + 1
            for r, col in enumerate(w45.pick_rows(p["_gap"], n)):
                y = y_top + r
                f.rect(GAP_X0 + lid_dx, y, GAP_X1 - GAP_X0, 1, col)
                f.put(GAP_X0 - 1 + lid_dx, y, ck.INK)
                f.put(GAP_X1 + lid_dx, y, ck.INK)
        if p["_flare"]:
            fl = int(p["_flare"])
            y_mid = 35 + OY + lid_dy // 2 + 1
            L = 7 + fl * 3
            for j in range(L):
                x = GAP_X1 + 1 + j
                half = max(0, round((2 + fl) * (1 - j / L)))
                for dy in range(-half, half + 1):
                    col = WHITE_HOT if abs(dy) * 3 <= half else (HOT if abs(dy) * 3 <= 2 * half else RED)
                    f.put(x, y_mid + dy, col, under=True)
        for (cx, cy) in p.get("_chips", []):  # stone chips thrown off by a blow / the collapse (whole pixels, the stone's own ramp)
            for q, (dx, dy) in enumerate([(0, 0), (1, 0), (0, 1)]):
                f.put(cx + dx, cy + OY + dy, STONE[(cx + cy + q) % 3])
        out[nm].append(f.done())
    # idle goes back to the shipped 64 x 64 cell (headroom rows are empty: the cap rocks 1 px)
    base_idle: list[Image.Image] = []
    for im in out["idle"]:
        a = im.crop((0, OY, 64, OY + 64))
        assert im.crop((0, 0, 64, OY)).getchannel("A").getbbox() is None, "idle pixels in the headroom"
        base_idle.append(a)
    hold_of = {"idle": IDLE_H, "beam_tell": TELL_H, "beam_fire": STRIKE_H, "beam_open": RECOVER_H, "hurt": HURT_H, "hurt_back": HURT_H, "death": DEATH_H}
    ck.contact_sheet(out, PROOF / "warden_r52_3x.png", PROOF / "warden_r52_sil_3x.png", holds=hold_of)
    for nm, frs in out.items():
        print(nm, len(frs), "min neighbour diff %", round(min(ck.diff_pct(frs[i], frs[(i + 1) % len(frs)]) for i in range(len(frs) - (0 if nm == "idle" else 1))), 1), "ticks", sum(hold_of[nm]))
    if write:
        OUT.mkdir(parents=True, exist_ok=True)
        ship_j = json.loads((SHIP / "warden.json").read_text(encoding="utf-8"))
        src_sheet = Image.open(SHIP / "warden.png").convert("RGBA")
        keep = {nm: [src_sheet.crop((i * 64, int(cd["row"]) * 64, (i + 1) * 64, (int(cd["row"]) + 1) * 64)) for i in range(int(cd["frames"]))] for nm, cd in ship_j["clips"].items()}
        base_all: dict[str, list[Image.Image]] = {}
        meta: dict[str, dict] = {}
        for nm in ("idle", "tell", "attack", "open"):  # hurt / death: the extra sheet overrides the base names (not loaded twice)
            if nm == "idle":
                base_all[nm] = base_idle
                meta[nm] = {"fps": 15, "loop": True, "holds": IDLE_H, "raw": True}
            else:
                base_all[nm] = keep[nm]
                meta[nm] = {"fps": int(ship_j["clips"][nm]["fps"]), "loop": bool(ship_j["clips"][nm]["loop"])}
        entry = ck.write_extra_sheet(OUT / "warden.png", base_all, CELL_B, ANCHOR_B, meta)
        base_json = {"cell": list(CELL_B), "anchor": list(ANCHOR_B), "clips": entry["clips"], "r52_bar": "full",
                     "_about": "Run 52 lane E: tools/r52e/warden52.py. idle is rig-baked on the ONE approved drawing (4 ticks a drawing); the beam clips, hurt and death are in the extra sheet."}
        for nm2, cd2 in base_json["clips"].items():
            if nm2 != "idle":
                cd2.pop("holds", None)
            else:
                cd2["freeze"] = []
        xclips, xcell, xanchor = trim_sheet({"beam_tell": out["beam_tell"], "beam_fire": out["beam_fire"], "beam_open": out["beam_open"], "hurt": out["hurt"], "hurt_back": out["hurt_back"], "death": out["death"]}, ANCHOR)
        extra = ck.write_extra_sheet(OUT / "warden_r52.png", xclips, xcell, xanchor,
                                     {"beam_tell": {"holds": TELL_H, "fps": 10, "loop": False, "raw": True},
                                      "beam_fire": {"holds": STRIKE_H, "fps": 10, "loop": True, "raw": True, "loop_from": 1},
                                      "beam_open": {"holds": RECOVER_H, "fps": 10, "loop": False, "raw": True, "loop_from": 11},
                                      "hurt": {"holds": HURT_H, "fps": 15, "loop": False},
                                      "hurt_back": {"holds": HURT_H, "fps": 15, "loop": False},
                                      "death": {"holds": DEATH_H, "fps": 15, "loop": False}})
        base_json["extra"] = [extra]
        (OUT / "warden.json").write_text(json.dumps(base_json, indent=1) + "\n", encoding="utf-8", newline="\n")
        print("wrote", OUT)


if __name__ == "__main__":
    main()
