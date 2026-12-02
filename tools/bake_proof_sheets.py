"""Look proofs for the packed hero (night 01 art lane, review round 2).

  python tools/bake_proof_sheets.py refs        # v1 idle, v2 idle, ref_hero_male, REF snapped density, REF glow concept
  python tools/bake_proof_sheets.py head        # head close-ups at x14 on the lab ground colour (hero_v2_head_x14_fix2.png)
  python tools/bake_proof_sheets.py awake A.png N.png   # normal vs awakened head from two lab captures, x14

Every sheet is checked to hold more than one colour before it is written (the round-1 head close-ups were blank).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
HERO = ROOT / "assets/approved/hero"
OUT = ROOT / "proofs/n1/hero_look_v2"
GROUND = (0x15, 0x1C, 0x26, 255)
PANEL = (40, 38, 52, 255)


def load(stem: str) -> tuple[np.ndarray, dict]:
    strip = np.asarray(Image.open(HERO / f"{stem}.png").convert("RGBA"))
    meta = json.loads((HERO / f"{stem}.json").read_text(encoding="utf-8"))
    return strip, meta


def cell_of(strip: np.ndarray, meta: dict, k: int) -> np.ndarray:
    cw, ch = meta["cell"]
    cols = int(meta.get("atlas_cols", strip.shape[1] // cw))
    r, c = divmod(k, cols)
    return strip[r * ch:(r + 1) * ch, c * cw:(c + 1) * cw]


def first_of(meta: dict, anim: str) -> int:
    if "anim_index" in meta and anim in meta["anim_index"]:
        return int(meta["anim_index"][anim][0])
    a = meta["animations"][anim]
    return int(a[0]) if isinstance(a, list) else int(a["first"])  # hero_v1: a list of drawing indices


def bbox(cell: np.ndarray) -> tuple[int, int, int, int]:
    ys, xs = np.nonzero(cell[..., 3] > 0)
    return int(ys.min()), int(ys.max()), int(xs.min()), int(xs.max())


def save_checked(img: Image.Image, path: Path) -> None:
    colours = len(np.unique(np.asarray(img.convert("RGBA")).reshape(-1, 4), axis=0))
    if colours < 8:
        raise SystemExit(f"{path.name}: only {colours} colours, the crop is wrong")
    path.parent.mkdir(parents=True, exist_ok=True)
    img.save(path)
    print(f"{path.relative_to(ROOT)}  {img.size[0]}x{img.size[1]}  {colours} colours")


def sprite_panel(cell: np.ndarray, h: int, scale: int) -> Image.Image:
    y0, y1, x0, x1 = bbox(cell)
    img = Image.fromarray(cell[y0:y1 + 1, x0:x1 + 1], "RGBA")
    return img.resize((img.width * scale, img.height * scale), Image.NEAREST)


def refs() -> None:
    v1s, v1m = load("hero_v1")
    v2s, v2m = load("hero_v2")
    panels: list[tuple[str, Image.Image]] = []
    scale = 8
    panels.append(("v1 idle (x8)", sprite_panel(cell_of(v1s, v1m, first_of(v1m, "idle")), 0, scale)))
    panels.append(("v2 idle (x8, final art)", sprite_panel(cell_of(v2s, v2m, first_of(v2m, "idle")), 0, scale)))
    H = 420
    for label, f, nearest in (("ref_hero_male", "ref_hero_male.png", False),
                              ("REF snapped density", "REF_hero_snapped_density.png", True),
                              ("REF glow concept", "REF_hero_glow_concept.png", True)):
        im = Image.open(ROOT / "docs/ref" / f).convert("RGBA")
        im = im.resize((round(im.width * H / im.height), H), Image.NEAREST if nearest else Image.LANCZOS)
        panels.append((label, im))
    W = sum(p.width for _, p in panels) + 12 * (len(panels) + 1)
    sheet = Image.new("RGBA", (W, H + 40), PANEL)
    d = ImageDraw.Draw(sheet)
    x = 12
    for label, im in panels:
        d.text((x, 6), label, fill=(240, 236, 228, 255))
        # sprites stand on the same baseline as the tall refs
        sheet.alpha_composite(im, (x, 28 + H - im.height))
        x += im.width + 12
    save_checked(sheet, OUT / "hero_look_v2_idle_vs_refs.png")


def head_crop(strip: np.ndarray, meta: dict, name: str) -> np.ndarray:
    k = meta["frame_names"].index(name)
    cell = cell_of(strip, meta, k)
    y0, _, _, _ = bbox(cell)
    hx = int(round(meta["sockets"][name]["head"][0]))
    ys = max(0, y0 - 2)
    xs = min(max(0, hx - 12), cell.shape[1] - 24)
    return cell[ys:ys + 24, xs:xs + 24]


def head() -> None:
    strip, meta = load("hero_v2")
    names = ["idle_0", "idle_3", "run_2", "rise_0", "fall_0", "skid_0"]
    S = 14
    sheet = Image.new("RGBA", (24 * S * len(names), 24 * S + 14), GROUND)
    d = ImageDraw.Draw(sheet)
    for i, n in enumerate(names):
        tile = Image.fromarray(head_crop(strip, meta, n), "RGBA")
        sheet.alpha_composite(tile.resize((24 * S, 24 * S), Image.NEAREST), (i * 24 * S, 14))
        d.text((i * 24 * S + 4, 1), n, fill=(240, 236, 228, 255))
    save_checked(sheet, OUT / "hero_v2_head_x14_fix2.png")


def awake(awake_png: str, normal_png: str) -> None:
    """Crop the hero head out of two lab captures (640x360 frames of the same tape) and show them side by side at x14.
    The head is found where the two frames differ (only the hair changes), widened to a 24x24 crop."""
    ims = [np.asarray(Image.open(p).convert("RGBA")) for p in (normal_png, awake_png)]
    diff = np.abs(ims[0].astype(int) - ims[1].astype(int)).sum(axis=2) > 0
    ys, xs = np.nonzero(diff)
    y0 = max(0, int(ys.min()) - 8)
    xm = (int(xs.min()) + int(xs.max())) // 2
    x0 = max(0, xm - 12)
    out = Image.new("RGBA", (24 * 14 * 2, 24 * 14 + 14), GROUND)
    d = ImageDraw.Draw(out)
    for i, (label, im) in enumerate((("normal", ims[0]), ("awakened (real shader, lab capture)", ims[1]))):
        tile = Image.fromarray(im[y0:y0 + 24, x0:x0 + 24], "RGBA").resize((24 * 14, 24 * 14), Image.NEAREST)
        out.alpha_composite(tile, (i * 24 * 14, 14))
        d.text((i * 24 * 14 + 4, 1), label, fill=(240, 236, 228, 255))
    save_checked(out, OUT / "awakened_head_x14.png")
    # numbers: how much of the visible hair is white or gold in the awakened frame (hair = the pixels that changed + the
    # rim/fill pixels that already were light), measured against the material sheet of the drawing on screen is not
    # available here, so count the changed pixels and their colours
    white = [(0xF8, 0xF2, 0xE0), (0xB5, 0xB4, 0xD0), (0x76, 0x6C, 0x98)]  # the capture is off by 1 per channel (HDR round trip)
    ch = [tuple(int(v) for v in ims[1][y, x, :3]) for y, x in zip(ys, xs)]
    ok = sum(1 for c in ch if any(max(abs(c[k] - w[k]) for k in range(3)) <= 2 for w in white) or (c[0] > 200 and c[1] > 120 and c[2] < 140))
    print(f"changed (= hair, rim, streak) px {len(ch)}, in the white ramp or gold: {ok} ({100 * ok // max(1, len(ch))}%)")
    # whole body, x8
    by0, bw, bh = max(0, int(ys.min()) - 6), 48, 62
    bx0 = max(0, xm - bw // 2)
    body = Image.new("RGBA", (bw * 8 * 2 + 12, bh * 8 + 14), GROUND)
    bd = ImageDraw.Draw(body)
    for i, (label, im) in enumerate((("normal", ims[0]), ("awakened", ims[1]))):
        tile = Image.fromarray(im[by0:by0 + bh, bx0:bx0 + bw], "RGBA").resize((bw * 8, bh * 8), Image.NEAREST)
        body.alpha_composite(tile, (i * (bw * 8 + 12), 14))
        bd.text((i * (bw * 8 + 12) + 4, 1), label, fill=(240, 236, 228, 255))
    save_checked(body, OUT / "normal_vs_awakened_lab_x8.png")


def main() -> int:
    mode = sys.argv[1] if len(sys.argv) > 1 else "refs"
    if mode == "refs":
        refs()
    elif mode == "head":
        head()
    elif mode == "awake":
        awake(sys.argv[2], sys.argv[3])
    else:
        print(__doc__)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
