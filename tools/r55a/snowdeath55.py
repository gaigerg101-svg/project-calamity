"""Run 55 lane A: the Snow's deaths end on a DRAWN final pose (today: the rig's fall only). For each kind whose batch gave a pose at its scale
(GEN_PLAN_A 60-67: pilgrim c06, warden c03, bell c15, wisp c10-c15 in order, stump c00), death_r55 = the R52 rig fall's first drawings (the same parts:
no pop at the blow) + the drawn pose(s), mapped onto the kind's own colours, set on the fall's own ground line and centre. ONE drawing held (or, for the
wisp, one batch's melt in order). Writes assets/enemies_r52/snow/<k>/<k>_r55.png + .json (loaded only while R55Scope.enemy_anim()).
python tools/r55a/snowdeath55.py [--write]"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
for d in ("tools/r45m", "tools/r52e"):
    sys.path.insert(0, str(ROOT / d))
sys.path.insert(0, str(HERE))
import clipkit as ck  # noqa: E402
import trooper55 as t  # noqa: E402

B = ROOT / "proofs/r55/a/batches"
# kind: (batch dir, [candidates in order], how many of the rig fall's drawings lead in, holds of the drawn poses)
KINDS = {
    "pilgrim": ("60_pilgrim_death_style", [6], 4, [12]),
    "warden": ("61_warden_death_style", [3], 4, [12]),
    "bell": ("63_bell_death_style", [15], 4, [12]),
    "wisp": ("64_wisp_death_style", [10, 11, 12, 13, 14, 15], 3, [5, 5, 5, 6, 6, 8]),
    # stump: rejected by eye (its from-style candidates are drawn at the BASE drawing's scale, ~60 % of the R52 stump the fall uses)
}


def r52(kind: str) -> tuple[dict, dict, Image.Image]:
    base = ROOT / f"assets/enemies_r52/snow/{kind}/{kind}"
    j = json.loads(base.with_suffix(".json").read_text(encoding="utf-8"))
    for e in j.get("extra", []):
        for cn in ("death", "death_r45"):
            if cn in e["clips"]:
                return j, e, Image.open(base.parent / e["png"]).convert("RGBA")
    raise KeyError(kind)


def death_cells(e: dict, sheet: Image.Image) -> tuple[list[Image.Image], list[int]]:
    cn = "death" if "death" in e["clips"] else "death_r45"
    cd = e["clips"][cn]
    cw, ch = e["cell"]
    return [sheet.crop((i * cw, cd["row"] * ch, (i + 1) * cw, (cd["row"] + 1) * ch)) for i in range(cd["frames"])], list(cd.get("holds", [4] * cd["frames"]))


def ref_colours(kind: str) -> np.ndarray:
    base = ROOT / f"assets/enemies_r52/snow/{kind}/{kind}"
    a = np.array(Image.open(base.with_suffix(".png")).convert("RGBA"))
    _, e, sh = r52(kind)
    return np.concatenate([a.reshape(-1, 4), np.array(sh).reshape(-1, 4)])[None, ...]


def place_like(png: Path, last: Image.Image, ref: np.ndarray) -> Image.Image:
    """The drawn pose on the fall's own cell: its lowest row on the fall's ground line, its box centred on the fall's last drawing's box."""
    a = np.array(Image.open(png).convert("RGBA"))
    la = np.array(last)
    # brightness / saturation matched to the rig drawing it follows (a drawn pose came out paler or darker: a colour pop), then the kind's own ramp
    def stats(x):
        m = x[..., 3] > 127
        rgb = x[m][:, :3].astype(float)
        return rgb.mean(), (rgb.max(1) - rgb.min(1)).mean()
    (lum_a, sat_a), (lum_r, sat_r) = stats(a), stats(la)
    rgb = a[..., :3].astype(float)
    grey = rgb.mean(-1, keepdims=True)
    rgb = grey + (rgb - grey) * min(1.5, max(0.7, sat_r / max(1.0, sat_a)))
    rgb = rgb * min(1.3, max(0.75, lum_r / max(1.0, lum_a)))
    a[..., :3] = np.clip(rgb, 0, 255).astype(np.uint8)
    a = t.own_colours(a, ref)
    ys, xs = np.where(a[..., 3] > 0)
    piece = a[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    lys, lxs = np.where(la[..., 3] > 0)
    ground = int(lys.max())
    cx = (lxs.min() + lxs.max()) / 2.0
    out = np.zeros_like(la)
    x0 = int(round(cx - piece.shape[1] / 2))
    y0 = ground - piece.shape[0] + 1
    sx0, sy0 = max(0, -x0), max(0, -y0)
    x0c, y0c = max(0, x0), max(0, y0)
    h = min(piece.shape[0] - sy0, out.shape[0] - y0c)
    w = min(piece.shape[1] - sx0, out.shape[1] - x0c)
    out[y0c:y0c + h, x0c:x0c + w] = piece[sy0:sy0 + h, sx0:sx0 + w]
    return Image.fromarray(out)


def build(kind: str) -> tuple[list[Image.Image], list[int], dict]:
    bdir, cands, lead, holds = KINDS[kind]
    _, e, sheet = r52(kind)
    cells, fall_h = death_cells(e, sheet)
    ref = ref_colours(kind)
    drawn = [place_like(B / bdir / f"cand_{c:02d}.png", cells[-1], ref) for c in cands]
    ims = cells[:lead] + drawn
    hs = [min(6, int(h)) for h in fall_h[:lead]] + holds
    return ims, hs, e


# the drawn HURT poses (batches 70-76): hurt_back_r55 for a blow from behind, hurt_r55 (front) where the candidate is a front flinch
HURTS = {
    "pilgrim": ("hurt_back", "70_pilgrim_hurtb_style", 6, 1), "warden": ("hurt_back", "71_warden_hurtb_style", 6, 1),
    "bell": ("hurt_back", "73_bell_hurtb_style", 3, 1), "wisp": ("hurt_back", "74_wisp_hurtb_style", 3, 1),
    "cub": ("hurt", "72_cub_hurt_style", 1, -1), "ram": ("hurt", "75_ram_hurt_style", 7, -1),
    # tortoise: rejected by eye (its flaring lava cracks are the brightest thing on it: they read as its tell, not a flinch)
}


def clip_cells(e: dict, sheet: Image.Image, name: str) -> list[Image.Image]:
    cd = e["clips"][name]
    cw, ch = e["cell"]
    return [sheet.crop((i * cw, cd["row"] * ch, (i + 1) * cw, (cd["row"] + 1) * ch)) for i in range(cd["frames"])]


def shift(im: Image.Image, dx: int, dy: int) -> Image.Image:
    a = np.array(im)
    b = np.zeros_like(a)
    h, w = a.shape[:2]
    b[max(0, dy):h + min(0, dy), max(0, dx):w + min(0, dx)] = a[max(0, -dy):h - max(0, dy), max(0, -dx):w - max(0, dx)]
    return Image.fromarray(b)


def build_hurt(kind: str) -> tuple[str, list[Image.Image], list[int]]:
    which, bdir, cand, sgn = HURTS[kind]
    _, e, sheet = r52(kind)
    rig = clip_cells(e, sheet, which)
    pose = place_like(B / bdir / f"cand_{cand:02d}.png", rig[0], ref_colours(kind))
    ims = [shift(pose, sgn * 1, 0), shift(pose, sgn * 2, 0), shift(pose, sgn * 2, 1)] + rig[-2:]
    return which + "_r55", ims, [3, 5, 6, 6, 6]


def main() -> None:
    write = "--write" in sys.argv
    for kind in sorted(set(KINDS) | set(HURTS)):
        clips: dict = {}
        meta: dict = {}
        e = r52(kind)[1]
        if kind in KINDS:
            ims, hs, e = build(kind)
            clips["death_r55"] = ims
            meta["death_r55"] = {"holds": hs, "fps": max(1, round(60 * len(hs) / max(1, sum(hs)))), "loop": False, "raw": True}
        if kind in HURTS:
            nm, hims, hhs = build_hurt(kind)
            clips[nm] = hims
            meta[nm] = {"holds": hhs, "fps": 12, "loop": False, "raw": True, "loop_from": 3}
        PROOF = ROOT / "proofs/r55/a/snow"
        ck.contact_sheet(clips, PROOF / f"{kind}_r55_3x.png", None, scale=3, holds={k: v["holds"] for k, v in meta.items()})
        print(kind, {k: (len(v), meta[k]["holds"]) for k, v in clips.items()})
        if write:
            out = ROOT / f"assets/enemies_r52/snow/{kind}/{kind}_r55.png"
            entry = ck.write_extra_sheet(out, clips, tuple(e["cell"]), tuple(e["anchor"]), meta)
            entry["_about"] = "Run 55 lane A: tools/r55a/snowdeath55.py (drawn final death pose after the R52 fall; a drawn hurt pose reeling back to the rig's); loaded only while R55Scope.enemy_anim()"
            out.with_suffix(".json").write_text(json.dumps(entry, indent=1) + t.NL, encoding="utf-8", newline=t.NL)


def _old_main() -> None:
    write = "--write" in sys.argv
    for kind in KINDS:
        ims, hs, e = build(kind)
        PROOF = ROOT / "proofs/r55/a/snow"
        ck.contact_sheet({"death_r55": ims}, PROOF / f"{kind}_death_r55_3x.png", None, scale=3, holds={"death_r55": hs})
        print(kind, len(ims), hs, sum(hs))
        if write:
            out = ROOT / f"assets/enemies_r52/snow/{kind}/{kind}_r55.png"
            entry = ck.write_extra_sheet(out, {"death_r55": ims}, tuple(e["cell"]), tuple(e["anchor"]),
                                         {"death_r55": {"holds": hs, "fps": max(1, round(60 * len(hs) / max(1, sum(hs)))), "loop": False, "raw": True}})
            entry["_about"] = f"Run 55 lane A: tools/r55a/snowdeath55.py (the R52 fall's first drawings + the drawn final pose, {KINDS[kind][0]}); loaded only while R55Scope.enemy_anim()"
            out.with_suffix(".json").write_text(json.dumps(entry, indent=1) + t.NL, encoding="utf-8", newline=t.NL)


if __name__ == "__main__":
    main()
