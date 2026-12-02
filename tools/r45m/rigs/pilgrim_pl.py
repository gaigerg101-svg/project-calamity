"""Run 45 lane M: the Pilgrim's shove from the PixelLab skeleton take (animate_with_skeleton_v3 posed by tools/r45m/pl_pilgrim.py's skeletons, 14 frames: tell 6, strike 3, recover 5),
dressed: the slab's ice streaks go crimson as the tell builds, a crescent of ice chips trails the slab in the strike, chips fly at the contact.
python tools/r45m/rigs/pilgrim_pl.py <dir with f_00..f_13.png> [--write]
"""
from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import clipkit as ck  # noqa: E402
import pilgrim as pg  # noqa: E402
from PIL import Image  # noqa: E402

ICE_BODY = (106, 148, 184)
ICE_MID = (156, 196, 222)
ICE_HI = (232, 244, 250)
SLAB_COLS = {ICE_BODY, ICE_MID, ICE_HI}
RED, CRIMSON, RED_DK = pg.RED, (0xe0, 0x31, 0x4a), pg.RED_MID


def main() -> None:
    d = Path(sys.argv[1])
    write = "--write" in sys.argv
    src = pg.WORK / "src_idle_pad.png"
    ck.use_source_colours(src)
    counts = {"shove_tell": len(pg.TELL), "shove_strike": len(pg.STRIKE), "shove_recover": len(pg.RECOVER)}
    raw = [Image.open(d / f"f_{i:02d}.png").convert("RGBA") for i in range(sum(counts.values()))]
    out: dict[str, list[Image.Image]] = {k: [] for k in counts}
    names = [k for k, n in counts.items() for _ in range(n)]
    glow_tab = {"shove_tell": [0.0, 0.0, 0.35, 0.8, 1.0, 1.0], "shove_strike": [1.0, 1.0, 0.6], "shove_recover": [0.3, 0.0, 0.0, 0.0, 0.0]}
    for i, (nm, im) in enumerate(zip(names, raw)):
        idx = len(out[nm])
        f = ck.Frame(im)
        px = f.px
        W, H = im.size
        # the slab: its ice colours at x >= 50 (the hood and the cloak carry other blues)
        slab_pts = [(x, y) for y in range(H) for x in range(50, W) if px[x, y][3] > 0 and tuple(px[x, y][:3]) in SLAB_COLS]
        g = glow_tab[nm][idx]
        if g > 0:
            n = 0
            for (x, y) in slab_pts:
                c = tuple(px[x, y][:3])
                if c == ICE_HI:
                    n += 1
                    if (n % 100) < g * 100:
                        f.put(x, y, RED)
                elif c == ICE_MID and g > 0.5:
                    f.put(x, y, CRIMSON)

        if slab_pts:
            print(nm, idx, "slab front x from the feet", max(x for x, _ in slab_pts) - pg.ANCHOR[0], "back x", min(x for x, _ in slab_pts) - pg.ANCHOR[0])
        if nm == "shove_strike" and idx in (0, 1) and slab_pts:
            ys = sorted({y for _, y in slab_pts})
            ytop, ybot = ys[0], ys[-1]
            for gi, gg in enumerate([4, 9, 14] if idx == 1 else [4, 8]):
                for y in range(ytop + 2, ybot - 1, 2):
                    row = [x for (x, yy) in slab_pts if yy == y]
                    if not row:
                        continue
                    t = (y - (ytop + ybot) / 2.0) / max(1.0, (ybot - ytop) / 2.0)
                    bow = int(round(5 * t * t)) + gg
                    if (y // 2 + gi) % (2 if gi == 0 else 3) != 0:
                        for k in range(3 if gi == 0 else 2):
                            f.put(min(row) - bow - k, y, ICE_HI if (gi + y // 2) % 2 == 0 else ICE_MID, under=True)
        if nm == "shove_strike" and idx == 2 and slab_pts:
            fx = max(x for x, _ in slab_pts)
            top = min(y for _, y in slab_pts)
            for (dx, dy) in [(2, 12), (4, 9), (3, 17), (6, 14), (5, 22), (8, 19), (3, 28), (7, 31), (4, 36), (9, 26)]:
                f.rect(fx + dx, top + dy, 2 if (dx + dy) % 3 else 1, 2 if dx % 2 else 1, ICE_HI if dx % 2 else ICE_MID)
        out[nm].append(f.done())
    suffix = d.name
    ck.contact_sheet(out, pg.PROOF / f"pilgrim_r45_{suffix}_3x.png", pg.PROOF / f"pilgrim_r45_{suffix}_sil_3x.png", holds=pg.HOLDS)
    ck.animatic_gif([(out["shove_tell"], pg.HOLDS["shove_tell"]), (out["shove_strike"], pg.HOLDS["shove_strike"]), (out["shove_recover"], pg.HOLDS["shove_recover"])], pg.PROOF / f"pilgrim_r45_{suffix}_animatic.gif")
    for nm, frs in out.items():
        print(nm, len(frs), "min neighbour diff %", round(min(ck.diff_pct(frs[i], frs[i + 1]) for i in range(len(frs) - 1)), 1))
    if write:
        entry = ck.write_extra_sheet(pg.ROOT / "assets/enemies/snow/pilgrim/pilgrim_r45.png", out, pg.CELL, pg.ANCHOR, {k: {"holds": v, "fps": 10, "loop": False} for k, v in pg.HOLDS.items()})
        ck.merge_extra(pg.SHEET_JSON, entry)
        print("wrote the extra sheet (PixelLab take %s) and the clip table" % suffix)


if __name__ == "__main__":
    main()
