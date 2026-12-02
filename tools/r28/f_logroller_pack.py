"""Run 28 lane F: packs the Logroller's PixelLab skeleton takes (assets/wip/r28f/logroller/takes/<take>/f*.png, 112x96, drawn from
src/pad.png) into the EnemyArt sheet assets/enemies/forest/logroller/logroller.png + .json (one row per clip, palette-snapped, alpha 0/255).
The heave take drew the log itself over his head (drawings 3-4): the heave is the tell; the throw is the swat take's slam drawings (the
log leaves his hands as RollingLog); hurt drawing 0 is the drawn squash (the idle pressed 2 px, 1 px wider at the feet).

    python tools/r28/f_logroller_pack.py
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/r28"))
from f_unarmed_pack import clean  # noqa: E402  (palette snap + alpha 0/255)

WIP = ROOT / "assets/wip/r28f/logroller"
OUT = ROOT / "assets/enemies/forest/logroller"
CELL = (112, 96)

# clip -> ([(take, frame) ...], fps, loop)
CLIPS = {
    "idle_log": ([("walk_a", 0), ("pad", 0), ("walk_a", 3), ("pad", 0)], 6, True),
    "walk_log": ([("walk_a", i) for i in range(6)], 8, True),
    "heave": ([("heave_a", 0), ("heave_a", 1), ("heave_a", 2), ("heave_a", 3), ("heave_a", 4), ("heave_a", 3)], 10, False),
    "throw": ([("swat_a", 3), ("swat_a", 4)], 12, False),
    "idle": ([("walk_a", 0), ("pad", 0), ("walk_a", 3), ("pad", 0)], 6, True),
    "walk": ([("walk_a", i) for i in range(6)], 8, True),
    "swat": ([("swat_a", i) for i in range(6)], 12, False),
    "hurt": ([("squash", 0), ("pad", 0)], 12, False),
    "death": ([("pad", 0), ("death_a", 2), ("death_a", 3), ("death_a", 4), ("death_a", 5)], 10, False),
}


def lifted(path: Path) -> Image.Image:
    """Values lifted before the palette snap (the lead's note on the Mawroot holds for him too: near-black on the dark Forest only the rim
    reads): body colours x1.45 + 12, the ink outline kept; specks under 40 px (the take's motion streaks) dropped."""
    im = np.array(Image.open(path).convert("RGBA")).astype(np.int32)
    a = im[..., 3] > 0
    ink = a & (im[..., :3].sum(axis=2) < 40)
    body = a & ~ink
    im[body, :3] = np.clip(im[body, :3] * 1.45 + 12, 0, 255)
    from scipy.ndimage import label  # noqa: PLC0415
    lab, n = label(a)
    for k in range(1, n + 1):
        if (lab == k).sum() < 40:
            im[lab == k] = 0
    return Image.fromarray(im.astype(np.uint8))


def frame(take: str, i: int) -> np.ndarray:
    if take == "pad":
        return np.array(clean(lifted(WIP / "src/pad.png")))
    if take == "squash":
        base = np.array(clean(lifted(WIP / "src/pad.png")))
        out = np.zeros_like(base)
        out[2:] = base[:-2]  # pressed down 2 px
        ys = np.where(out[..., 3] > 0)[0]
        bottom = ys.max()
        for y in range(bottom - 6, bottom + 1):
            xs = np.where(out[y, :, 3] > 0)[0]
            if len(xs):
                out[y, max(xs.min() - 1, 0)] = out[y, xs.min()]
                out[y, min(xs.max() + 1, CELL[0] - 1)] = out[y, xs.max()]
        return out
    im = np.array(clean(lifted(WIP / "takes" / take / f"f{i}.png")))
    if take == "heave_a":
        return log_end(im, np.array(Image.open(WIP / "takes" / take / f"f{i}.png").convert("RGBA")))
    return im


def log_end(im: np.ndarray, raw: np.ndarray) -> np.ndarray:
    """The heave take drew the log's end as an orange spiral (the lead: it read as a snail shell / a gold glyph at 1x). Re-drawn as a
    cut log end: a dark bark edge, one darker growth ring, a pale cut face (palette leather_dark / leather_mid / bone_tan); no orange."""
    a = im[..., 3] > 0
    rgb = raw[..., :3].astype(int)  # found on the take as drawn (the value lift makes his skin read orange too)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    orange = a & (raw[..., 3] > 0) & (r > 150) & (r > g + 35) & (g > b + 15)
    from scipy.ndimage import label  # noqa: PLC0415
    lab, n = label(orange)
    if n == 0:
        return im
    sizes = [(lab == k).sum() for k in range(1, n + 1)]
    core = lab == (int(np.argmax(sizes)) + 1)  # the log end (his amber sap cracks are small separate specks)
    if core.sum() < 6:
        return im
    ys, xs = np.where(core)
    cy, cx = ys.mean(), xs.mean()
    r0 = np.sqrt((ys - cy) ** 2 + (xs - cx) ** 2).max()
    ys, xs = np.where(orange)
    d = np.sqrt((ys - cy) ** 2 + (xs - cx) ** 2)
    rmax = max(float(d[d <= r0 + 4.0].max()), 1.0)  # the end's rings around the core belong to it too
    out = im.copy()
    H, W = a.shape
    gy, gx = np.mgrid[0:H, 0:W]
    disc = a & (np.sqrt((gy - cy) ** 2 + (gx - cx) ** 2) <= rmax + 0.5)  # the whole end, its old swirl strokes too
    ys, xs = np.where(disc)
    d = np.sqrt((ys - cy) ** 2 + (xs - cx) ** 2)
    for y, x, dd in zip(ys, xs, d):
        if dd >= rmax - 1.0:
            out[y, x, :3] = (59, 34, 31)  # leather_dark: the bark edge
        elif abs(dd - rmax * 0.55) < 0.7 or dd < 0.8:  # one growth ring and the pith
            out[y, x, :3] = (107, 66, 48)  # leather_mid: a growth ring
        else:
            out[y, x, :3] = (184, 165, 138)  # bone_tan: the pale cut face
    return out


BARK = [(4, 3, 6, 255), (41, 30, 42, 255), (70, 58, 65, 255), (97, 85, 101, 255), (66, 80, 47, 255)]  # RollingLog's bark ramp


def with_log(im: np.ndarray) -> np.ndarray:
    """The log carried across his hunch (the clips he walks and stands in with it): a 34 x 9 bark log drawn on his back's top, the same
    ramp the rolling log is drawn in, so the log he throws is the log he carried."""
    out = im.copy()
    a = out[..., 3] > 0
    cols = np.where(a.any(axis=0))[0]
    cx = int((cols.min() + cols.max()) // 2) - 4
    top = int(np.where(a[:, cx - 14:cx + 14].any(axis=1))[0].min())
    x0, y0, w, h = cx - 17, top - 5, 34, 9  # resting on the hunch (it overlaps his top row by 3 px: no gap under it)
    out[y0:y0 + h, x0 + 1:x0 + w - 1] = BARK[0]
    out[y0 + 1:y0 + h - 1, x0:x0 + w] = BARK[0]
    out[y0 + 1:y0 + h - 1, x0 + 1:x0 + w - 1] = BARK[1]
    out[y0 + 2:y0 + 4, x0 + 2:x0 + w - 3] = BARK[2]
    out[y0 + 2, x0 + 3:x0 + w - 6] = BARK[3]
    out[y0 + 1, x0 + 6:x0 + 14] = BARK[4]
    out[y0 + 2:y0 + h - 2, x0 + w - 4:x0 + w - 1] = BARK[2]  # the cut end facing forward
    for kx in (x0 + 9, x0 + 20):  # bark seams and a knot
        out[y0 + 4:y0 + 7, kx] = BARK[0]
    out[y0 + 5, x0 + 14:x0 + 17] = BARK[0]
    out[y0 + 3:y0 + 6, x0 + w - 3] = BARK[1]  # the end ring
    return out


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    names = list(CLIPS.keys())
    cols = max(len(v[0]) for v in CLIPS.values())
    sheet = np.zeros((CELL[1] * len(names), CELL[0] * cols, 4), dtype=np.uint8)
    meta = {"cell": list(CELL), "anchor": [0, 0], "clips": {}, "_about": "Run 28 lane F: the Logroller, tools/r28/f_logroller_pack.py"}
    feet_y = 0
    for r, n in enumerate(names):
        fr, fps, loop = CLIPS[n]
        for c, (t, i) in enumerate(fr):
            im = frame(t, i)
            if n.endswith("_log"):
                im = with_log(im)
            sheet[r * CELL[1]:(r + 1) * CELL[1], c * CELL[0]:(c + 1) * CELL[0]] = im
            if n == "idle":
                ys = np.where(im[..., 3] > 0)[0]
                feet_y = max(feet_y, int(ys.max()))
        meta["clips"][n] = {"row": r, "frames": len(fr), "fps": fps, "loop": loop}
    pad = np.array(Image.open(WIP / "src/pad.png").convert("RGBA"))
    xs = np.where(pad[..., 3].any(axis=0))[0]
    meta["anchor"] = [int((xs.min() + xs.max()) // 2), feet_y + 1]
    Image.fromarray(sheet).save(OUT / "logroller.png")
    (OUT / "logroller.json").write_text(json.dumps(meta, indent=1), encoding="utf-8")
    bg = Image.new("RGBA", (sheet.shape[1], sheet.shape[0]), (70, 66, 84, 255))
    bg.alpha_composite(Image.fromarray(sheet))
    bg.convert("RGB").resize((sheet.shape[1] * 2, sheet.shape[0] * 2), Image.NEAREST).save(WIP / "sheet_2x.png")
    print("logroller", {n: len(CLIPS[n][0]) for n in names}, "anchor", meta["anchor"])


if __name__ == "__main__":
    main()
