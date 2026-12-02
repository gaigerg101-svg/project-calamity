"""Run 55 lane A: the Trials kinds' hurt and death as ONE drawn pose each (from style on each one's own idle drawing, batches 90-95), moved rigidly,
colour-matched to the idle and snapped onto its own ramp. Sheets beside the shipped ones: assets/enemies/<k>/<k>_r55.png + .json (R55Scope.enemy_anim()).
  bloat_hound: hurt_r55 (its sheet has no hurt: an alias "hurt" lets the flinch reach it; it bursts on death: no death drawing)
  ox_carrier:  hurt_r55; its collapse reads "rear" when it dies: aliased to collapse_r55 (hurt -> down), as the Mule
  gullet_miner: hurt_r55, death_r55 (hurt -> slumped face down)
python tools/r55a/trials55.py [--write]"""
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
KINDS = {
    "bloat_hound": {"hurt": ("91_hound_hurt_style", 3)},
    "ox_carrier": {"hurt": ("93_ox_hurt_style", 3), "death": ("92_ox_death_style", 1)},
    "gullet_miner": {"hurt": ("95_miner_hurt_style", 21), "death": ("94_miner_death_style", 24)},
}


def base(kind: str) -> tuple[dict, Image.Image, Image.Image]:
    j = json.loads((ROOT / f"assets/enemies/{kind}/{kind}.json").read_text(encoding="utf-8"))
    sh = Image.open(ROOT / f"assets/enemies/{kind}/{kind}.png").convert("RGBA")
    cw, ch = j["cell"]
    cd = j["clips"]["idle"]
    return j, sh, sh.crop((0, cd["row"] * ch, cw, (cd["row"] + 1) * ch))


def place(png: Path, idle: Image.Image, ref: np.ndarray, dx: int = 0, dy: int = 0) -> Image.Image:
    a = np.array(Image.open(png).convert("RGBA"))
    la = np.array(idle)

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
    ground, cx = int(lys.max()), (lxs.min() + lxs.max()) / 2.0
    out = np.zeros_like(la)
    x0 = int(round(cx - piece.shape[1] / 2)) + dx
    y0 = ground - piece.shape[0] + 1 + dy
    sx0, sy0 = max(0, -x0), max(0, -y0)
    x0c, y0c = max(0, x0), max(0, y0)
    h = min(piece.shape[0] - sy0, out.shape[0] - y0c)
    w = min(piece.shape[1] - sx0, out.shape[1] - x0c)
    out[y0c:y0c + h, x0c:x0c + w] = piece[sy0:sy0 + h, sx0:sx0 + w]
    return Image.fromarray(out)


def build(kind: str) -> tuple[dict, dict, dict]:
    j, sh, idle = base(kind)
    ref = np.array(sh)
    picks = KINDS[kind]
    clips: dict = {}
    meta: dict = {}
    aliases: dict = {}
    hp = B / picks["hurt"][0] / f"cand_{picks['hurt'][1]:02d}.png"
    clips["hurt_r55"] = [place(hp, idle, ref, -1), place(hp, idle, ref, -2), place(hp, idle, ref, -2, 1), idle, idle]
    meta["hurt_r55"] = {"holds": [3, 5, 6, 6, 6], "fps": 12, "loop": False, "raw": True, "loop_from": 3}
    if "hurt" not in j["clips"]:
        aliases["hurt"] = "hurt_r55"
    if "death" in picks:
        dp = B / picks["death"][0] / f"cand_{picks['death'][1]:02d}.png"
        if kind == "ox_carrier":
            clips["collapse_r55"] = [idle] * 5 + [place(hp, idle, ref, -2), place(dp, idle, ref, 0, -2), place(dp, idle, ref)]
            meta["collapse_r55"] = {"holds": [6] * 8, "fps": 10, "loop": False}
            aliases["rear"] = "collapse_r55"
        else:
            clips["death_r55"] = [place(hp, idle, ref, -2), place(dp, idle, ref, 0, -2), place(dp, idle, ref)]
            meta["death_r55"] = {"holds": [5, 4, 12], "fps": 9, "loop": False, "raw": True}
    return clips, meta, {"cell": j["cell"], "anchor": j["anchor"], "aliases": aliases}


def main() -> None:
    for kind in KINDS:
        clips, meta, info = build(kind)
        ck.contact_sheet(clips, ROOT / f"proofs/r55/a/trials/{kind}_r55_3x.png", None, scale=3, holds={k: v["holds"] for k, v in meta.items()})
        print(kind, {k: len(v) for k, v in clips.items()}, info["aliases"])
        if "--write" in sys.argv:
            out = ROOT / f"assets/enemies/{kind}/{kind}_r55.png"
            entry = ck.write_extra_sheet(out, clips, tuple(info["cell"]), tuple(info["anchor"]), meta)
            if info["aliases"]:
                entry["aliases"] = info["aliases"]
            entry["_about"] = "Run 55 lane A: tools/r55a/trials55.py (hurt / death ONE drawn pose each, batches 90-95); loaded only while R55Scope.enemy_anim()"
            out.with_suffix(".json").write_text(json.dumps(entry, indent=1) + t.NL, encoding="utf-8", newline=t.NL)


if __name__ == "__main__":
    main()
