#!/usr/bin/env python3
"""Run 23 lane A (item 3): the tier-up look carried on his next 3 swings as the arc's recolour. Three candidate ramps per weapon, judged by eye
next to the hero (proofs/r23/a/fx_pick/tier_<weapon>.png), the K row = the look now. The recolour is the one the game's shader does
(game/hero/tier_carry.gdshader): every lit pixel of the effect is mapped by its luminance into the 4-colour ramp (ink stays ink), so the
arc's own gold-ish highlights can never survive. Nothing gold.

  python tools/r23/a_tier_cands.py [--weapon ferrum|arcanum|sagitta|all]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r21"))
import e_strip  # noqa: E402

OUT = ROOT / "proofs" / "r23" / "a" / "fx_pick"
AUDIT = Path(r"C:\Users\gaige\AppData\Local\Temp\claude\521cbeb8334c65a5\2b4ee700-40a3-4958-81a6-a67c6b92a4d7\scratchpad\audits\audit_after_base.json")
# luminance thresholds between the 4 steps (the shader's t1, t2, t3) and the ink floor
INK_L = 0.13
TH = (0.30, 0.50, 0.75)
CANDS = {
    "ferrum": {"A": ["#9a1d3c", "#e0314a", "#ff7a66", "#f8f2e0"], "B": ["#2a0510", "#9a1d3c", "#ff7a66", "#ffffff"], "C": ["#7a3f48", "#ff7a66", "#f8f2e0", "#ffffff"]},
    "arcanum": {"A": ["#5b47c9", "#8f80f0", "#d0c8ff", "#f8f2e0"], "B": ["#1a1240", "#8f80f0", "#b0a4ff", "#ffffff"], "C": ["#8f80f0", "#b0a4ff", "#f8f2e0", "#ffffff"]},
    "sagitta": {"A": ["#14808a", "#2ed0be", "#9af5dc", "#f8f2e0"], "B": ["#06222a", "#2ed0be", "#5fe6cc", "#ffffff"], "C": ["#2ed0be", "#9af5dc", "#f8f2e0", "#ffffff"]},
}
WHY = {"A": "one step brighter: the weapon's ramp moved up, the core cream-white", "B": "hard contrast: a dark edge, a bright mid, a white core",
       "C": "white-hot: the whole effect pale, its own colour only at the rim"}
# the effect each weapon's swing / shot shows, and where it sits on the hero tile (px from his feet)
SHEETS = {"ferrum": ("arc_r7/arc_r7_sword_hit1.png", 160, 10, (0, -24)), "arcanum": ("arcanum_bolt/arcanum_bolt.png", None, 6, (34, -26)),
          "sagitta": ("sagitta_arrow_p29/sagitta_arrow_p29.png", None, 6, (40, -26))}


def hexc(h: str) -> np.ndarray:
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], np.uint8)


def recolour(a: np.ndarray, ramp: list[str]) -> np.ndarray:
    out = a.copy()
    op = a[..., 3] == 255
    lum = (0.299 * a[..., 0] + 0.587 * a[..., 1] + 0.114 * a[..., 2]) / 255.0
    cols = [hexc(h) for h in ramp]
    step = np.digitize(lum, TH)
    for k in range(4):
        m = op & (lum >= INK_L) & (step == k)
        out[m, :3] = cols[k]
    return out


def frames(weapon: str) -> list[Image.Image]:
    spec = SHEETS[weapon]
    if spec is None:  # the arrow: its projectile sheet from the catalog
        cat = json.load(open(ROOT / "data" / "fx_catalog_proj.json", encoding="utf-8"))
        e = cat.get("sagitta_arrow_p29") or next(v for k, v in cat.items() if "sagitta" in k)
        im = Image.open(ROOT / e["sheet"].replace("res://", "")).convert("RGBA")
        w, h = e["size"]
        return [im.crop((i * w, 0, (i + 1) * w, h)) for i in range(min(6, im.width // w))]
    path, cw, n, _ = spec
    im = Image.open(ROOT / "assets" / "approved" / "fx" / path).convert("RGBA")
    if cw is None:
        js = json.load(open((ROOT / "assets" / "approved" / "fx" / path).with_suffix(".json"), encoding="utf-8"))
        tags = {t["name"]: t for t in js["meta"].get("frameTags", [])}
        t = tags.get("a000") or tags.get("a0")
        fr = js["frames"][t["from"]:t["to"] + 1][:n] if t else js["frames"][:n]
        return [im.crop((f["frame"]["x"], f["frame"]["y"], f["frame"]["x"] + f["frame"]["w"], f["frame"]["y"] + f["frame"]["h"])) for f in fr]
    return [im.crop((i * cw, 0, (i + 1) * cw, im.height)) for i in range(min(n, im.width // cw))]


def hero_tile() -> Image.Image:
    rows = json.load(open(AUDIT, encoding="utf-8"))["rows"]
    k = next(i for i, r in enumerate(rows) if r["anim"] == "sword_hit1" and r["fr"] == 2)
    return Image.fromarray(e_strip.tile(rows[k])).convert("RGBA")


def sheet(weapon: str) -> Path:
    OUT.mkdir(parents=True, exist_ok=True)
    fr = frames(weapon)
    t0 = hero_tile()
    pad = 70
    base = Image.new("RGBA", (t0.width + 2 * pad, t0.height + 40), (27, 31, 51, 255))
    base.paste(t0, (pad, 40))
    feet = (pad - e_strip.X0, 40 - e_strip.Y0)
    off = SHEETS[weapon][3] if SHEETS[weapon] else (36, -24)
    rows = [("K now", None)] + [(f"{L} {WHY[L]}", r) for L, r in CANDS[weapon].items()]
    S, nf = 2, min(6, len(fr))
    picks = [round(i * (len(fr) - 1) / max(nf - 1, 1)) for i in range(nf)]
    cw, ch = base.size
    img = Image.new("RGB", (nf * (cw * S + 2) + 4, len(rows) * (ch * S + 16) + 4), (12, 12, 16))
    dr = ImageDraw.Draw(img)
    for ri, (label, ramp) in enumerate(rows):
        y = 4 + ri * (ch * S + 16)
        dr.text((4, y), f"{weapon} {label}" + (f"  {ramp}" if ramp else ""), fill=(230, 230, 230))
        for k, fi in enumerate(picks):
            f = np.array(fr[fi])
            if ramp:
                f = recolour(f, ramp)
            fi_img = Image.fromarray(f)
            fx = Image.new("RGBA", base.size, (0, 0, 0, 0))
            fx.alpha_composite(fi_img, (feet[0] + off[0] - fi_img.width // 2, feet[1] + off[1] - fi_img.height // 2))
            cell = base.copy()
            # the game draws the effect behind him: effect first, then his body on top
            under = Image.new("RGBA", base.size, (27, 31, 51, 255))
            under.alpha_composite(fx)
            body = Image.new("RGBA", base.size, (0, 0, 0, 0))
            body.paste(t0, (pad, 40))
            bm = np.array(t0)
            bodymask = ~((bm[..., 0] == 27) & (bm[..., 1] == 31) & (bm[..., 2] == 51)) & ~((bm[..., 0] == 58) & (bm[..., 1] == 63) & (bm[..., 2] == 92))
            bb = np.zeros((base.size[1], base.size[0], 4), np.uint8)
            bb[40:40 + t0.height, pad:pad + t0.width][bodymask] = bm[bodymask]
            under.alpha_composite(Image.fromarray(bb))
            cell = under
            big = cell.convert("RGB").resize((cw * S, ch * S), Image.NEAREST)
            img.paste(big, (4 + k * (cw * S + 2), y + 14))
    p = OUT / f"tier_{weapon}.png"
    img.save(p)
    print("sheet", p.relative_to(ROOT), img.size)
    return p


if __name__ == "__main__":
    w = sys.argv[sys.argv.index("--weapon") + 1] if "--weapon" in sys.argv else "all"
    for ww in (["ferrum", "arcanum", "sagitta"] if w == "all" else [w]):
        sheet(ww)
    (OUT / "candidates_tier.json").write_text(json.dumps({"ramps": CANDS, "why": WHY, "thresholds": TH, "ink": INK_L}, indent=1), encoding="utf-8")
