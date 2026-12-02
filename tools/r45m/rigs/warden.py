"""Run 45 lane M: the Cairn Warden's beam, authored on the rig: the three top stones (the LID) lift off the lower stones on a glowing gap that is the beam's mouth (it sits at the
beam's own height: data r40_sweep 18-28 px over the floor = rows 34-44 of the cell), the cap stone tilts, the gap goes from dark red to white-hot; the strike is the lid slamming
back over a white-hot muzzle with a forward flare (the smear); the recovery is the heart gap held open (warm light) and closing.
python tools/r45m/rigs/warden.py [--write]
"""
from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import clipkit as ck  # noqa: E402
from PIL import Image  # noqa: E402

ROOT = ck.ROOT
SHEET = ROOT / "assets/enemies/snow/warden/warden.png"
SHEET_JSON = ROOT / "assets/enemies/snow/warden/warden.json"
WORK = ROOT / "proofs/r45/m/work/warden"
PROOF = ROOT / "proofs/r45/m/warden"
OY = 16  # headroom: the lid and cap lift up to 10 px above the idle top (y 3)
CELL = (64, 64 + OY)
ANCHOR = (32, 62 + OY)

RED = (0xff, 0x3b, 0x2f)
CRIMSON = (0xe0, 0x31, 0x4a)
RED_DK = (0x7a, 0x3f, 0x48)
HOT = (0xff, 0x5a, 0x5a)
WHITE_HOT = (0xff, 0xd8, 0xc0)
CORE = (0xff, 0xf4, 0xea)
WARM = (0xf0, 0x9a, 0x3a)  # the open heart: warm, never the parry gold
WARM_HI = (0xff, 0xd0, 0x8a)
WARM_DK = (0x8a, 0x4a, 0x1a)

GAP_X0, GAP_X1 = 18, 46  # the mouth's width (the stack at the seam is x 17-47)
SEAM_Y0, SEAM_Y1 = 24 + OY, 28 + OY  # the shipped glowing band between the second and third stone (it rides with the lid)


def rig(src_rel: str, frames: list[dict]) -> dict:
    return {
        "source": src_rel,
        "keep_source_colours": True,
        "parts": [
            {"name": "cap", "poly": [[22, 1 + OY], [48, 1 + OY], [48, 15.4 + OY], [22, 15.4 + OY]], "colours": "any", "pivot": [34, 15.5 + OY], "parent": "lid", "z": 3},
            {"name": "lid", "poly": [[6, 15.5 + OY], [52, 15.5 + OY], [52, 35.4 + OY], [6, 35.4 + OY]], "colours": "any", "pivot": [32, 35.5 + OY], "parent": None, "z": 2},
            {"name": "body", "poly": None, "pivot": [32, 62 + OY], "parent": None, "z": 1},
        ],
        "frames": frames,
    }


def fr(lid_dy: float, lid_dx: float = 0, lid_rot: float = 0, cap_dy: float = 0, cap_dx: float = 0, cap_rot: float = 0, gap: str = "", seam: float = 0.0, flare: int = 0) -> dict:
    return {"lid": {"dy": lid_dy, "dx": lid_dx, "rot": lid_rot}, "cap": {"dy": cap_dy, "dx": cap_dx, "rot": cap_rot}, "_gap": gap, "_seam": seam, "_flare": flare}


TELL = [
    fr(0, seam=0.2), fr(-1, 0, -0.5, -0, 1, 0, "dark", 0.5), fr(-3, 0, -1.0, -1, 0, -2, "red", 0.8), fr(-5, 0, -1.5, -1, -1, -4, "red", 1.0),
    fr(-6, 1, -2.0, -2, 1, -6, "hot", 1.0), fr(-6, -1, -2.5, -2, -1, -7, "hot", 1.0),
]
STRIKE = [fr(-2, 0, 0.5, 1, 0, 1, "white", 1.0, 3), fr(-5, 1, -1.5, 0, 1, -4, "white", 1.0, 2), fr(-3, -1, -0.5, 1, -1, -2, "white", 1.0, 1)]
RECOVER = [fr(-3, 0, 1.0, 1, 0, 2, "warm", 0.0), fr(-3, 0, 0.5, 0, 0, 1, "warm_hi", 0.0), fr(-2, 0, 0.0, 0, 0, 0, "warm", 0.0), fr(-2, 1, 0.0, 0, 1, 0, "warm_dk", 0.0), fr(-1, 0, 0.0, 0, 0, 0, "warm_dk", 0.0), fr(0, 0, 0, 0, 0, 0, "", 0.0)]
HOLDS = {"beam_tell": [10, 10, 10, 10, 10, 10], "beam_fire": [4, 5, 5], "beam_open": [12, 12, 12, 10, 10, 8]}
META = {"beam_tell": {"holds": HOLDS["beam_tell"], "fps": 10, "loop": False}, "beam_fire": {"holds": HOLDS["beam_fire"], "fps": 10, "loop": True, "loop_from": 1, "raw": True},
        "beam_open": {"holds": HOLDS["beam_open"], "fps": 10, "loop": False}}

GAP_ROWS = {  # ramp rows of the gap from the top (under the lid) to the bottom (on the lower stone)
    "dark": [RED_DK, RED_DK, CRIMSON], "red": [RED_DK, CRIMSON, RED, RED, CRIMSON, RED_DK], "hot": [RED_DK, CRIMSON, RED, HOT, HOT, RED, CRIMSON, RED_DK],
    "white": [RED_DK, RED, HOT, WHITE_HOT, CORE, CORE, WHITE_HOT, HOT, RED, RED_DK], "warm": [WARM_DK, WARM, WARM_HI, WARM_HI, WARM, WARM_DK], "warm_hi": [WARM, WARM_HI, CORE, CORE, WARM_HI, WARM], "warm_dk": [WARM_DK, WARM, WARM_DK],
}


def pick_rows(kind: str, n: int) -> list[tuple[int, int, int]]:
    ramp = GAP_ROWS[kind]
    if n <= 0:
        return []
    out = []
    for i in range(n):
        out.append(ramp[min(len(ramp) - 1, round(i * (len(ramp) - 1) / max(1, n - 1)))])
    return out


def main() -> None:
    write = "--write" in sys.argv
    src = ck.source_png(SHEET, (64, 64), 0, 0, CELL, (0, OY), WORK / "src_idle.png")
    rel = str(src.relative_to(ROOT)).replace("\\", "/")
    ck.use_source_colours(src)
    frames = TELL + STRIKE + RECOVER
    baked = ck.bake(rig(rel, frames), WORK / "bake")
    names = ["beam_tell"] * len(TELL) + ["beam_fire"] * len(STRIKE) + ["beam_open"] * len(RECOVER)
    out: dict[str, list[Image.Image]] = {"beam_tell": [], "beam_fire": [], "beam_open": []}
    for i, (nm, im) in enumerate(zip(names, baked)):
        f = ck.Frame(im)
        p = frames[i]
        lid_dy = int(round(p["lid"]["dy"]))
        # the shipped orange seam band rides with the lid: recolour it toward crimson as the tell builds (seam = 0..1)
        k = float(p["_seam"])
        if k > 0:
            def seam_recolour(r: int, g: int, b: int, k=k):
                if r > g + 40 and r > 120:  # an orange pixel of the band
                    lum = r + g
                    ramp = RED if lum > 330 else (CRIMSON if lum > 230 else RED_DK)
                    return ramp if k >= 0.7 or lum % 3 != 0 else None
                return None
            f.recolour((6, 14 + lid_dy + OY, 54, 34 + lid_dy + OY), seam_recolour)
        # the gap: between the lid's underside and the lower stone's top, at the beam's own height
        if p["_gap"] and lid_dy < 0:
            n = -lid_dy
            y_top = 35 + OY + lid_dy + 1  # the row under the lid's bottom edge
            rows = pick_rows(p["_gap"], n)
            for r, col in enumerate(rows):
                y = y_top + r
                f.rect(GAP_X0, y, GAP_X1 - GAP_X0, 1, col)
                f.put(GAP_X0 - 1, y, ck.INK)
                f.put(GAP_X1, y, ck.INK)
        # the smear of the strike: a pale flare thrown forward from the mouth (the front is +x; the sprite mirrors with the enemy)
        if p["_flare"]:
            fl = int(p["_flare"])
            y_mid = 35 + OY + lid_dy // 2 + 1
            L = 7 + fl * 3
            for j in range(L):  # a solid tapered flare: white-hot core, hot, red edge; it narrows to a point
                x = GAP_X1 + 1 + j
                half = max(0, round((2 + fl) * (1 - j / L)))
                for dy in range(-half, half + 1):
                    col = WHITE_HOT if abs(dy) * 3 <= half else (HOT if abs(dy) * 3 <= 2 * half else RED)
                    f.put(x, y_mid + dy, col, under=True)
        out[nm].append(f.done())
    ck.contact_sheet(out, PROOF / "warden_r45_3x.png", PROOF / "warden_r45_sil_3x.png", holds=HOLDS)
    ck.animatic_gif([(out["beam_tell"], HOLDS["beam_tell"]), (out["beam_fire"], HOLDS["beam_fire"] * 3), (out["beam_open"], HOLDS["beam_open"])], PROOF / "warden_r45_animatic.gif")
    for nm, frs in out.items():
        print(nm, len(frs), "min neighbour diff %", round(min(ck.diff_pct(frs[i], frs[i + 1]) for i in range(len(frs) - 1)), 1))
    if write:
        entry = ck.write_extra_sheet(ROOT / "assets/enemies/snow/warden/warden_r45.png", out, CELL, ANCHOR, META)
        ck.merge_extra(SHEET_JSON, entry)
        print("wrote the extra sheet and the clip table")


if __name__ == "__main__":
    main()
