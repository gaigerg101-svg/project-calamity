"""Run 45 lane M: the Warden's beam from the PixelLab skeleton take (animate_with_skeleton_v3 on tools/r45m/pl_warden.py's skeletons, 64 x 80 cells, 15 frames: tell 6, fire 3, open 6; a 14-frame
take has 5 open frames), dressed: the seam's ember goes crimson as the tell builds and the gap the lifted stones leave is filled with the beam's glow (found per frame), the fire frames get
a solid tapered flare out of the mouth, the open frames brighten the heart.
python tools/r45m/rigs/warden_pl.py <dir with f_00..f_NN.png> [--write]
"""
from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import clipkit as ck  # noqa: E402
import warden as wd  # noqa: E402
from PIL import Image  # noqa: E402

RED, CRIMSON, RED_DK, HOT, WHITE_HOT, CORE = wd.RED, wd.CRIMSON, wd.RED_DK, wd.HOT, wd.WHITE_HOT, wd.CORE
WARM, WARM_HI, WARM_DK = wd.WARM, wd.WARM_HI, wd.WARM_DK


def is_ember(p: tuple) -> bool:
    r, g, b = p[:3]
    return p[3] > 0 and r > g + 35 and r > 140 and b < 120


def gap_rows(px, w: int, h: int) -> list[int]:
    """Rows (y) of the transparent gap the lifted stones leave in the stack's middle columns (22..41), between y 28 and y 66."""
    col = [any(px[x, y][3] > 0 for x in range(22, 42)) for y in range(h)]
    ys = [y for y in range(h) if col[y]]
    if not ys:
        return []
    out = []
    for y in range(max(28, ys[0] + 6), min(66, ys[-1] - 6)):
        if not col[y]:
            out.append(y)
    return out


def lift_more(im: Image.Image, nm: str, idx: int, path: Path) -> Image.Image:
    """The PixelLab lid lifts 3-4 px; the lead wants 6-8 and a tilting top stone. The frame is cut at the stack's seams (the lid's underside from the detected gap, else y 51; the cap at 20 px above)
    and the rig lifts the lid and tilts the cap by the Warden rig's own curve (tools/r45m/rigs/warden.py x 1.2): whole drawings, RotSprite, source colours kept."""
    tab = {"beam_tell": wd.TELL, "beam_fire": wd.STRIKE, "beam_open": wd.RECOVER}[nm]
    p = tab[idx]
    k = 0.8 if nm == "beam_open" else 1.2
    target = abs(p["lid"]["dy"]) * k
    f0 = ck.Frame(im)
    gr = gap_rows(f0.px, im.width, im.height)
    cut2 = float(gr[0]) if gr else wd.OY + 35.4
    realised = wd.OY + 35.4 - cut2
    extra = max(0.0, target - realised)
    caprot = float(p["cap"]["rot"]) * 1.3
    if extra < 0.6 and abs(caprot) < 1.5:
        return im
    cut1 = cut2 - 19.9
    im.save(path)
    rg = wd.rig(str(path.relative_to(wd.ROOT)).replace("\\", "/"), [wd.fr(-round(extra), float(p["lid"]["dx"]), float(p["lid"]["rot"]), 0, float(p["cap"]["dx"]), caprot)])
    rg["parts"][0]["poly"] = [[22, cut1 - 14.5], [48, cut1 - 14.5], [48, cut1], [22, cut1]]
    rg["parts"][0]["pivot"] = [34, cut1]
    rg["parts"][1]["poly"] = [[6, cut1], [52, cut1], [52, cut2], [6, cut2]]
    rg["parts"][1]["pivot"] = [32, cut2]
    return ck.bake(rg, path.parent / ("bake_" + path.stem))[0]


def main() -> None:
    d = Path(sys.argv[1])
    write = "--write" in sys.argv
    src = wd.WORK / "src_idle.png"
    ck.use_source_colours(src)
    files = sorted(d.glob("f_*.png"))
    n_open = len(files) - 9
    counts = {"beam_tell": 6, "beam_fire": 3, "beam_open": n_open}
    raw = [Image.open(f).convert("RGBA") for f in files]
    names = [k for k, n in counts.items() for _ in range(n)]
    out: dict[str, list[Image.Image]] = {k: [] for k in counts}
    tell_glow = [0.2, 0.5, 0.8, 1.0, 1.0, 1.0]
    wk = wd.WORK / "pl_lift"
    wk.mkdir(parents=True, exist_ok=True)
    for i, (nm, im) in enumerate(zip(names, raw)):
        idx = len(out[nm])
        im = lift_more(im, nm, idx, wk / f"f_{i:02d}.png")
        f = ck.Frame(im)
        px, (W, H) = f.px, im.size
        glow = tell_glow[idx] if nm == "beam_tell" else (1.0 if nm == "beam_fire" else 0.0)
        # the ember seam: crimson as the tell builds / the strike holds it; in the open frames the heart brightens then cools
        for y in range(H):
            for x in range(W):
                p = px[x, y]
                if is_ember(p):
                    lum = p[0] + p[1]
                    if glow > 0:
                        f.put(x, y, RED if lum > 330 else (CRIMSON if lum > 230 else RED_DK))
                    elif nm == "beam_open" and idx <= 2:
                        f.put(x, y, WARM_HI if lum > 330 else WARM)
        gr = gap_rows(px, W, H)
        if gr and nm in ("beam_tell", "beam_fire", "beam_open"):
            kind = "white" if nm == "beam_fire" else (("warm" if idx <= 3 else "warm_dk") if nm == "beam_open" else ("hot" if glow >= 1.0 else ("red" if glow >= 0.8 else "dark")))
            rows = wd.pick_rows(kind, len(gr))
            # the gap spans the stack's width at those rows: the opaque extent just above and below it
            for yy, col in zip(gr, rows):
                xs = [x for x in range(W) if px[x, gr[0] - 1][3] > 0 or px[x, gr[-1] + 1][3] > 0]
                if xs:
                    for x in range(min(xs) + 1, max(xs)):
                        f.put(x, yy, col)
        if nm == "beam_fire":
            # the muzzle flare is the ROOT of the beam: a solid trumpet that opens from the mouth (4 px) to the beam's own thickness (12 px) where the code-drawn beam begins (x = feet + 18)
            y_mid = (gr[0] + gr[-1]) // 2 if gr else next((y for y in range(H) if any(is_ember(px[x, y]) for x in range(20, 46))), 50)
            x_edge = max([x for x in range(W) if any(px[x, yy][3] > 0 for yy in range(y_mid - 1, y_mid + 2))] or [46])
            L = 13 - idx * 2  # the flare shortens as the blast settles
            for j in range(L):
                half = 2 + round((4 - idx) * j / max(1, L - 1))
                for dy in range(-half, half + 1):
                    c = CORE if abs(dy) * 4 <= half else (WHITE_HOT if abs(dy) * 3 <= half * 2 - 1 else (HOT if abs(dy) < half else RED))
                    f.put(x_edge - 2 + j, y_mid + dy, c, under=(j < 3))
        out[nm].append(f.done())
    suffix = d.name
    holds = dict(wd.HOLDS)
    if n_open != len(holds["beam_open"]):
        holds["beam_open"] = [13, 13, 13, 13, 12]  # a 14-frame take: only for a look; the bar test needs 6 open drawings
    ck.contact_sheet(out, wd.PROOF / f"warden_r45_{suffix}_3x.png", wd.PROOF / f"warden_r45_{suffix}_sil_3x.png", holds=holds)
    for nm, frs in out.items():
        print(nm, len(frs), "min neighbour diff %", round(min(ck.diff_pct(frs[i], frs[i + 1]) for i in range(len(frs) - 1)), 1))
    if write:
        assert n_open == 6, "write only a 15-frame take (the recovery needs 6 drawings at <= 12 ticks)"
        entry = ck.write_extra_sheet(wd.ROOT / "assets/enemies/snow/warden/warden_r45.png", out, wd.CELL, wd.ANCHOR, wd.META)
        ck.merge_extra(wd.SHEET_JSON, entry)
        print("wrote the extra sheet (PixelLab take %s) and the clip table" % suffix)


if __name__ == "__main__":
    main()
