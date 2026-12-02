"""Run 28 lane F: the Mawroot's drawings (Forest enemy #1, the PARRY teacher; docs/goal28/research/forest_enemies.md).

The body is one PixelLab drawing (create_image_pro_from_style, candidate c5: assets/wip/r28f/mawroot/src/mawroot_c5.png). Its clips
are a rig bake (tools/rig/rig_bake.py: RotSprite rotation, palette snap, outline closed): the crown (the upper jaw) on a pivot at the back
of the split, the stump and roots the body. The crown REARS back to open the maw (the tell, a shape first), then slams forward (the bite).
The opened gap is filled with the throat (ink and wine); the tell's last two drawings glint GOLD in the throat (the parry window, the only
gold on it). Hurt drawing 0 is the drawn squash (the crown pressed 3 px into the stump, the base 1 px wider each side).

    python tools/r28/f_mawroot_build.py   -> assets/enemies/forest/mawroot/mawroot.png + mawroot.json (EnemyArt), sheet_3x.png
"""
import json
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
DIR = ROOT / "assets/enemies/forest/mawroot"
WIP = ROOT / "assets/wip/r28f/mawroot"  # the source drawing, the 16 candidates, the rig frames and the 3x sheet (.gdignore'd)
SRC = "assets/wip/r28f/mawroot/src/mawroot_c5.png"
GROUND = 60
INK = (11, 9, 18, 255)
THROAT = (148, 88, 122, 255)  # yard_07: a paler petal-mouth interior (it must read as a shape on the Forest's teal: lead, 00:35)
GOLD = [(255, 201, 52, 255), (255, 240, 138, 255)]  # the parry gold (palette: #ffc934, #fff08a)
MOUTH = (30, 22, 58, 46)  # x0, y0, x1, y1: where an opened gap is throat

# the crown: the upper jaw above the split (the mouth is the dark gap at x 34..48, y 36..42 on the right)
CROWN = [[18, 10], [58, 10], [58, 37], [46, 37], [36, 36], [26, 34], [18, 33]]
PIVOT = [22, 35]


def k(rot: float = 0.0, dx: float = 0.0, dy: float = 0.0, bdx: float = 0.0) -> dict:
    return {"crown": {"rot": rot, "dx": dx, "dy": dy}, "body": {"dx": bdx}}


CLIPS = {  # name -> (frames, fps, loop)
    "idle": ([k(), k(dy=-1), k(rot=-2, dy=-1), k(dy=-1)], 6, True),
    "tell": ([k(rot=-4, dy=-1), k(rot=-8, dy=-1), k(rot=-12, dy=-2), k(rot=-16, dy=-2), k(rot=-20, dy=-3), k(rot=-22, dy=-3)], 8, False),
    "attack": ([k(rot=2, dx=3, bdx=1), k(rot=8, dx=6, bdx=2), k(rot=10, dx=7, bdx=2), k(rot=8, dx=6, bdx=2), k(rot=6, dx=5, bdx=2)], 14, False),
    "stuck": ([k(rot=14, dx=6, dy=2, bdx=2), k(rot=12, dx=6, dy=1, bdx=2)], 4, True),
    "reroot": ([k(rot=10, dx=4, dy=1, bdx=1), k(rot=6, dx=2, bdx=1), k(rot=3, dx=1), k()], 8, False),
    "hurt": ([k(dy=3), k(dy=1)], 12, False),
    "death": ([k(rot=8, dy=1), k(rot=16, dx=2, dy=2), k(rot=26, dx=3, dy=4), k(rot=36, dx=4, dy=6), k(rot=44, dx=4, dy=8), k(rot=48, dx=4, dy=9)], 10, False),
}
GOLD_FRAMES = {("tell", 4), ("tell", 5)}


LIT = (143, 138, 160, 255)  # belltower_10: the lit top edge (a key light from above)


def lift_source() -> str:
    """The values lifted (lead's look note: near-black on dark, only the rim read): every body colour brightened x1.55 + 14, the 1 px ink
    outline kept, and every top-facing edge pixel lit. Written to the WIP folder; the rig bakes from it (and snaps to the palette)."""
    im = np.array(Image.open(ROOT / SRC).convert("RGBA")).astype(np.int32)
    a = im[..., 3] > 0
    lum = im[..., :3].sum(axis=2)
    ink = a & (lum < 40)
    body = a & ~ink
    im[body, :3] = np.clip(im[body, :3] * 1.55 + 14, 0, 255)
    up = np.zeros_like(a)
    up[1:] = a[:-1]
    top = body & ~up  # nothing above: the top surface catches the light
    top2 = np.zeros_like(top)
    top2[1:] = top[:-1]
    for m in (top, top2 & body):
        im[m] = LIT
    out = WIP / "src/mawroot_lifted.png"
    Image.fromarray(im.astype(np.uint8)).save(out)
    return str(out.relative_to(ROOT)).replace("\\", "/")


def main() -> None:
    src = lift_source()
    frames: list[tuple[str, int, dict]] = []
    for name, (fr, _fps, _loop) in CLIPS.items():
        for i, f in enumerate(fr):
            frames.append((name, i, f))
    rig = {"source": src, "ground": GROUND,
           "parts": [{"name": "crown", "poly": CROWN, "colours": "any", "pivot": PIVOT, "parent": "body", "z": 2},
                     {"name": "body", "poly": None, "pivot": [32, 50], "parent": None, "z": 1}],
           "frames": [f for _, _, f in frames]}
    work = WIP / "rig"
    work.mkdir(parents=True, exist_ok=True)
    (work / "rig.json").write_text(json.dumps(rig, indent=1), encoding="utf-8")
    subprocess.run([sys.executable, str(ROOT / "tools/rig/rig_bake.py"), str(work / "rig.json"), str(work)], check=True, cwd=ROOT)
    closed = np.array(Image.open(work / "rig_00.png").convert("RGBA"))
    cell = closed.shape[1], closed.shape[0]
    rows: dict[str, list[np.ndarray]] = {}
    for fi, (name, i, f) in enumerate(frames):
        im = np.array(Image.open(work / f"rig_{fi:02d}.png").convert("RGBA"))
        x0, y0, x1, y1 = MOUTH
        # the opened gap: inside the closed silhouette's mouth zone, empty now -> the throat
        if name == "tell":  # only the rear opens a gap on the mouth side; the bite and the fold move the crown whole
            gap = (closed[y0:y1, x0:x1, 3] > 0) & (im[y0:y1, x0:x1, 3] == 0)
            zone = im[y0:y1, x0:x1]
            zone[gap] = THROAT
            # the gap's rim touching the background stays ink so the silhouette keeps its outline
            if (name, i) in GOLD_FRAMES:
                ys, xs = np.where(gap)
                if len(xs):
                    mid = np.argsort(np.abs(xs - np.median(xs)) + 0.5 * np.abs(ys - np.median(ys)))  # the throat: the middle of the opened maw, inside the outline
                    for n, j in enumerate(mid[: max(5, len(mid) // 4)]):
                        zone[ys[j], xs[j]] = GOLD[0] if n % 3 else GOLD[1]
            im[y0:y1, x0:x1] = zone
        if name in ("idle", "tell", "reroot", "hurt"):  # the crown's small lift opens a 1 px seam: the stump under it shows (the closed drawing)
            seam = (closed[..., 3] > 0) & (im[..., 3] == 0)
            seam[MOUTH[1]:MOUTH[3], MOUTH[0]:MOUTH[2]] &= name != "tell"
            im[seam] = closed[seam]
        if name == "hurt" and i == 0:  # the drawn squash: the base 1 px wider each side on its lowest rows
            base = im.copy()
            for y in range(GROUND - 8, GROUND + 1):
                row = base[y]
                xs = np.where(row[:, 3] > 0)[0]
                if len(xs):
                    im[y, max(xs.min() - 1, 0)] = row[xs.min()]
                    im[y, min(xs.max() + 1, cell[0] - 1)] = row[xs.max()]
        rows.setdefault(name, []).append(im)
    names = list(CLIPS.keys())
    W = max(len(v) for v in rows.values())
    sheet = np.zeros((cell[1] * len(names), cell[0] * W, 4), dtype=np.uint8)
    meta = {"cell": [cell[0], cell[1]], "anchor": [32, GROUND], "clips": {},
            "_about": "Run 28 lane F: the Mawroot, rig-baked from one PixelLab drawing by tools/r28/f_mawroot_build.py"}
    for r, n in enumerate(names):
        for c, im in enumerate(rows[n]):
            sheet[r * cell[1]:(r + 1) * cell[1], c * cell[0]:(c + 1) * cell[0]] = im
        fr, fps, loop = CLIPS[n]
        meta["clips"][n] = {"row": r, "frames": len(fr), "fps": fps, "loop": loop}
    Image.fromarray(sheet).save(DIR / "mawroot.png")
    (DIR / "mawroot.json").write_text(json.dumps(meta, indent=1), encoding="utf-8")
    bg = Image.new("RGBA", (sheet.shape[1], sheet.shape[0]), (70, 66, 84, 255))
    bg.alpha_composite(Image.fromarray(sheet))
    bg.convert("RGB").resize((sheet.shape[1] * 3, sheet.shape[0] * 3), Image.NEAREST).save(WIP / "sheet_3x.png")
    print("mawroot", {n: len(rows[n]) for n in names}, "cell", cell)


if __name__ == "__main__":
    main()
