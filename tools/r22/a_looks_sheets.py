#!/usr/bin/env python3
"""Run 22 lane A (items 2 and 4): the still sets. proofs/r22/a/fx_before_after_<weapon>.png: per weapon, the Run 21 big burst (with its ring arcs) above the Run 22 one, the bow's third look,
and each special's own hit look, next to the hero at his hit-3 contact (frames 0..7 at 1x2); proofs/r22/a/tierup_looks.png: each weapon's tier-up look (and the pulse of the big tiers) on the standing hero.

  python tools/r22/a_looks_sheets.py
"""
import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r22"))
sys.path.insert(0, str(ROOT / "tools" / "r21"))
sys.path.insert(0, str(ROOT / "tools" / "r20"))
import a_fx_cands as C  # noqa: E402
import e_strip  # noqa: E402

FX = ROOT / "assets" / "approved" / "fx"
NF = 8


def frames(fid):
    js = FX / fid / f"{fid}.json"
    png = FX / fid / f"{fid}.png"
    meta = json.loads(js.read_text(encoding="utf-8"))
    tags = [t["name"] for t in meta["meta"].get("frameTags", [])]
    return C.frames_of(png, js, "a000" if "a000" in tags else tags[0])


def behind(base, fx, at):
    """The effect under him, as the game draws it (hit_r22a_* sheets are z -1, behind his body layers): the stage, the effect, then his own pixels on top."""
    import numpy as np
    b = np.array(base)
    bg = (27, 31, 51, 255)
    floor = (58, 63, 92, 255)
    hero = ~(((b[..., :3] == bg[:3]).all(-1)) | ((b[..., :3] == floor[:3]).all(-1)))
    stage = base.copy()
    stage.paste(Image.new("RGBA", base.size, bg), (0, 0), Image.fromarray((hero * 255).astype("uint8")).point(lambda v: 255 - v))
    ImageDraw.Draw(stage).line((0, -e_strip.Y0, base.width, -e_strip.Y0), fill=floor)
    stage.alpha_composite(fx, at)
    out = stage.copy()
    out.paste(base, (0, 0), Image.fromarray((hero * 255).astype("uint8")))
    return out


def sheet(rows, base, at, out, step_to_nf=True):
    cw, ch = base.size
    img = Image.new("RGB", (NF * (cw + 2) + 4, len(rows) * (ch + 14) + 4), (12, 12, 16))
    dr = ImageDraw.Draw(img)
    for ri, (label, fid) in enumerate(rows):
        fr, pv = frames(fid)
        step = max(1, len(fr) // NF) if len(fr) > NF * 2 else 1
        for k in range(NF):
            fi = min(k * step, len(fr) - 1)
            cell = behind(base, fr[fi], (at[0] - pv[0], at[1] - pv[1]))
            x, y = 4 + k * (cw + 2), 4 + ri * (ch + 14)
            img.paste(cell.convert("RGB"), (x, y + 12))
            dr.text((x + 2, y), f"{label} f{fi}", fill=(230, 230, 230))
    img.save(out)
    print("wrote", Path(out).relative_to(ROOT), img.size)


def main():
    rows = json.load(open(ROOT / "proofs" / "r22" / "a" / "audit_v3.json", encoding="utf-8"))["rows"]
    k = next(i for i, r in enumerate(rows) if r["anim"] == "sword_hit3" and r["fr"] == 3)
    t0 = Image.fromarray(e_strip.tile(rows[k])).convert("RGBA")
    base = Image.new("RGBA", (t0.width + 64, t0.height), (27, 31, 51, 255))
    base.paste(t0, (0, 0))
    ImageDraw.Draw(base).line((0, -e_strip.Y0, base.width, -e_strip.Y0), fill=(58, 63, 92, 255))
    at = (-e_strip.X0 + 36, -e_strip.Y0 - 28)
    out = ROOT / "proofs" / "r22" / "a"
    spec = {
        "ferrum": [("R21 big (ring)", "hit_r21_ferrum_big"), ("R22 big", "hit_r22a_ferrum_big"), ("cleave full", "hit_r22a_ferrum_cleave_full"), ("cleave tap", "hit_r22a_ferrum_cleave_tap"),
                   ("reaper", "hit_r22a_ferrum_reaper"), ("spin slash", "hit_r22a_ferrum_spin_slash"), ("charged cleave", "hit_r22a_ferrum_charged_cleave")],
        "arcanum": [("R21 big (ring)", "hit_r21_arcanum_big"), ("R22 big", "hit_r22a_arcanum_big"), ("rune pillar", "hit_r22a_arcanum_rune_pillar"), ("starfall", "hit_r22a_arcanum_starfall"),
                    ("void orb", "hit_r22a_arcanum_void_orb")],
        "sagitta": [("R21 big (ring)", "hit_r21_sagitta_big"), ("R22 big", "hit_r22a_sagitta_big"), ("bow 3rd look", "hit_r22a_sagitta_c"), ("ice lance", "hit_r22a_sagitta_ice_lance"),
                    ("spirit arrows", "hit_r22a_sagitta_spirit_arrows")],
    }
    for w, rws in spec.items():
        sheet(rws, base, at, out / f"fx_before_after_{w}.png")
    # tier-ups on the standing hero
    st = Image.fromarray(e_strip.tile(next(r for r in rows if r["seg"] == "idle"))).convert("RGBA")
    b2 = Image.new("RGBA", (st.width, st.height), (27, 31, 51, 255))
    b2.paste(st, (0, 0))
    ImageDraw.Draw(b2).line((0, -e_strip.Y0, b2.width, -e_strip.Y0), fill=(58, 63, 92, 255))
    trows = []
    for w in ("ferrum", "arcanum", "sagitta"):
        trows += [(f"{w} tier-up", f"hit_r22a_tierup_{w}"), (f"{w} big tier", f"hit_r22a_tierbig_{w}")]
    sheet(trows, b2, (-e_strip.X0, -e_strip.Y0), out / "tierup_looks.png")


if __name__ == "__main__":
    main()
