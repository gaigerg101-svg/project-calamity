"""Run 54 lane E, part 2: the Ichor Cub's pounce redone ON THE SAME RIG (tools/r52e/cub52.py: the same parts of the ONE approved drawing, RotSprite bakes, no redraw).
python tools/r54e/cub54.py [--write]
  pounce_tell_r54   7 drawings = 30 ticks (Run 52: 6): it rocks BACK first (head up, weight on the hind legs: the anticipation), then the crouch and the freeze (11 in the sheet = 12 as played)
  pounce_strike_r54 9 drawings = 34 ticks (Run 52: 4 drawings held 2-10-12-10 over the whole flight): a 2-drawing launch with the solid smear (2 + 3 ticks),
                    then the flight drawn every 4 ticks: rising stretch, full stretch, apex, a slight tuck, descending, reaching, braced for the landing (the tail lags the body)
Timing is the shipped contract: tell 30 / active 34 (the hit is the body's hitbox along the physics arc: unchanged), recovery = Run 52's pounce_recover.
Writes assets/enemies_r52/snow/cub/cub_r54.png + cub_r54.json (an extra sheet EnemyArt loads only with F2 WORLD > R54 ENEMY ATTACKS ON), and the proof strips:
proofs/r54/e/cub/pounce_ticks_1x.png / _3x.png (one cell per game tick: Run 52 above, R54 below) and cub_r54_3x.png (the contact sheet).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "tools" / "r45m"))
sys.path.insert(0, str(ROOT / "tools" / "r52e"))
import clipkit as ck  # noqa: E402
import bake52  # noqa: E402
import cub52  # noqa: E402
from trim import trim_sheet  # noqa: E402

fr = cub52.fr
OUT = ROOT / "assets/enemies_r52/snow/cub"
WORK = ROOT / "proofs/r54/e/work/cub"
PROOF = ROOT / "proofs/r54/e/cub"

TELL54 = [
    fr(body=(-2, -1, 0), head=-5, tail=-3, hn=(3, 0, 0), hf=(2, 0, 0), fn=(2, 0, 0), ff=(1, 0, 0)),   # 0 it rocks back: head up, weight on the hind legs (anticipation)
    fr(body=(0, 0, 1), head=0, tail=2, hn=(-1, 0, 0), fn=(0, 0, 0)),                                   # 1 settles forward
] + cub52.TELL[1:]                                                                                     # 2-6 Run 52's crouch, coil and the 12-tick freeze
TELL54_H = [3, 3, 4, 4, 3, 2, 11]  # the game plays a clip's last hold +1 and its first -1 (look_e: R52's 12-tick freeze played 13): 11 here = 12 played

STRIKE54 = [
    fr(body=(-12, 2, -1), head=-8, tail=12, hn=(58, 0, 0), hf=(52, 0, 0), fn=(-40, 0, 0), ff=(-36, 0, 0), smear=1),   # 0 the launch (the solid smear trails it)
    fr(body=(-9, 2, -2), head=-5, tail=16, hn=(70, 0, 0), hf=(66, 0, 0), fn=(-58, 0, 0), ff=(-54, 0, 0), smear=1),    # 1 off the ground, still smeared
    fr(body=(-6, 2, -2), head=-3, tail=19, hn=(80, 0, 0), hf=(76, 0, 0), fn=(-72, 0, 0), ff=(-68, 0, 0)),             # 2 rising, stretching
    fr(body=(-3, 2, -2), head=-1, tail=21, hn=(86, 0, 0), hf=(82, 0, 0), fn=(-82, 0, 0), ff=(-78, 0, 0)),             # 3 full stretch
    fr(body=(0, 2, -2), head=1, tail=22, hn=(86, 0, 0), hf=(82, 0, 0), fn=(-84, 0, 0), ff=(-80, 0, 0)),               # 4 the apex
    fr(body=(2, 2, -2), head=4, tail=21, hn=(78, 0, 0), hf=(74, 0, 0), fn=(-80, 0, 0), ff=(-76, 0, 0)),               # 5 a slight tuck, the nose turns down
    fr(body=(4, 1, -2), head=6, tail=19, hn=(68, 0, 0), hf=(62, 0, 0), fn=(-74, 0, 0), ff=(-68, 0, 0)),               # 6 descending
    fr(body=(6, 1, -1), head=8, tail=16, hn=(58, 0, 0), hf=(52, 0, 0), fn=(-64, 0, 0), ff=(-58, 0, 0)),               # 7 reaching for the ground
    fr(body=(8, 1, -1), head=10, tail=12, hn=(46, 0, 0), hf=(40, 0, 0), fn=(-52, 0, 0), ff=(-46, 0, 0)),              # 8 braced for the landing (the recovery's crouch follows)
]
STRIKE54_H = [3, 2, 4, 4, 4, 4, 4, 4, 5]  # the launch 3 (= 2 played)


def post(nm: str, f: ck.Frame, p: dict) -> Image.Image:
    """cub52's own post steps, unchanged: the harness islands in a pounce drawing to the leg colour, the solid smear behind it."""
    if nm.startswith("pounce_strike"):
        arr = np.array(f.im)
        orange = (arr[..., 0].astype(int) > arr[..., 1].astype(int) + 40) & (arr[..., 0] > 90) & (arr[..., 3] > 0)
        seen = np.zeros(orange.shape, bool)
        for yy0 in range(orange.shape[0]):
            for xx0 in range(orange.shape[1]):
                if orange[yy0, xx0] and not seen[yy0, xx0]:
                    comp = [(yy0, xx0)]
                    seen[yy0, xx0] = True
                    k2 = 0
                    while k2 < len(comp):
                        cy, cx = comp[k2]
                        k2 += 1
                        for ny, nx in ((cy + 1, cx), (cy - 1, cx), (cy, cx + 1), (cy, cx - 1), (cy + 1, cx + 1), (cy - 1, cx - 1), (cy + 1, cx - 1), (cy - 1, cx + 1)):
                            if 0 <= ny < orange.shape[0] and 0 <= nx < orange.shape[1] and orange[ny, nx] and not seen[ny, nx]:
                                seen[ny, nx] = True
                                comp.append((ny, nx))
                    if len(comp) <= 8:
                        for cy, cx in comp:
                            f.put(cx, cy, (74, 78, 92))
    if p.get("_smear"):
        body_mask = np.array(f.im)[..., 3] > 0
        hh, ww = body_mask.shape
        far = np.zeros_like(body_mask)
        near = np.zeros_like(body_mask)
        far[:, :ww - 10] = body_mask[:, 10:]
        near[:, :ww - 5] = body_mask[:, 5:]
        for y in range(hh):
            for x in range(ww):
                if body_mask[y, x]:
                    continue
                if near[y, x]:
                    f.put(x, y, (94, 106, 144))
                elif far[y, x]:
                    f.put(x, y, (74, 78, 92))
    return f.done()


def old_clip(nm: str, out_dir: Path = OUT, js: str = "cub.json") -> tuple[list[Image.Image], list[int], tuple[int, int]]:
    """A Run 52 clip from the shipped extra sheet (<name>_r52.png): its drawings, holds and anchor."""
    j = json.loads((out_dir / js).read_text(encoding="utf-8"))
    for e in j.get("extra", []):
        if nm in e["clips"]:
            sheet = Image.open(out_dir / e["png"]).convert("RGBA")
            cw, chh = e["cell"]
            cd = e["clips"][nm]
            ims = [sheet.crop((i * cw, cd["row"] * chh, (i + 1) * cw, (cd["row"] + 1) * chh)) for i in range(cd["frames"])]
            return ims, list(cd["holds"]), tuple(e["anchor"])
    raise KeyError(nm)


def per_tick(rows: list[tuple[str, list[Image.Image], list[int], tuple[int, int]]], out: Path, scale: int, wrap: int) -> None:
    """One cell per game tick, every row's drawings aligned on their anchors (feet), a label under each cell: the drawing index (a held drawing repeats)."""
    seqs = []
    for label, ims, holds, anc in rows:
        seq = []
        for i, h in enumerate(holds):
            seq += [i] * h
        seqs.append((label, ims, seq, anc))
    left = max(a[0] for _, _, _, a in seqs)
    right = max(im.width - a[0] for _, ims, _, a in seqs for im in ims)
    top = max(a[1] for _, _, _, a in seqs)
    bot = max(im.height - a[1] for _, ims, _, a in seqs for im in ims)
    cw, chh = (left + right) * scale, (top + bot) * scale
    lab = 10
    n_rows = sum((len(s) + wrap - 1) // wrap for _, _, s, _ in seqs)
    W = 70 + wrap * (cw + 2)
    H = n_rows * (chh + lab + 2) + 6 * len(seqs)
    img = Image.new("RGB", (W, H), (28, 30, 44))
    dr = ImageDraw.Draw(img)
    y = 0
    for label, ims, seq, anc in seqs:
        for k in range(0, len(seq), wrap):
            if k == 0:
                dr.text((2, y + chh // 2), label, fill=(255, 255, 255))
            for j, i in enumerate(seq[k:k + wrap]):
                im = ims[i]
                if scale != 1:
                    im = im.resize((im.width * scale, im.height * scale), Image.NEAREST)
                x = 70 + j * (cw + 2)
                img.paste(im, (x + (left - anc[0]) * scale, y + (top - anc[1]) * scale), im)
                dr.text((x + 1, y + chh), f"t{k + j}:{i}", fill=(200, 200, 200))
            y += chh + lab + 2
        y += 6
    out.parent.mkdir(parents=True, exist_ok=True)
    img.save(out)
    print("wrote", out, img.size)


def main() -> None:
    write = "--write" in sys.argv
    src = ck.source_png(cub52.SHIP / "cub.png", (96, 64), 0, 0, cub52.CELL, cub52.OFF, WORK / "src_idle_pad.png")
    ck.use_source_colours(src)
    srcim = Image.open(src).convert("RGBA")
    ground = int(np.where(np.array(srcim)[..., 3] > 0)[0].max())
    groups = [("pounce_tell_r54", TELL54), ("pounce_strike_r54", STRIKE54)]
    frames: list[dict] = []
    names: list[str] = []
    for nm, fl in groups:
        frames += fl
        names += [nm] * len(fl)
    rel = str(src.relative_to(ROOT)).replace("\\", "/")
    baked = [Image.open(q).convert("RGBA") for q in bake52.bake(cub52.rig(rel, ground, frames), WORK / "bake")]
    out: dict[str, list[Image.Image]] = {n: [] for n, _ in groups}
    for i, (nm, im) in enumerate(zip(names, baked)):
        out[nm].append(post(nm, ck.Frame(im), frames[i]))
    holds = {"pounce_tell_r54": TELL54_H, "pounce_strike_r54": STRIKE54_H}
    assert sum(TELL54_H) == 30 and sum(STRIKE54_H) == 34, "the shipped tell 30 / active 34"
    assert max(TELL54_H + STRIKE54_H) <= 12
    ck.contact_sheet(out, PROOF / "cub_r54_3x.png", PROOF / "cub_r54_sil_3x.png", scale=3, holds=holds)
    for nm, frs in out.items():
        print(nm, len(frs), "drawings, min neighbour diff %", round(min(ck.diff_pct(frs[i], frs[i + 1]) for i in range(len(frs) - 1)), 1), "ticks", sum(holds[nm]))
    xclips, xcell, xanchor = trim_sheet(out, cub52.ANCHOR)
    if write:
        entry = ck.write_extra_sheet(OUT / "cub_r54.png", xclips, xcell, xanchor,
                                     {"pounce_tell_r54": {"holds": TELL54_H, "fps": 10, "loop": False, "raw": True},
                                      "pounce_strike_r54": {"holds": STRIKE54_H, "fps": 10, "loop": False, "raw": True}})
        entry["_about"] = "Run 54 lane E: tools/r54e/cub54.py (the pounce redone on cub52's rig); loaded by EnemyArt only with F2 WORLD > R54 ENEMY ATTACKS ON (key |r54)"
        (OUT / "cub_r54.json").write_text(json.dumps(entry, indent=1) + "\n", encoding="utf-8", newline="\n")
        print("wrote", OUT / "cub_r54.png")
    ot, oth, ota = old_clip("pounce_tell")
    os_, osh, osa = old_clip("pounce_strike")
    nt = xclips["pounce_tell_r54"]
    ns = xclips["pounce_strike_r54"]
    rows = [("R52", ot + os_, oth + osh, ota), ("R54", nt + ns, TELL54_H + STRIKE54_H, tuple(xanchor))]
    per_tick([(a, b, c, d) for a, b, c, d in rows], PROOF / "pounce_ticks_1x.png", 1, 32)
    per_tick([(a, b, c, d) for a, b, c, d in rows], PROOF / "pounce_ticks_3x.png", 3, 16)


if __name__ == "__main__":
    main()
