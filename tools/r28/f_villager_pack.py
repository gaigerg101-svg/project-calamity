"""Run 28 lane F (for lane O's town): packs a villager's PixelLab takes into an NpcArt sheet like assets/npc/seren:
assets/npc/villagerN/villagerN.png + .json {cell, anchor (the feet: the lowest opaque row), clips {row, frames, fps, loop, holds}}.
Clips: idle (4: the skeleton tool's breathing), gesture (6) and talk (= gesture, the same row) for StoryNpc.

    python tools/r28/f_villager_pack.py <N>     (takes in assets/wip/r28f/villagers/vN/takes/{idle,gesture}/f*.png, src/pad.png)
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/r28"))
from f_unarmed_pack import clean  # noqa: E402

CELL = (80, 72)


def frames(d: Path) -> list[np.ndarray]:
    fs = sorted(d.glob("f*.png"), key=lambda p: int(p.stem[1:]))
    return [np.array(clean(Image.open(f))) for f in fs]


HIP = {1: 0.70, 2: 0.68, 3: 0.70}  # the estimated hip row (fraction of the 80 px pad): the breathing moves what is above it


def bake_idle(wip: Path, n: int) -> list[np.ndarray]:
    """The idle breath, rig-baked (0 generations): the body above the hips rises 1 px and settles (tools/rig/rig_bake.py)."""
    import subprocess  # noqa: PLC0415
    work = wip / "rig_idle"
    work.mkdir(parents=True, exist_ok=True)
    hy = int(80 * HIP[n])
    rig = {"source": str((wip / "src/pad.png").relative_to(ROOT)).replace("\\", "/"),
           "parts": [{"name": "upper", "poly": [[0, 0], [96, 0], [96, hy], [0, hy]], "colours": "any", "pivot": [48, hy], "parent": "legs", "z": 1},
                     {"name": "legs", "poly": None, "pivot": [48, hy], "parent": None, "z": 0}],
           "frames": [{}, {"upper": {"dy": -1}}, {"upper": {"dy": -1}}, {}]}
    (work / "rig.json").write_text(json.dumps(rig), encoding="utf-8")
    subprocess.run([sys.executable, str(ROOT / "tools/rig/rig_bake.py"), str(work / "rig.json"), str(work)], check=True, cwd=ROOT, capture_output=True)
    out = []
    for i in range(4):
        im = np.array(clean(Image.open(work / f"rig_{i:02d}.png")))
        base = np.array(clean(Image.open(wip / "src/pad.png")))
        seam = (base[..., 3] > 0) & (im[..., 3] == 0)
        im[seam] = base[seam]  # the 1 px the lift opens at the waist: the closed drawing shows through
        out.append(im)
    return out


def main(n: int) -> None:
    wip = ROOT / f"assets/wip/r28f/villagers/v{n}"
    idle = frames(wip / "takes/idle") if (wip / "takes/idle").exists() else bake_idle(wip, n)
    gest = frames(wip / "takes/gesture")
    allf = idle + gest
    # one window for every drawing: the union bbox, centred on the feet
    a = np.zeros(allf[0].shape[:2], dtype=bool)
    for f in allf:
        a |= f[..., 3] > 0
    ys, xs = np.where(a)
    feet_y = int(ys.max())
    pad = np.array(Image.open(wip / "src/pad.png").convert("RGBA"))
    pys, pxs = np.where(pad[..., 3] > 0)
    feet_x = int(np.median(pxs[pys >= pys.max() - 2]))
    x0 = feet_x - CELL[0] // 2
    y0 = feet_y - (CELL[1] - 2)
    def cut(f: np.ndarray) -> np.ndarray:
        out = np.zeros((CELL[1], CELL[0], 4), dtype=np.uint8)
        H, W = f.shape[:2]
        sx0, sy0 = max(x0, 0), max(y0, 0)
        sx1, sy1 = min(x0 + CELL[0], W), min(y0 + CELL[1], H)
        out[sy0 - y0:sy1 - y0, sx0 - x0:sx1 - x0] = f[sy0:sy1, sx0:sx1]
        return out
    rows = [[cut(f) for f in idle], [cut(f) for f in gest]]
    cols = max(len(r) for r in rows)
    sheet = np.zeros((CELL[1] * 2, CELL[0] * cols, 4), dtype=np.uint8)
    for r, row in enumerate(rows):
        for c, im in enumerate(row):
            sheet[r * CELL[1]:(r + 1) * CELL[1], c * CELL[0]:(c + 1) * CELL[0]] = im
    out = ROOT / f"assets/npc/villager{n}"
    out.mkdir(parents=True, exist_ok=True)
    Image.fromarray(sheet).save(out / f"villager{n}.png")
    g_holds = [8, 8, 10, 10, 8, 8][: len(gest)]
    meta = {"cell": list(CELL), "anchor": [CELL[0] // 2, CELL[1] - 2], "clips": {
        "idle": {"row": 0, "frames": len(idle), "fps": 6, "loop": True, "holds": [10] * len(idle)},
        "gesture": {"row": 1, "frames": len(gest), "fps": 8, "loop": False, "holds": g_holds},
        "talk": {"row": 1, "frames": len(gest), "fps": 8, "loop": False, "holds": g_holds}},
        "_about": f"Run 28 lane F: villager {n} for O's town (tools/r28/f_villager_pack.py)"}
    (out / f"villager{n}.json").write_text(json.dumps(meta, indent=1), encoding="utf-8")
    bg = Image.new("RGBA", (sheet.shape[1], sheet.shape[0]), (46, 39, 66, 255))
    bg.alpha_composite(Image.fromarray(sheet))
    bg.convert("RGB").resize((sheet.shape[1] * 3, sheet.shape[0] * 3), Image.NEAREST).save(wip / "sheet_3x.png")
    print(f"villager{n}", len(idle), "idle,", len(gest), "gesture, feet", feet_x, feet_y)


if __name__ == "__main__":
    main(int(sys.argv[1]))
