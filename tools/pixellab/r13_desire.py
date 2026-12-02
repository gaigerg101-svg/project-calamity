#!/usr/bin/env python3
"""r13_desire: Desire's finale clips added to her own sheet, and her halo and wings recoloured (R13_CONTRACTS 6-7). Always rebuilt from the Run 13 commit REV, so it can be re-run.

    python -I tools/pixellab/r13_desire.py        then an import

Colour law: gold means parry only. Her halo is ivory; gold stays only on the clips that ARE gold tells (GOLD_CLIPS), so no runtime switch is needed. Wings: ivory and wine.
Clips: takes in assets/wip/desire_r13/takes/<take>/raw (96 px canvas), placed in the sheet's 128x112 cells, snapped to her own colours (the broken form has no gold at all).
`visual.play(&"three_gifts")` etc. work with no code change: the frames, animations and sockets go in desire.json next to the old ones.
"""
from __future__ import annotations

import io
import json
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

sys.path.insert(0, str(Path(__file__).resolve().parent))
import pl_common as pc  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
REV = "96a811b4"  ## main at the start of wave 2: the old sheet
DIR = "assets/approved/bosses/desire/"
TAKES = ROOT / "assets" / "wip" / "desire_r13" / "takes"
GOLD = ("#ffc934", "#fff08a")
GOLD_TO_IVORY = {"#ffc934": "#f4eee0", "#fff08a": "#f8f2e0"}
GOLD_CLIPS = ("tele", "fan", "three_gifts", "last_gift")  ## gold tells: the halo stays gold
INTACT = ["#0b0912", "#1a1526", "#b08d57", "#f8f2e0", "#f4eee0", "#d9cbb0", "#2e2742", "#5a1e2e", "#9c6a42", "#b5b4d0", "#b8a58a", "#3b221f", "#ffc934", "#4e1030", "#7a2e3a", "#6b4230", "#fff08a", "#4a4166", "#766c98", "#7a3f48"]
BROKEN = [c for c in INTACT if c not in ("#b08d57", "#9c6a42", "#ffc934", "#fff08a", "#6b4230", "#3b221f")]
OX, OY = 16, 7  ## a 96 px take into the 128x112 cell: her feet land on the old feet row (98)
BROKEN_FX = {"world_desire_wings_open": {"#e08a14": "#7a3f48", "#fff08a": "#f4eee0", "#ffc934": "#b8a58a"},
             "world_desire_wings_flap": {"#e08a14": "#7a3f48", "#fff08a": "#f4eee0", "#ffc934": "#b8a58a"},
             "world_desire_halo": {"#ffc934": "#f4eee0", "#fff08a": "#f8f2e0", "#8a4410": "#5a1e2e", "#e08a14": "#7a3f48", "#3b221f": "#4e1030"}}


def D(take: str, i: int, hold: int, flip: bool = False, over: int = -1) -> tuple[str, int, int, bool, int]:
    """over >= 0: this drawing is a smear; take frame `over` (her body) is drawn on top of it, so her head and hands stay visible through the smear."""
    return (take, i, hold, flip, over)


# clip -> (palette, loop, drawings); holds follow docs/design/FINALE.md's startup / active / recovery
CLIPS: dict[str, tuple[list[str], bool, list[tuple[str, int, int, bool, int]]]] = {
    "calamity_idle": (BROKEN, True, [D("idle_a", i, 8) for i in (0, 2, 4, 6)]),
    "calamity_throw": (BROKEN, False, [D("throw_a", 3, 38), D("throw_a", 5, 4, over=6), D("throw_a", 6, 4), D("throw_a", 8, 36)]),  # 38 / 8 / 36; f5 is its drawn smear
    "calamity_slash": (BROKEN, False, [D("slash_a", 3, 14), D("slash_a", 4, 18), D("slash_a", 6, 4, over=8), D("slash_a", 8, 44)]),  # 32 / 10 / 38; f6 is its drawn smear
    "grab": (BROKEN, False, [D("grab_b", 0, 40), D("grab_b", 2, 4), D("grab_b", 3, 6), D("grab_a", 6, 6), D("grab_a", 8, 60)]),  # 44 / 12 / 60; critic b2: a held wind-up (reared back, claws raised), a coil, then the lunge
    "clash": (BROKEN, False, [D("clash_a", 1, 6), D("clash_a", 4, 10), D("clash_a", 6, 10), D("clash_a", 8, 34)]),
    "tumble": (BROKEN, True, [D("tumble_rot", i, 6) for i in range(0, 6)]),  # critic b2: the take stretched at 180 and lost her body at 270; now one limp drawing turned 60 degrees a drawing (RotSprite, offline)
    "three_gifts": (INTACT, False, [D("gifts_a", 2, 42), D("gifts_a", 7, 30), D("gifts_a", 8, 80)]),  # 36+6, 24+6, 30+6+44
    "last_gift": (INTACT, False, [D("last_a", 3, 60), D("last_a", 7, 8), D("last_a", 8, 90)]),  # 60 / 8 / 90
    "dive_bomb": (INTACT, False, [D("dive_a", 1, 20), D("dive_key2", 0, 20), D("dive_b", 3, 54)]),  # 40 / 10 / 44; critic b2: a white tube. Now a hawk's swoop: face in profile leading, arms back, hair behind
    "final_pose": (BROKEN, False, [D("final_a", 0, 60), D("final_b", 0, 120)]),  # the freeze: spent, arms open; then one hand lifted toward him (held: the choice is his)
}


def show(path: str) -> bytes:
    return subprocess.run(["git", "show", f"{REV}:{path}"], cwd=ROOT, capture_output=True, check=True).stdout


def rgb(h: str) -> np.ndarray:
    return np.array(pc.hex_to_rgb(h), np.uint8)


def snap(f: np.ndarray, palette: list[str]) -> np.ndarray:
    """Hard alpha, nearest of `palette` in OKLab, specks under 10 px dropped (a take's stray sparks)."""
    out = np.zeros_like(f)
    solid = f[..., 3] >= 128
    lab = pc.srgb_to_oklab(f[..., :3])
    pal = pc.srgb_to_oklab(np.array([rgb(c) for c in palette], np.uint8)[None])[0]
    idx = ((lab[..., None, :] - pal) ** 2).sum(axis=-1).argmin(axis=-1)
    out[..., :3] = np.array([rgb(c) for c in palette], np.uint8)[idx]
    out[..., 3] = np.where(solid, 255, 0)
    lbl, n = ndimage.label(solid, structure=np.ones((3, 3)))
    if n:
        sizes = ndimage.sum(solid, lbl, range(1, n + 1))
        for k, s in enumerate(sizes, 1):
            if s < 10:
                out[lbl == k] = 0
    return out


def sockets(c: np.ndarray) -> dict[str, list[int]]:
    ys, xs = np.nonzero(c[..., 3] == 255)
    top, bot = int(ys.min()), int(ys.max())
    h = bot - top
    def row_x(y: int) -> int:
        r = np.nonzero(c[max(0, min(c.shape[0] - 1, y)), :, 3] == 255)[0]
        return int(r.mean()) if r.size else int(xs.mean())
    head = [row_x(top + 10), top + 10]
    mid = (ys > top + 0.2 * h) & (ys < top + 0.75 * h)
    right, left = int(xs[mid].max()), int(xs[mid].min())
    ry = int(ys[mid][xs[mid].argmax()])
    ly = int(ys[mid][xs[mid].argmin()])
    return {"feet": [row_x(bot), bot], "hand_r": [right, ry], "hand_l": [left, ly], "head": head, "chest": [row_x(top + int(0.35 * h)), top + int(0.35 * h)],
            "pelvis": [row_x(top + int(0.6 * h)), top + int(0.6 * h)], "halo": [head[0], max(0, head[1] - 4)], "palm": [right, max(0, ry - 2)]}


def main() -> int:
    meta = json.loads(show(DIR + "desire.json"))
    body = np.array(Image.open(io.BytesIO(show(DIR + "desire.png"))).convert("RGBA"))
    glow = np.array(Image.open(io.BytesIO(show(DIR + "desire_glow.png"))).convert("RGBA"))
    cw, ch = meta["cell"]
    cols = int(meta["atlas_cols"])
    for name, a in meta["animations"].items():  # the halo: ivory unless this clip is a gold tell (above the eyes only: the eyes and the jewel keep their colour)
        if name in GOLD_CLIPS:
            continue
        for i in range(a["first"], a["first"] + a["count"]):
            head_y = int(meta["sockets"][meta["frame_names"][i]]["head"][1])
            x0, y0 = (i % cols) * cw, (i // cols) * ch
            for sheet in (body, glow):
                cell = sheet[y0:y0 + head_y - 2, x0:x0 + cw]
                for src, dst in GOLD_TO_IVORY.items():
                    m = (cell[..., :3] == rgb(src)).all(axis=2) & (cell[..., 3] == 255)
                    cell[m, :3] = rgb(dst)
    n_old = len(meta["frame_names"])
    total = n_old + sum(len(v[2]) for v in CLIPS.values())
    rows = (total + cols - 1) // cols
    big = np.zeros((rows * ch, cols * cw, 4), np.uint8)
    bigg = np.zeros_like(big)
    big[:body.shape[0]] = body
    bigg[:glow.shape[0]] = glow
    i = n_old
    for clip, (palette, loop, drawings) in CLIPS.items():
        first = i
        t2f: list[int] = []
        for k, (take, f, hold, flip, over) in enumerate(drawings):
            raw = np.array(Image.open(TAKES / take / "raw" / f"f{f:02d}.png").convert("RGBA"))
            s = snap(raw, palette)
            if flip:
                s = s[:, ::-1].copy()
            if over >= 0:
                top = snap(np.array(Image.open(TAKES / take / "raw" / f"f{over:02d}.png").convert("RGBA")), palette)
                m = top[..., 3] == 255
                s[m] = top[m]
            if clip == "dive_bomb" and k >= 1:  # the swoop takes drifted her black robe to brown: back to the robe's blacks
                for src, dst in (("#6b4230", "#2e2742"), ("#3b221f", "#1a1526"), ("#9c6a42", "#4a4166")):
                    s[(s[..., :3] == rgb(src)).all(axis=2) & (s[..., 3] == 255), :3] = rgb(dst)
            if clip == "dive_bomb":  # a red attack: no gold on her
                for src, dst in GOLD_TO_IVORY.items():
                    s[(s[..., :3] == rgb(src)).all(axis=2) & (s[..., 3] == 255), :3] = rgb(dst)
            cell = np.zeros((ch, cw, 4), np.uint8)
            cell[OY:OY + s.shape[0], OX:OX + s.shape[1]] = s[:min(s.shape[0], ch - OY), :min(s.shape[1], cw - OX)]
            x0, y0 = (i % cols) * cw, (i // cols) * ch
            big[y0:y0 + ch, x0:x0 + cw] = cell
            gm = np.isin(cell[..., :3].reshape(-1, 3).view("u1,u1,u1").ravel(), np.array([tuple(rgb(g)) for g in GOLD], dtype="u1,u1,u1")).reshape(ch, cw) & (cell[..., 3] == 255)
            bigg[y0:y0 + ch, x0:x0 + cw][gm] = cell[gm]
            name = f"{clip}_{chr(97 + k)}"
            meta["frame_names"].append(name)
            meta["frames"].append({"filename": name, "frame": {"x": x0, "y": y0, "w": cw, "h": ch}})
            meta["sockets"][name] = sockets(cell)
            t2f += [i] * hold
            i += 1
        meta["animations"][clip] = {"first": first, "count": len(drawings), "tick_to_frame": t2f, "loop": loop, "ticks": len(t2f), "source": "Run 13 lane B: tools/pixellab/r13_desire.py"}
    meta["sheet"] = [cols * cw, rows * ch]
    Image.fromarray(big, "RGBA").save(ROOT / DIR / "desire.png")
    Image.fromarray(bigg, "RGBA").save(ROOT / DIR / "desire_glow.png")
    (ROOT / DIR / "desire.json").write_text(json.dumps(meta, indent=1), encoding="utf-8")
    for fx, table in BROKEN_FX.items():
        rel = f"assets/approved/fx/{fx}/{fx}.png"
        a = np.array(Image.open(io.BytesIO(show(rel))).convert("RGBA"))
        for src, dst in table.items():
            a[(a[..., :3] == rgb(src)).all(axis=2) & (a[..., 3] == 255), :3] = rgb(dst)
        Image.fromarray(a, "RGBA").save(ROOT / rel)
    print(f"desire: {n_old} -> {i} frames, sheet {cols * cw}x{rows * ch}; clips {list(CLIPS)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
